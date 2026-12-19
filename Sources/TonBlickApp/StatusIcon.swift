import AppKit
import Combine
import SwiftUI

/// Symbol und Menü in der Menüleiste, direkt über AppKit: Bilder setzen kostet so fast nichts,
/// ein `MenuBarExtra` baute bei jedem Bild die ganze SwiftUI-Beschriftung neu (über 20 % Rechenlast).
@MainActor
final class StatusIcon: NSObject, NSMenuDelegate {
    static let shared = StatusIcon()
    private var item: NSStatusItem?
    private var timer: Timer?
    private var step: Double = 0
    private var bag: Set<AnyCancellable> = []
    private let statusLine = NSMenuItem(title: "", action: nil, keyEquivalent: "")
    // Jedes neue Bild kostet macOS eine Aufnahme des Symbols (macOS 27, ca. 2 % Rechenzeit je Bild pro Sekunde)
    private static let interval = 1.0 / 6

    private var watcher: AudioWatcher { .shared }
    private var prefs: Prefs { .shared }
    private var reduceMotion: Bool { NSWorkspace.shared.accessibilityDisplayShouldReduceMotion }

    func start() {
        // Nicht über `shared` in den Abos: der erste Wert kommt sofort, während `shared` noch entsteht
        watcher.$playing.removeDuplicates().sink { [weak self] _ in
            DispatchQueue.main.async { self?.refresh() }
        }.store(in: &bag)
        prefs.$symbol.dropFirst().sink { [weak self] _ in DispatchQueue.main.async { self?.draw() } }.store(in: &bag)
        NowPlaying.shared.$coverColor.dropFirst().sink { [weak self] _ in DispatchQueue.main.async { self?.draw() } }.store(in: &bag)
        NowPlaying.shared.$artwork.dropFirst().sink { [weak self] _ in DispatchQueue.main.async { self?.draw() } }.store(in: &bag)
        prefs.$showCover.dropFirst().sink { [weak self] _ in DispatchQueue.main.async { self?.draw() } }.store(in: &bag)
        prefs.$coverColor.dropFirst().sink { [weak self] _ in DispatchQueue.main.async { self?.draw() } }.store(in: &bag)
        prefs.$background.dropFirst().sink { [weak self] _ in DispatchQueue.main.async { self?.draw() } }.store(in: &bag)
        prefs.$silent.dropFirst().sink { [weak self] _ in DispatchQueue.main.async { self?.refresh() } }.store(in: &bag)
        NSWorkspace.shared.notificationCenter.addObserver(forName: NSWorkspace.accessibilityDisplayOptionsDidChangeNotification,
                                                          object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.refresh() }
        }
        refresh()
    }

    /// Symbol zeigen oder ausblenden, Taktgeber an oder aus
    private func refresh() {
        let visible = prefs.silent == .still || watcher.playing
        if !visible { popover.performClose(nil) }
        if visible, item == nil {
            let i = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
            // Linksklick: Feld mit Titel und Knöpfen; Rechtsklick: Menü
            i.button?.target = self
            i.button?.action = #selector(clicked)
            i.button?.sendAction(on: [.leftMouseUp, .rightMouseUp])
            item = i
        } else if !visible, let i = item {
            NSStatusBar.system.removeStatusItem(i)
            item = nil
        }
        timer?.invalidate(); timer = nil
        if watcher.playing, !reduceMotion, item != nil {
            timer = Timer.scheduledTimer(withTimeInterval: Self.interval, repeats: true) { _ in
                MainActor.assumeIsolated {
                    let s = StatusIcon.shared
                    // Normal: eine halbe Drehung des Glanzes pro Sekunde
                    s.step += Self.interval * s.prefs.tempo.factor * Double(MenuIcons.frames) / 2
                    s.draw()
                }
            }
        }
        draw()
    }

    private func draw() {
        let img = MenuIcons.frame(prefs.symbol, Int(step), playing: watcher.playing, still: reduceMotion, background: prefs.background,
                                   tint: prefs.coverColor ? NowPlaying.shared.coverColor?.usingColorSpace(.deviceRGB) : nil,
                                   cover: prefs.showCover ? NowPlaying.shared.artwork : nil)
        if item?.button?.image !== img { item?.button?.image = img }
    }

    // MARK: Klick

    private lazy var menu = makeMenu()
    private lazy var popover: NSPopover = {
        let p = NSPopover()
        p.behavior = .transient
        p.animates = true
        p.contentViewController = NSHostingController(rootView: NowPlayingPanel())
        return p
    }()

    @objc private func clicked() {
        guard let item, let button = item.button else { return }
        let e = NSApp.currentEvent
        if e?.type == .rightMouseUp || e?.modifierFlags.contains(.control) == true {
            popover.performClose(nil)
            item.menu = menu
            button.performClick(nil)
            item.menu = nil
        } else if popover.isShown {
            popover.performClose(nil)
        } else {
            NSApp.activate(ignoringOtherApps: true)
            popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
        }
    }

    // MARK: Menü

    private func makeMenu() -> NSMenu {
        let m = NSMenu()
        m.delegate = self
        statusLine.isEnabled = false
        m.addItem(statusLine)
        m.addItem(.separator())
        m.addItem(entry("Einstellungen …", #selector(showSettings), ","))
        m.addItem(entry("Über \(appName)", #selector(showInfo), ""))
        m.addItem(.separator())
        m.addItem(entry("\(appName) beenden", #selector(quit), "q"))
        return m
    }

    private func entry(_ title: String, _ action: Selector, _ key: String) -> NSMenuItem {
        let i = NSMenuItem(title: title, action: action, keyEquivalent: key)
        i.target = self
        return i
    }

    func menuWillOpen(_ menu: NSMenu) {
        statusLine.title = watcher.playing
            ? "Spielt gerade: \(watcher.sources.isEmpty ? "–" : watcher.sources.joined(separator: ", "))"
            : "Gerade kein Ton"
    }

    @objc private func showSettings() { openSettings() }
    @objc private func showInfo() { openInfo() }
    @objc private func quit() { NSApp.terminate(nil) }
}
