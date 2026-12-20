import Foundation

/// Erkennt den Start bei der Anmeldung (in allen Apps dieselbe Datei).
/// macOS öffnet Apps auch selbst (Anmeldeobjekte, „Fenster wieder öffnen“), dann fehlt --hidden.
@MainActor
public enum LoginStart {
    private static let started = Date()
    private static var quietStart = false
    private static var reopenSkipped = false

    /// Einmal ganz am Anfang aufrufen: true = nur Menüleiste zeigen.
    /// Ohne Hintergrundbetrieb nie von selbst verstecken, sonst würde sich die App beim Schließen des Fensters beenden.
    public static func isHidden(background: Bool) -> Bool {
        _ = started
        let flag = CommandLine.arguments.contains("--hidden")
        quietStart = flag || (background && secondsSinceLogin < 300 && startedByLoginwindow)
        return quietStart
    }

    /// Der LaunchAgent (open -a) kommt manchmal erst nach macOS und wirkt wie ein Klick aufs Symbol: einmal übergehen
    public static func skipReopen() -> Bool {
        guard quietStart, !reopenSkipped, secondsSinceLogin < 300, Date().timeIntervalSince(started) < 90 else { return false }
        reopenSkipped = true
        return true
    }

    /// Sekunden seit der Anmeldung am Bildschirm (unbekannt: unendlich)
    public static var secondsSinceLogin: TimeInterval {
        setutxent()
        defer { endutxent() }
        var last: TimeInterval = 0
        while let e = getutxent() {
            guard e.pointee.ut_type == Int16(USER_PROCESS) else { continue }
            let line = withUnsafeBytes(of: e.pointee.ut_line) { String(decoding: $0.prefix { $0 != 0 }, as: UTF8.self) }
            let uid = withUnsafeBytes(of: e.pointee.ut_user) { String(decoding: $0.prefix { $0 != 0 }, as: UTF8.self) }
            if line == "console", uid == NSUserName() { last = max(last, TimeInterval(e.pointee.ut_tv.tv_sec)) }
        }
        return last > 0 ? Date().timeIntervalSince1970 - last : .infinity
    }

    /// Hat das Anmeldefenster die App geöffnet? (per „open“ gestartete Apps haben keinen solchen Elternprozess)
    private static var startedByLoginwindow: Bool {
        let p = Process(), pipe = Pipe()
        p.executableURL = URL(fileURLWithPath: "/usr/bin/lsappinfo")
        p.arguments = ["info", "-only", "parentasn", "\(ProcessInfo.processInfo.processIdentifier)"]
        p.standardOutput = pipe
        p.standardError = FileHandle.nullDevice
        guard (try? p.run()) != nil else { return false }
        let out = pipe.fileHandleForReading.readDataToEndOfFile()
        p.waitUntilExit()
        return String(decoding: out, as: UTF8.self).contains("\"loginwindow\"")
    }
}
