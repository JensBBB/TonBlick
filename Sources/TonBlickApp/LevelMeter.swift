import Accelerate
import AudioToolbox
import CoreAudio
import Foundation

/// Echter Pegel: hört den Ton des Macs über einen Core-Audio-Tap mit (ab macOS 14.2) und zerlegt ihn per FFT
/// in neun Bänder von Bass bis Höhen. Nichts wird gespeichert. Braucht einmalig die Freigabe
/// „Bildschirm- und Systemaudioaufnahme“; ohne sie kommt nur Stille an.
final class LevelMeter: @unchecked Sendable {
    static let shared = LevelMeter()

    private let lock = NSLock()
    static let bandCount = 9
    private var bands = [Double](repeating: 0, count: bandCount)
    private var peaks = [Double](repeating: 1e-4, count: bandCount)
    private var samples: [Float] = []
    /// Stereo-Pegel links/rechts (0…1, echte Lautstärke ohne Regelung) und Spitzenmarken mit Haltezeit
    private var stereo: [Double] = [0, 0]
    private var stereoPeak: [Double] = [0, 0]
    private var peakHold: [Double] = [0, 0]
    private var sampleRate: Double = 48_000
    // 2048 Werte: Bänder im Bass sind sonst nur ein, zwei FFT-Fächer breit
    private let n = 2048
    private let fft: FFTSetup
    private let window: [Float]
    private let queue = DispatchQueue(label: "pegel", qos: .userInteractive)

    private var tapID = AudioObjectID(kAudioObjectUnknown)
    private var aggregateID = AudioObjectID(kAudioObjectUnknown)
    private var procID: AudioDeviceIOProcID?
    private(set) var running = false
    /// Zeitpunkt des letzten Signals über der Stille (für den Hinweis auf eine fehlende Freigabe)
    private(set) var lastSignal = Date.distantPast
    private(set) var startedAt = Date.distantPast
    private var reported = false

    private init() {
        fft = vDSP_create_fftsetup(11, FFTRadix(kFFTRadix2))!
        window = vDSP.window(ofType: Float.self, usingSequence: .hanningDenormalized, count: 2048, isHalfWindow: false)
    }

    /// Aktuelle Höhen der Balken (0…1)
    var levels: [Double] {
        lock.lock(); defer { lock.unlock() }
        return bands
    }

    /// Stereo-Pegel fürs Feld: links, rechts und die Spitzenmarken (0…1)
    var stereoLevels: (left: Double, right: Double, peakLeft: Double, peakRight: Double) {
        lock.lock(); defer { lock.unlock() }
        return (stereo[0], stereo[1], stereoPeak[0], stereoPeak[1])
    }

    // MARK: Starten und Anhalten

