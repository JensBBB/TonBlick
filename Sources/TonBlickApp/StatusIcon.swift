import AppKit
import Combine
import SwiftUI

/// Symbol und Menü in der Menüleiste, direkt über AppKit: Bilder setzen kostet so fast nichts,
/// ein `MenuBarExtra` baute bei jedem Bild die ganze SwiftUI-Beschriftung neu (über 20 % Rechenlast).
@MainActor
final class StatusIcon: NSObject, NSMenuDelegate, NSPopoverDelegate {
    static let shared = StatusIcon()
    private var item: NSStatusItem?
    private var timer: Timer?
    private var step: Double = 0
    /// Laufschrift: Versatz in Punkten und Wartezeit am Anfang jeder Runde (in Takten)
    private var scroll: CGFloat = 0
    private var hold = 0
    private var lastTitle: String?
    /// Fertige Durchläufe der Laufschrift; nach zweien bleibt sie stehen (spart die schnellen Bilder)
    private var runs = 0
    private static let maxRuns = 2
    private var meterWarned = false
    private var bag: Set<AnyCancellable> = []
    private let statusLine = NSMenuItem(title: "", action: nil, keyEquivalent: "")
    // Jedes neue Bild kostet macOS eine Aufnahme des Symbols (macOS 27, ca. 1–2 % Rechenzeit je Bild pro Sekunde).
    // 6 Bilder pro Sekunde; nur solange die Laufschrift läuft 8, sonst ruckelt sie zu sehr.
    // Die Aufnahme macht macOS je Bildschirm einzeln, mit zwei Bildschirmen kostet jedes Bild doppelt.
    private var interval = 1.0 / 6
    private static let holdTicks = 20   // 2,5 Sekunden Pause am Anfang

    private var watcher: AudioWatcher { .shared }
    private var prefs: Prefs { .shared }
    private var reduceMotion: Bool { NSWorkspace.shared.accessibilityDisplayShouldReduceMotion }

    func start() {
        // Nicht über `shared` in den Abos: der erste Wert kommt sofort, während `shared` noch entsteht
        watcher.$playing.removeDuplicates().sink { [weak self] _ in
            DispatchQueue.main.async { self?.refresh() }
        }.store(in: &bag)
        prefs.$symbol.dropFirst().sink { [weak self] _ in DispatchQueue.main.async { self?.refresh() } }.store(in: &bag)
        prefs.$showTitle.dropFirst().sink { [weak self] _ in DispatchQueue.main.async { self?.refresh() } }.store(in: &bag)
        NowPlaying.shared.$track.dropFirst().sink { [weak self] _ in DispatchQueue.main.async { self?.trackChanged() } }.store(in: &bag)
        NowPlaying.shared.$playing.dropFirst().removeDuplicates().sink { [weak self] _ in DispatchQueue.main.async { self?.draw() } }.store(in: &bag)
        NowPlaying.shared.$coverColor.dropFirst().sink { [weak self] _ in DispatchQueue.main.async { self?.draw() } }.store(in: &bag)
        NowPlaying.shared.$artwork.dropFirst().sink { [weak self] _ in DispatchQueue.main.async { self?.draw() } }.store(in: &bag)
        prefs.$showCover.dropFirst().sink { [weak self] _ in DispatchQueue.main.async { self?.draw() } }.store(in: &bag)
        prefs.$coverColor.dropFirst().sink { [weak self] _ in DispatchQueue.main.async { self?.draw() } }.store(in: &bag)
        prefs.$background.dropFirst().sink { [weak self] _ in DispatchQueue.main.async { self?.refresh() } }.store(in: &bag)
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
        let animate = watcher.playing && !reduceMotion && item != nil
        // Echter Pegel nur, solange er zu sehen ist (der Tap hört sonst unnötig mit): im Symbol oder im offenen Feld
        let meter = (animate && prefs.symbol.usesMeter) || (Visibility.shared.panel && watcher.playing)
        if meter { LevelMeter.shared.start() } else { LevelMeter.shared.stop() }
        if animate {
            // Pegel mit 6 Bildern wie Platte und Welle (Wunsch des Nutzers: lieber sparsam); nur die Laufschrift braucht 8
            let fast = scrollActive
            interval = fast ? 1.0 / 8 : 1.0 / 6
            timer = Timer.scheduledTimer(withTimeInterval: interval, repeats: true) { _ in
                MainActor.assumeIsolated { StatusIcon.shared.tick() }
            }
        }
        draw()
    }

