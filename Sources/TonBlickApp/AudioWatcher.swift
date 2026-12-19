import AppKit
import CoreAudio

/// Fragt Core Audio jede Sekunde, welche Programme gerade Ton ausgeben (ab macOS 14.2, ohne Freigabe).
/// Gemeldet wird laufende Tonausgabe, nicht nur „Musik“: auch Videos, Anrufe und Sprachnachrichten.
@MainActor
final class AudioWatcher: ObservableObject {
    static let shared = AudioWatcher()
    /// Läuft gerade Ton? Bleibt nach dem letzten Ton noch kurz an, damit es beim Titelwechsel nicht flackert.
    @Published private(set) var playing = false
    /// Namen der Programme, die gerade Ton ausgeben
    @Published private(set) var sources: [String] = []
    private var timer: Timer?
    private var lastSound = Date.distantPast
    private static let hold: TimeInterval = 2

    func start() {
        guard timer == nil else { return }
        poll()
        timer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { _ in
            MainActor.assumeIsolated { AudioWatcher.shared.poll() }
        }
        timer?.tolerance = 0.2
    }

    private func poll() {
        let names = Self.activeOutputs()
        if !names.isEmpty { lastSound = Date() }
        let now = !names.isEmpty || Date().timeIntervalSince(lastSound) < Self.hold
        if now != playing {
            playing = now
            Log.write(now ? "Ton läuft: \(names.joined(separator: ", "))" : "Kein Ton mehr.")
        }
        let shown = names.isEmpty && now ? sources : names
        if shown != sources { sources = shown }
    }

    // MARK: Core Audio

    /// Programme mit laufender Tonausgabe, ohne TonBlick selbst und ohne Systemtöne
    @MainActor static func activeOutputs() -> [String] {
        guard #available(macOS 14.2, *) else { return [] }
        let me = ProcessInfo.processInfo.processIdentifier
        var names: [String] = []
        for obj in processObjects() {
            guard uint32(obj, kAudioProcessPropertyIsRunningOutput) == 1 else { continue }
            let pid = pid_t(bitPattern: uint32(obj, kAudioProcessPropertyPID) ?? 0)
            guard pid > 0, pid != me else { continue }
            let bundle = string(obj, kAudioProcessPropertyBundleID) ?? ""
            if ignored.contains(where: { bundle.hasPrefix($0) }) { continue }
            let name = appName(pid: pid, bundle: bundle)
            if !names.contains(name) { names.append(name) }
        }
        return names.sorted()
    }

    /// Systemklänge (Hinweistöne, Bildschirmfoto) sollen das Symbol nicht bewegen
    private static let ignored = ["com.apple.systemsoundserverd", "com.apple.audio.", "com.apple.CoreSpeech",
                                  "com.apple.accessibility.heard", "com.apple.notificationcenterui"]

    @available(macOS 14.2, *)
    private static func processObjects() -> [AudioObjectID] {
        var addr = AudioObjectPropertyAddress(mSelector: kAudioHardwarePropertyProcessObjectList,
                                              mScope: kAudioObjectPropertyScopeGlobal, mElement: kAudioObjectPropertyElementMain)
        let system = AudioObjectID(kAudioObjectSystemObject)
        var size: UInt32 = 0
        guard AudioObjectGetPropertyDataSize(system, &addr, 0, nil, &size) == noErr, size > 0 else { return [] }
        var ids = [AudioObjectID](repeating: 0, count: Int(size) / MemoryLayout<AudioObjectID>.size)
        guard AudioObjectGetPropertyData(system, &addr, 0, nil, &size, &ids) == noErr else { return [] }
        return ids
    }

    private static func uint32(_ obj: AudioObjectID, _ selector: AudioObjectPropertySelector) -> UInt32? {
        var addr = AudioObjectPropertyAddress(mSelector: selector, mScope: kAudioObjectPropertyScopeGlobal, mElement: kAudioObjectPropertyElementMain)
        var value: UInt32 = 0
        var size = UInt32(MemoryLayout<UInt32>.size)
        return AudioObjectGetPropertyData(obj, &addr, 0, nil, &size, &value) == noErr ? value : nil
    }

    private static func string(_ obj: AudioObjectID, _ selector: AudioObjectPropertySelector) -> String? {
        var addr = AudioObjectPropertyAddress(mSelector: selector, mScope: kAudioObjectPropertyScopeGlobal, mElement: kAudioObjectPropertyElementMain)
        var value: Unmanaged<CFString>?
        var size = UInt32(MemoryLayout<Unmanaged<CFString>?>.size)
        guard AudioObjectGetPropertyData(obj, &addr, 0, nil, &size, &value) == noErr, let v = value else { return nil }
        return v.takeRetainedValue() as String
    }

    /// Lesbarer Name. Browser spielen Ton über Hilfsprogramme ab (Chrome Helper, WebKit),
    /// darum wird über den Anfang der Bundle-ID das eigentliche Programm gesucht.
    /// Namen je Prozess merken: runningApplications jede Sekunde abzufragen kostete merklich Rechenzeit
    @MainActor private static var names: [pid_t: String] = [:]

    @MainActor private static func appName(pid: pid_t, bundle: String) -> String {
        if let n = names[pid] { return n }
        if names.count > 100 { names.removeAll() }
        let n = lookupName(pid: pid, bundle: bundle)
        names[pid] = n
        return n
    }

    private static func lookupName(pid: pid_t, bundle: String) -> String {
        if bundle.hasPrefix("com.apple.WebKit") { return "Safari" }
        let own = NSRunningApplication(processIdentifier: pid)
        if let own, own.activationPolicy == .regular, let n = own.localizedName { return n }
        let apps = NSWorkspace.shared.runningApplications.filter { $0.activationPolicy == .regular }
        var parts = bundle.split(separator: ".").map(String.init)
        while parts.count > 1 {
            let prefix = parts.joined(separator: ".")
            if let a = apps.first(where: { $0.bundleIdentifier == prefix }), let n = a.localizedName { return n }
            parts.removeLast()
        }
        return own?.localizedName ?? (bundle.isEmpty ? "Unbekanntes Programm" : bundle)
    }
}