    func start() {
        guard !running, #available(macOS 14.2, *) else { return }
        let desc = CATapDescription(stereoGlobalTapButExcludeProcesses: [])
        desc.uuid = UUID()
        desc.isPrivate = true
        desc.muteBehavior = .unmuted
        var tap = AudioObjectID(kAudioObjectUnknown)
        var err = AudioHardwareCreateProcessTap(desc, &tap)
        guard err == noErr else { Log.write("Pegel: Tap nicht angelegt (\(err))."); return }
        tapID = tap
        sampleRate = Self.tapRate(tap) ?? 48_000

        let agg: [String: Any] = [
            kAudioAggregateDeviceNameKey: "TonBlick Pegel",
            kAudioAggregateDeviceUIDKey: "local.tonblick.pegel." + UUID().uuidString,
            kAudioAggregateDeviceIsPrivateKey: true,
            kAudioAggregateDeviceIsStackedKey: false,
            kAudioAggregateDeviceTapAutoStartKey: true,
            kAudioAggregateDeviceTapListKey: [[kAudioSubTapUIDKey: desc.uuid.uuidString, kAudioSubTapDriftCompensationKey: true]],
        ]
        // Bewusst ohne Ausgabegerät als Untergerät: Headsets und AirPods haben ein Mikrofon, das sonst mit im
        // Aggregatgerät stünde. So kommt nur der Tap an, also der Ton, den der Mac abspielt – nie ein Mikrofon.
        var aggID = AudioObjectID(kAudioObjectUnknown)
        err = AudioHardwareCreateAggregateDevice(agg as CFDictionary, &aggID)
        guard err == noErr else { Log.write("Pegel: Gerät nicht angelegt (\(err))."); stop(); return }
        aggregateID = aggID

        var proc: AudioDeviceIOProcID?
        err = AudioDeviceCreateIOProcIDWithBlock(&proc, aggID, queue) { [weak self] _, input, _, _, _ in
            self?.consume(input)
        }
        guard err == noErr, let proc else { Log.write("Pegel: Abruf nicht angelegt (\(err))."); stop(); return }
        procID = proc
        err = AudioDeviceStart(aggID, proc)
        guard err == noErr else { Log.write("Pegel: Start fehlgeschlagen (\(err))."); stop(); return }
        running = true
        startedAt = Date()
        Log.write("Pegel gestartet (\(Int(sampleRate)) Hz).")
    }

