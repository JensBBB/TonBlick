import AppKit
import SwiftUI

/// Nur Menüleiste: beendet sich nicht ohne Fenster, öffnet beim erneuten Starten die Einstellungen
final class AppDelegate: NSObject, NSApplicationDelegate {
    private let launched = Date()

    func applicationDidFinishLaunching(_ notification: Notification) {
        MainActor.assumeIsolated {
            Log.write("--- Start \(appName) \(appVersion)")
            _ = LoginStart.isHidden(background: true)
            AudioWatcher.shared.start()
            StatusIcon.shared.start()
            NowPlaying.shared.start()
            // Beim ersten Start einmal die Einstellungen zeigen, damit man sieht, dass die App läuft
            if Prefs.shared.firstRun() { DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { openSettings() } }
        }
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { false }

    /// Nochmals geöffnet (z. B. aus „Programme“): Einstellungen zeigen, auch wenn das Symbol gerade ausgeblendet ist
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        MainActor.assumeIsolated {
            // „open“ meldet beim Starten zusätzlich ein erneutes Öffnen; das soll kein Fenster aufmachen
            if !LoginStart.skipReopen(), Date().timeIntervalSince(launched) > 3 { openSettings() }
        }
        return false
    }
}

/// Einstellungsfenster als eigenes NSWindow: `showSettingsWindow:` öffnet die SwiftUI-Einstellungen
/// seit macOS 14 nicht mehr, und `openSettings` gibt es nur in SwiftUI-Ansichten (das Menü ist AppKit)
@MainActor private var settingsWindow: NSWindow?
@MainActor func openSettings() {
    if settingsWindow == nil {
        let w = NSWindow(contentViewController: NSHostingController(rootView: SettingsRoot()))
        w.title = "\(appName) – Einstellungen"
        w.styleMask = [.titled, .closable]
        w.isReleasedWhenClosed = false
        w.center()
        watchClose(w) { Visibility.shared.settings = false }
        settingsWindow = w
    }
    Visibility.shared.settings = true
    NSApp.activate(ignoringOtherApps: true)
    settingsWindow?.makeKeyAndOrderFront(nil)
}

/// Meldet das Schließen eines Fensters (bewegte Vorschauen halten dann an)
@MainActor private func watchClose(_ w: NSWindow, _ closed: @escaping @MainActor () -> Void) {
    NotificationCenter.default.addObserver(forName: NSWindow.willCloseNotification, object: w, queue: .main) { _ in
        MainActor.assumeIsolated { closed() }
    }
}

/// Einstellungen mit eingestellter Schriftgröße
private struct SettingsRoot: View {
    @ObservedObject private var fonts = FontScale.shared
    var body: some View { SettingsView().environment(\.textScale, fonts.value) }
}

/// Info-Fenster mit dem Änderungsverlauf (eigenes NSWindow, weil das Menü aus AppKit kommt)
@MainActor private var infoWindow: NSWindow?
@MainActor func openInfo() {
    if infoWindow == nil {
        let w = NSWindow(contentViewController: NSHostingController(rootView: InfoRoot()))
        w.title = "Über \(appName)"
        w.styleMask = [.titled, .closable]
        w.isReleasedWhenClosed = false
        w.center()
        watchClose(w) { Visibility.shared.info = false }
        infoWindow = w
    }
    Visibility.shared.info = true
    NSApp.activate(ignoringOtherApps: true)
    infoWindow?.makeKeyAndOrderFront(nil)
}

/// Info-Fenster mit eingestellter Schriftgröße
private struct InfoRoot: View {
    @ObservedObject private var fonts = FontScale.shared
    var body: some View { InfoView().environment(\.textScale, fonts.value) }
}

@main
struct TonBlickApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var delegate
    @StateObject private var fonts = FontScale.shared

    init() {
        // Reine Menüleisten-App: offene Fenster nach dem Neustart nicht wiederherstellen
        UserDefaults.standard.register(defaults: ["NSQuitAlwaysKeepsWindows": false])
        Theme.accent = Palette.accent
        AppearanceStore.applySaved()
        Theme.bad = Palette.bad
    }

    var body: some Scene {
        // Unsichtbare Szene nur für die Menübefehle (Schriftgröße, ⌘,). Eine leere Settings-Szene öffnete
        // macOS 27 beim Start als leeres Fenster, weil die App sonst keine Fenster hat.
        MenuBarExtra(appName, isInserted: .constant(false)) { EmptyView() }
        .commands {
            CommandGroup(before: .toolbar) { FontScaleCommands() }
            // ⌘, soll das eigene Fenster öffnen, nicht die leere SwiftUI-Szene
            CommandGroup(replacing: .appSettings) { Button("Einstellungen …") { openSettings() }.keyboardShortcut(",") }
        }
    }
}

