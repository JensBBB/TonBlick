import AppKit
import Foundation

let appName = "TonBlick"
let appVersion = "1.5.0"

/// Schreibt Zeilen ans Log ~/Library/Logs/TonBlick.log
enum Log {
    static let path = NSHomeDirectory() + "/Library/Logs/TonBlick.log"
    private static let queue = DispatchQueue(label: "log")
    private static let fmt: DateFormatter = {
        let f = DateFormatter(); f.dateFormat = "yyyy-MM-dd HH:mm:ss"; return f
    }()

    static func write(_ text: String) {
        let line = "[\(fmt.string(from: Date()))] \(text)\n"
        queue.async {
            if let h = FileHandle(forWritingAtPath: path) {
                h.seekToEndOfFile(); h.write(Data(line.utf8)); try? h.close()
            } else {
                try? Data(line.utf8).write(to: URL(fileURLWithPath: path))
            }
        }
    }
}

/// Welches Symbol oben in der Leiste steht
enum MenuSymbol: String, CaseIterable {
    case record, wave, meter, stereo
    var title: String {
        switch self { case .record: "Schallplatte"; case .wave: "Schallwelle"; case .meter: "Echter Pegel"; case .stereo: "Stereo-Pegel" }
    }
}

/// Was ohne Ton zu sehen ist
enum SilentMode: String, CaseIterable {
    case still, hidden
    var title: String { self == .still ? "Symbol still zeigen" : "Symbol ausblenden" }
}

/// Wie schnell sich das Symbol bewegt
enum Tempo: String, CaseIterable {
    case slow, normal, fast
    var title: String { switch self { case .slow: "Ruhig"; case .normal: "Normal"; case .fast: "Lebhaft" } }
    var factor: Double { switch self { case .slow: 0.55; case .normal: 1; case .fast: 1.7 } }
}

/// Einstellungen (UserDefaults)
@MainActor
final class Prefs: ObservableObject {
    static let shared = Prefs()
    private let d = UserDefaults.standard

    @Published var symbol: MenuSymbol { didSet { d.set(symbol.rawValue, forKey: "symbol") } }
    @Published var silent: SilentMode { didSet { d.set(silent.rawValue, forKey: "silent") } }
    @Published var tempo: Tempo { didSet { d.set(tempo.rawValue, forKey: "tempo") } }
    /// Symbol in einer dunklen Kapsel zeigen (wie die Live-Aktivität)
    @Published var background: Bool { didSet { d.set(background, forKey: "background") } }
    /// Symbol und Feld in der Farbe des Covers statt in Moos
    @Published var coverColor: Bool { didSet { d.set(coverColor, forKey: "coverColor") } }
    /// Kleines Cover links neben dem Symbol in der Kapsel
    @Published var showCover: Bool { didSet { d.set(showCover, forKey: "showCover") } }
    /// Titel als Laufschrift in der Kapsel
    @Published var showTitle: Bool { didSet { d.set(showTitle, forKey: "showTitle") } }
    @Published var loginStart: Bool {
        didSet {
            guard loginStart != oldValue else { return }
            if !LoginItem.set(loginStart) { loginStart = oldValue } else { d.set(loginStart, forKey: "loginStart") }
        }
    }

    private init() {
        symbol = MenuSymbol(rawValue: d.string(forKey: "symbol") ?? "") ?? .record
        silent = SilentMode(rawValue: d.string(forKey: "silent") ?? "") ?? .still
        tempo = Tempo(rawValue: d.string(forKey: "tempo") ?? "") ?? .normal
        background = d.object(forKey: "background") as? Bool ?? true
        coverColor = d.object(forKey: "coverColor") as? Bool ?? true
        showCover = d.object(forKey: "showCover") as? Bool ?? true
        showTitle = d.object(forKey: "showTitle") as? Bool ?? true
        loginStart = d.object(forKey: "loginStart") as? Bool ?? true
    }

    /// Beim ersten Start den Anmeldestart einrichten (Standard: an)
    func firstRun() -> Bool {
        guard d.object(forKey: "loginStart") == nil else { return false }
        if LoginItem.set(true) { d.set(true, forKey: "loginStart") }
        return true
    }
}

/// Start beim Anmelden über den LaunchAgent `local.tonblick`
@MainActor
enum LoginItem {
    static let file = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Library/LaunchAgents/local.tonblick.plist")

    static func set(_ on: Bool) -> Bool {
        // Nur die installierte App trägt sich ein, nie ein Testlauf aus build/
        guard Bundle.main.bundlePath == "/Applications/TonBlick.app" else { return false }
        do {
            if on {
                try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
                let plist: [String: Any] = ["Label": "local.tonblick", "RunAtLoad": true,
                                            // Programm der App direkt starten statt über /usr/bin/open: macOS benennt den Eintrag unter
                                            // „Im Hintergrund erlauben“ nach dem gestarteten Programm, sonst stünde dort nur „open“
                                            "ProgramArguments": ["/Applications/TonBlick.app/Contents/MacOS/TonBlick", "--hidden"]]
                try PropertyListSerialization.data(fromPropertyList: plist, format: .xml, options: 0).write(to: file, options: .atomic)
            } else if FileManager.default.fileExists(atPath: file.path) {
                try FileManager.default.removeItem(at: file)
            }
            Log.write("Anmeldestart \(on ? "eingeschaltet" : "ausgeschaltet").")
            return true
        } catch {
            Log.write("Anmeldestart: \(error.localizedDescription)")
            return false
        }
    }
}