    func stop() {
        if #available(macOS 14.2, *) {
            if let procID, aggregateID != kAudioObjectUnknown {
                AudioDeviceStop(aggregateID, procID)
                AudioDeviceDestroyIOProcID(aggregateID, procID)
            }
            if aggregateID != kAudioObjectUnknown { AudioHardwareDestroyAggregateDevice(aggregateID) }
            if tapID != kAudioObjectUnknown { AudioHardwareDestroyProcessTap(tapID) }
        }
        procID = nil
        aggregateID = AudioObjectID(kAudioObjectUnknown)
        tapID = AudioObjectID(kAudioObjectUnknown)
        if running { Log.write("Pegel angehalten.") }
        running = false
        lock.lock()
        bands = [Double](repeating: 0, count: Self.bandCount); samples.removeAll()
        stereo = [0, 0]; stereoPeak = [0, 0]; peakHold = [0, 0]
        lock.unlock()
    }

    // MARK: Auswertung (auf der eigenen Warteschlange)

    private func consume(_ input: UnsafePointer<AudioBufferList>) {
        let list = UnsafeMutableAudioBufferListPointer(UnsafeMutablePointer(mutating: input))
        guard let buf = list.first, let data = buf.mData else { return }
        let channels = max(1, Int(buf.mNumberChannels))
        let count = Int(buf.mDataByteSize) / MemoryLayout<Float>.size
        let p = data.assumingMemoryBound(to: Float.self)
        // Kanäle zu Mono mischen (verschränkt abgelegt), nebenbei Quadratsummen für links und rechts
        var i = 0
        var sq: [Float] = [0, 0]
        while i + channels <= count {
            var v: Float = 0
            for c in 0..<channels { v += p[i + c] }
            sq[0] += p[i] * p[i]
            let r = p[i + min(1, channels - 1)]
            sq[1] += r * r
            samples.append(v / Float(channels))
            i += channels
        }
        let frames = count / channels
        if frames > 0 { updateStereo(sq, frames: frames) }
        while samples.count >= n {
            analyze(Array(samples.prefix(n)))
            samples.removeFirst(n / 2)   // halb überlappend, so kommen die Balken öfter neu
        }
    }

    /// Effektivwert je Kanal in dB, −50…0 dB auf 0…1. Schnell hoch, 1,5 pro Sekunde runter;
    /// die Spitzenmarke hält eine Sekunde und sinkt dann langsam.
    private func updateStereo(_ sq: [Float], frames: Int) {
        let dt = Double(frames) / sampleRate
        lock.lock(); defer { lock.unlock() }
        for c in 0..<2 {
            let rms = sqrt(Double(sq[c]) / Double(frames))
            let db = 20 * log10(max(rms, 1e-6))
            let v = min(1, max(0, (db + 50) / 50))
            stereo[c] = v > stereo[c] ? v : max(v, stereo[c] - dt * 1.5)
            if stereo[c] >= stereoPeak[c] { stereoPeak[c] = stereo[c]; peakHold[c] = 1 }
            else if peakHold[c] > 0 { peakHold[c] -= dt }
            else { stereoPeak[c] = max(stereo[c], stereoPeak[c] - dt * 0.5) }
        }
    }

    /// Bandgrenzen in Hz, gleichmäßig auf der Tonleiter verteilt (logarithmisch) von 40 Hz bis 16 kHz
    private static let edges: [Double] = (0...bandCount).map { 40 * pow(16000 / 40, Double($0) / Double(bandCount)) }

    private func analyze(_ block: [Float]) {
        var x = [Float](repeating: 0, count: n)
        vDSP.multiply(block, window, result: &x)
        var re = [Float](repeating: 0, count: n / 2), im = [Float](repeating: 0, count: n / 2)
        var mags = [Float](repeating: 0, count: n / 2)
        re.withUnsafeMutableBufferPointer { rp in
            im.withUnsafeMutableBufferPointer { ip in
                var split = DSPSplitComplex(realp: rp.baseAddress!, imagp: ip.baseAddress!)
                x.withUnsafeBufferPointer { xp in
                    xp.baseAddress!.withMemoryRebound(to: DSPComplex.self, capacity: n / 2) { vDSP_ctoz($0, 2, &split, 1, vDSP_Length(n / 2)) }
                }
                vDSP_fft_zrip(fft, &split, 1, 11, FFTDirection(FFT_FORWARD))
                vDSP_zvmags(&split, 1, &mags, 1, vDSP_Length(n / 2))
            }
        }
        let binHz = sampleRate / Double(n)
        let count = Self.bandCount
        var raw = [Double](repeating: 0, count: count)
        for b in 0..<count {
            let lo = max(1, Int(Self.edges[b] / binHz)), hi = min(n / 2 - 1, max(lo + 1, Int(Self.edges[b + 1] / binHz)))
            var sum: Float = 0
            vDSP_sve(Array(mags[lo..<hi]), 1, &sum, vDSP_Length(hi - lo))
            raw[b] = sqrt(Double(sum) / Double(hi - lo))
        }
        lock.lock()
        let loud = raw.reduce(0, +) > 1e-3
        if loud {
            lastSignal = Date()
            if !reported { reported = true; Log.write("Pegel: Ton kommt an.") }
        }
        for b in 0..<count {
            // Selbstregelnde Verstärkung je Band: Spitze fällt langsam, so tanzen die Balken bei jeder Lautstärke
            peaks[b] = max(raw[b], peaks[b] * 0.997, 1e-4)
            let target = loud ? min(1, pow(raw[b] / peaks[b], 0.8)) : 0
            // Schnell hoch, langsamer runter wie bei einem Pegelmesser
            bands[b] = target > bands[b] ? target : bands[b] * 0.82 + target * 0.18
        }
        lock.unlock()
    }

    // MARK: Core Audio

    @available(macOS 14.2, *)
    private static func tapRate(_ tap: AudioObjectID) -> Double? {
        var addr = AudioObjectPropertyAddress(mSelector: kAudioTapPropertyFormat, mScope: kAudioObjectPropertyScopeGlobal,
                                              mElement: kAudioObjectPropertyElementMain)
        var asbd = AudioStreamBasicDescription()
        var size = UInt32(MemoryLayout<AudioStreamBasicDescription>.size)
        guard AudioObjectGetPropertyData(tap, &addr, 0, nil, &size, &asbd) == noErr, asbd.mSampleRate > 0 else { return nil }
        return asbd.mSampleRate
    }
}
