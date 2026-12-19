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
            // Beim ersten Start einmal die Einstellungen zeigen, damit man sieht, dass die App läuft.
            // Sonst ein von SwiftUI wiederhergestelltes Einstellungsfenster schließen (reine Menüleisten-App).
            let first = Prefs.shared.firstRun()
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                if first { openSettings() } else {
                    NSApp.windows.filter { $0.isVisible && $0.identifier?.rawValue.contains("Settings") == true }.forEach { $0.close() }
                }
            }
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

/// Einstellungsfenster nach vorn holen (App ohne Dock-Symbol, darum auch aktivieren)
@MainActor func openSettings() {
    NSApp.activate(ignoringOtherApps: true)
    NSApp.sendAction(Selector(("showSettingsWindow:")), to: nil, from: nil)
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
        infoWindow = w
    }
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
        Theme.bad = Palette.bad
    }

    var body: some Scene {
        SwiftUI.Settings {
            SettingsView()
                .environment(\.textScale, fonts.value)
        }
        .commands {
            CommandGroup(before: .toolbar) { FontScaleCommands() }
        }
    }
}

