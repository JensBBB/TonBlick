import Accelerate
import AudioToolbox
import CoreAudio
import Foundation

/// Echter Pegel: hört den Ton des Macs über einen Core-Audio-Tap mit (ab macOS 14.2) und zerlegt ihn per FFT
/// in fünf Bänder von Bass bis Höhen. Nichts wird gespeichert. Braucht einmalig die Freigabe
/// „Bildschirm- und Systemaudioaufnahme“; ohne sie kommt nur Stille an.
final class LevelMeter: @unchecked Sendable {
    static let shared = LevelMeter()

    private let lock = NSLock()
    private var bands = [Double](repeating: 0, count: 5)
    private var peaks = [Double](repeating: 1e-4, count: 5)
    private var samples: [Float] = []
    private var sampleRate: Double = 48_000
    private let n = 1024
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
        fft = vDSP_create_fftsetup(10, FFTRadix(kFFTRadix2))!
        window = vDSP.window(ofType: Float.self, usingSequence: .hanningDenormalized, count: 1024, isHalfWindow: false)
    }

    /// Aktuelle Höhen der fünf Balken (0…1)
    var levels: [Double] {
        lock.lock(); defer { lock.unlock() }
        return bands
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

        var agg: [String: Any] = [
            kAudioAggregateDeviceNameKey: "TonBlick Pegel",
            kAudioAggregateDeviceUIDKey: "local.tonblick.pegel." + UUID().uuidString,
            kAudioAggregateDeviceIsPrivateKey: true,
            kAudioAggregateDeviceIsStackedKey: false,
            kAudioAggregateDeviceTapAutoStartKey: true,
            kAudioAggregateDeviceTapListKey: [[kAudioSubTapUIDKey: desc.uuid.uuidString, kAudioSubTapDriftCompensationKey: true]],
        ]
        if let out = Self.outputUID() {
            agg[kAudioAggregateDeviceMainSubDeviceKey] = out
            agg[kAudioAggregateDeviceSubDeviceListKey] = [[kAudioSubDeviceUIDKey: out]]
        }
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
        lock.lock(); bands = [0, 0, 0, 0, 0]; samples.removeAll(); lock.unlock()
    }

    // MARK: Auswertung (auf der eigenen Warteschlange)

    private func consume(_ input: UnsafePointer<AudioBufferList>) {
        let list = UnsafeMutableAudioBufferListPointer(UnsafeMutablePointer(mutating: input))
        guard let buf = list.first, let data = buf.mData else { return }
        let channels = max(1, Int(buf.mNumberChannels))
        let count = Int(buf.mDataByteSize) / MemoryLayout<Float>.size
        let p = data.assumingMemoryBound(to: Float.self)
        // Kanäle zu Mono mischen (verschränkt abgelegt)
        var i = 0
        while i + channels <= count {
            var v: Float = 0
            for c in 0..<channels { v += p[i + c] }
            samples.append(v / Float(channels))
            i += channels
        }
        while samples.count >= n {
            analyze(Array(samples.prefix(n)))
            samples.removeFirst(n / 2)   // halb überlappend, so kommen die Balken öfter neu
        }
    }

    /// Bandgrenzen in Hz: Bass, Grundton, Mitten, Präsenz, Höhen
    private static let edges: [Double] = [30, 150, 500, 2000, 6000, 16000]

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
                vDSP_fft_zrip(fft, &split, 1, 10, FFTDirection(FFT_FORWARD))
                vDSP_zvmags(&split, 1, &mags, 1, vDSP_Length(n / 2))
            }
        }
        let binHz = sampleRate / Double(n)
        var raw = [Double](repeating: 0, count: 5)
        for b in 0..<5 {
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
        for b in 0..<5 {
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

    private static func outputUID() -> String? {
        var addr = AudioObjectPropertyAddress(mSelector: kAudioHardwarePropertyDefaultSystemOutputDevice,
                                              mScope: kAudioObjectPropertyScopeGlobal, mElement: kAudioObjectPropertyElementMain)
        var dev = AudioObjectID(kAudioObjectUnknown)
        var size = UInt32(MemoryLayout<AudioObjectID>.size)
        guard AudioObjectGetPropertyData(AudioObjectID(kAudioObjectSystemObject), &addr, 0, nil, &size, &dev) == noErr else { return nil }
        addr.mSelector = kAudioDevicePropertyDeviceUID
        var uid: Unmanaged<CFString>?
        size = UInt32(MemoryLayout<Unmanaged<CFString>?>.size)
        guard AudioObjectGetPropertyData(dev, &addr, 0, nil, &size, &uid) == noErr, let uid else { return nil }
        return uid.takeRetainedValue() as String
    }
}
