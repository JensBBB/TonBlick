import AppKit
import Foundation

/// Was gerade spielt (Titel, Künstler, Cover, Stand) und die Knöpfe Zurück/Pause/Vor.
/// Liest die JSON-Zeilen der Hilfsbibliothek, die /usr/bin/perl lädt (siehe Helper/NowPlaying.m).
@MainActor
final class NowPlaying: ObservableObject {
    static let shared = NowPlaying()

    struct Track: Equatable {
        var title = "", artist = "", album = ""
        var duration: Double?
        var elapsed: Double?
        var rate: Double = 0
        var timestamp: Double?

        /// Stand jetzt, fortgerechnet ab dem letzten Zeitstempel
        func position(at now: Date = Date()) -> Double? {
            guard let elapsed else { return nil }
            guard rate > 0, let timestamp else { return elapsed }
            let p = elapsed + (now.timeIntervalSince1970 - timestamp) * rate
            return duration.map { min(p, $0) } ?? p
        }
    }

    @Published private(set) var track: Track?
    @Published private(set) var playing = false
    @Published private(set) var artwork: NSImage?
    /// Kräftigste Farbe des Covers (nil: kein Cover oder nur graue Töne)
    @Published private(set) var coverColor: NSColor?
    /// false, wenn der Umweg über perl nicht (mehr) klappt, z. B. nach einem macOS-Update
    @Published private(set) var available = true

    private var process: Process?
    private var buffer = Data()
    private var failures = 0
    private var artId: String?

    private static let perl = "/usr/bin/perl"
    private static let script = #"require DynaLoader; my $l = DynaLoader::dl_load_file($ARGV[0]) or die DynaLoader::dl_error(); DynaLoader::dl_install_xsub("main::f", DynaLoader::dl_find_symbol($l, $ARGV[1])); f();"#
    private static var library: String? { Bundle.main.path(forResource: "NowPlaying", ofType: "dylib") }

    func start() {
        guard process == nil, let lib = Self.library else {
            if Self.library == nil { available = false; Log.write("NowPlaying.dylib fehlt im Bundle.") }
            return
        }
        let p = Process()
        p.executableURL = URL(fileURLWithPath: Self.perl)
        p.arguments = ["-e", Self.script, lib, "tb_loop"]
        let out = Pipe()
        p.standardOutput = out
        p.standardError = FileHandle.nullDevice
        out.fileHandleForReading.readabilityHandler = { h in
            let data = h.availableData
            guard !data.isEmpty else { return }
            DispatchQueue.main.async { MainActor.assumeIsolated { NowPlaying.shared.receive(data) } }
        }
        p.terminationHandler = { _ in
            DispatchQueue.main.async { MainActor.assumeIsolated { NowPlaying.shared.ended() } }
        }
        do { try p.run(); process = p } catch {
            Log.write("Titelanzeige: perl ließ sich nicht starten (\(error.localizedDescription)).")
            available = false
        }
    }

    private func ended() {
        process = nil
        failures += 1
        // Einige Male neu versuchen, dann aufgeben (die Knöpfe gehen dann trotzdem nicht)
        guard failures < 5 else {
            available = false
            Log.write("Titelanzeige: Hilfsprozess endet immer wieder, abgeschaltet.")
            return
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 5) { NowPlaying.shared.start() }
    }

    private func receive(_ data: Data) {
        buffer.append(data)
        while let nl = buffer.firstIndex(of: 0x0A) {
            let line = buffer[buffer.startIndex..<nl]
            buffer.removeSubrange(buffer.startIndex...nl)
            if let obj = try? JSONSerialization.jsonObject(with: line) as? [String: Any] { apply(obj) }
        }
    }

    private func apply(_ o: [String: Any]) {
        failures = 0
        let isPlaying = o["playing"] as? Bool ?? false
        if isPlaying != playing { playing = isPlaying }
        var t = Track()
        t.title = o["title"] as? String ?? ""
        t.artist = o["artist"] as? String ?? ""
        t.album = o["album"] as? String ?? ""
        t.duration = (o["duration"] as? Double).flatMap { $0 > 0 ? $0 : nil }
        t.elapsed = o["elapsedtime"] as? Double
        t.rate = o["playbackrate"] as? Double ?? 0
        t.timestamp = o["timestamp"] as? Double
        let new: Track? = t.title.isEmpty && t.artist.isEmpty ? nil : t
        if new != track { track = new }
        let id = o["artId"] as? String
        if let b64 = o["art"] as? String, let d = Data(base64Encoded: b64) {
            artwork = NSImage(data: d); artId = id
            coverColor = artwork.flatMap(CoverColor.vibrant)
            let hex = coverColor.flatMap { $0.usingColorSpace(.deviceRGB) }
                .map { String(format: "#%02x%02x%02x", Int($0.redComponent * 255), Int($0.greenComponent * 255), Int($0.blueComponent * 255)) }
            Log.write("Neues Cover „\(t.title)“, Farbe: \(hex ?? "keine, Moos")")
        } else if id == nil, artwork != nil { artwork = nil; artId = nil; coverColor = nil }
    }

    // MARK: Knöpfe

    enum Command: Int { case toggle = 2, next = 4, previous = 5 }

    func send(_ c: Command) {
        guard let lib = Self.library else { return }
        let p = Process()
        p.executableURL = URL(fileURLWithPath: Self.perl)
        p.arguments = ["-e", Self.script, lib, "tb_cmd"]
        p.environment = ["TB_CMD": String(c.rawValue)]
        p.standardOutput = FileHandle.nullDevice
        p.standardError = FileHandle.nullDevice
        try? p.run()
        // Sofort umschalten, die nächste Zeile der Hilfsbibliothek bestätigt es
        if c == .toggle { playing.toggle() }
    }
}