    private func tick() {
        // Normal: eine halbe Drehung des Glanzes pro Sekunde
        step += interval * prefs.tempo.factor * Double(MenuIcons.frames) / 2
        if let t = titleText, scrollActive {
            if hold > 0 { hold -= 1 } else {
                scroll += 2.5   // 20 Punkte pro Sekunde
                if scroll >= MenuIcons.titleLength(t + MenuIcons.titleGap) {
                    scroll = 0; hold = Self.holdTicks; runs += 1
                    // Fertig: am Anfang stehen lassen und den Takt wieder verlangsamen
                    if runs >= Self.maxRuns { refresh(); return }
                }
            }
        }
        draw()
    }

    private func trackChanged() {
        let t = titleText
        guard t != lastTitle else { return }
        lastTitle = t
        scroll = 0; hold = Self.holdTicks; runs = 0
        refresh()
    }

    /// „Künstler – Titel“; steht der Künstler schon im Titel (YouTube), nur der Titel
    private var titleText: String? {
        guard prefs.showTitle, prefs.background, let t = NowPlaying.shared.track else { return nil }
        let title = t.title.trimmingCharacters(in: .whitespaces)
        if t.artist.isEmpty || title.localizedCaseInsensitiveContains(t.artist) { return title.isEmpty ? nil : title }
        return title.isEmpty ? t.artist : "\(t.artist) – \(title)"
    }

    private var titleScrolls: Bool { titleText.map { MenuIcons.titleLength($0) > MenuIcons.titleWidth } ?? false }
    private var scrollActive: Bool { titleScrolls && runs < Self.maxRuns }

    /// Höhen vom echten Pegel; kommt dauerhaft nichts an (Freigabe fehlt), zeichnet das Symbol wie die Welle
    private var meterLevels: [Double]? {
        let m = LevelMeter.shared
        guard prefs.symbol.usesMeter, m.running else { return nil }
        if Date().timeIntervalSince(m.lastSignal) > 4 {
            if !meterWarned, watcher.playing, Date().timeIntervalSince(m.startedAt) > 8 {
                meterWarned = true
                Log.write("Pegel: es kommt kein Ton an – vermutlich fehlt die Freigabe „Bildschirm- und Systemaudioaufnahme“.")
            }
            return nil
        }
        if prefs.symbol == .stereo {
            let s = m.stereoLevels
            return [s.left, s.right, s.peakLeft, s.peakRight]
        }
        return m.levels
    }

    /// Stück angehalten: Titel da, aber kein Ton
    private var paused: Bool { NowPlaying.shared.track != nil && !NowPlaying.shared.playing && !watcher.playing }

    private func draw() {
        let img = MenuIcons.frame(prefs.symbol, Int(step), playing: watcher.playing, still: reduceMotion, background: prefs.background,
                                   tint: prefs.coverColor ? NowPlaying.shared.coverColor?.usingColorSpace(.deviceRGB) : nil,
                                   cover: prefs.showCover ? NowPlaying.shared.artwork : nil,
                                   levels: meterLevels, title: titleText, scroll: scroll, paused: paused)
        if item?.button?.image !== img { item?.button?.image = img }
    }

    // MARK: Klick

    private lazy var menu = makeMenu()
    private lazy var popover: NSPopover = {
        let p = NSPopover()
        p.behavior = .transient
        p.animates = true
        p.delegate = self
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

    func popoverWillShow(_ notification: Notification) { Visibility.shared.panel = true; refresh() }
    func popoverDidClose(_ notification: Notification) { Visibility.shared.panel = false; refresh() }

    // MARK: Menü

    private func makeMenu() -> NSMenu {
        let m = NSMenu()
        m.delegate = self
        statusLine.isEnabled = false
        m.addItem(statusLine)
        m.addItem(.separator())
        m.addItem(entry("Einstellungen …", #selector(showSettings), ","))
        m.addItem(AppearanceMenu.shared.item())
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
