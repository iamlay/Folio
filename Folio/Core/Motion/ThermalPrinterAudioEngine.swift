import AVFoundation
import Foundation

enum FolioSoundPreference {
    static let printerSoundKey = "folio.printerSoundEnabled.v1"

    /// Enabled by default; respects hardware Silent Switch via `.ambient` audio session.
    static var isPrinterSoundEnabled: Bool {
        get {
            if UserDefaults.standard.object(forKey: printerSoundKey) == nil {
                return true
            }
            return UserDefaults.standard.bool(forKey: printerSoundKey)
        }
        set {
            UserDefaults.standard.set(newValue, forKey: printerSoundKey)
        }
    }
}

/// Lightweight procedural PCM synthesizer for subtle cinema thermal printer acoustics:
/// - Zero bundled audio files required
/// - Uses `.ambient` session so it respects the iOS hardware Silent Switch and never interrupts music
@MainActor
final class ThermalPrinterAudioEngine {
    static let shared = ThermalPrinterAudioEngine()

    private var stepPlayerA: AVAudioPlayer?
    private var stepPlayerB: AVAudioPlayer?
    private var cutterPlayer: AVAudioPlayer?
    private var tearPlayer: AVAudioPlayer?
    private var buttonPlayer: AVAudioPlayer?
    private var stampPlayer: AVAudioPlayer?
    private var pocketPlayer: AVAudioPlayer?
    private var isPrepared = false

    private init() {}

    func prepareIfNeeded() {
        guard FolioSoundPreference.isPrinterSoundEnabled else { return }
        configureAudioSession()
        guard !isPrepared else { return }

        let stepAData = Self.makeStepperWAV(baseFreq: 680, duration: 0.026, gain: 0.18)
        let stepBData = Self.makeStepperWAV(baseFreq: 745, duration: 0.024, gain: 0.16)
        let cutterData = Self.makeCutterWAV()
        let tearData = Self.makePaperTearWAV()
        let buttonData = Self.makeButtonClickWAV()
        let stampData = Self.makeStampThudWAV()
        let pocketData = Self.makePocketTuckWAV()

        stepPlayerA = try? AVAudioPlayer(data: stepAData)
        stepPlayerB = try? AVAudioPlayer(data: stepBData)
        cutterPlayer = try? AVAudioPlayer(data: cutterData)
        tearPlayer = try? AVAudioPlayer(data: tearData)
        buttonPlayer = try? AVAudioPlayer(data: buttonData)
        stampPlayer = try? AVAudioPlayer(data: stampData)
        pocketPlayer = try? AVAudioPlayer(data: pocketData)

        stepPlayerA?.volume = 0.40
        stepPlayerB?.volume = 0.36
        cutterPlayer?.volume = 0.54
        tearPlayer?.volume = 0.62
        buttonPlayer?.volume = 0.45
        stampPlayer?.volume = 0.65
        pocketPlayer?.volume = 0.48

        stepPlayerA?.prepareToPlay()
        stepPlayerB?.prepareToPlay()
        cutterPlayer?.prepareToPlay()
        tearPlayer?.prepareToPlay()
        buttonPlayer?.prepareToPlay()
        stampPlayer?.prepareToPlay()
        pocketPlayer?.prepareToPlay()

        isPrepared = true
    }

    func playButtonClick() {
        guard FolioSoundPreference.isPrinterSoundEnabled else { return }
        prepareIfNeeded()
        buttonPlayer?.currentTime = 0
        buttonPlayer?.play()
    }

    func playStampThud() {
        guard FolioSoundPreference.isPrinterSoundEnabled else { return }
        prepareIfNeeded()
        stampPlayer?.currentTime = 0
        stampPlayer?.play()
    }

    func playPocketTuck() {
        guard FolioSoundPreference.isPrinterSoundEnabled else { return }
        prepareIfNeeded()
        pocketPlayer?.currentTime = 0
        pocketPlayer?.play()
    }

    func playStep(index: Int) {
        guard FolioSoundPreference.isPrinterSoundEnabled else { return }
        prepareIfNeeded()
        let player = (index % 2 == 0) ? stepPlayerA : stepPlayerB
        player?.currentTime = 0
        player?.play()
    }

    func playCutterSnap() {
        guard FolioSoundPreference.isPrinterSoundEnabled else { return }
        prepareIfNeeded()
        cutterPlayer?.currentTime = 0
        cutterPlayer?.play()
    }

    func playPaperTear() {
        guard FolioSoundPreference.isPrinterSoundEnabled else { return }
        prepareIfNeeded()
        tearPlayer?.currentTime = 0
        tearPlayer?.play()
    }

    private func configureAudioSession() {
        let session = AVAudioSession.sharedInstance()
        try? session.setCategory(.ambient, options: [.mixWithOthers])
        try? session.setActive(true, options: [])
    }

    // MARK: - Procedural 16-bit Mono PCM WAV Builders

    private static let sampleRate: Int = 22_050

    private static func makeStepperWAV(baseFreq: Double, duration: Double, gain: Double) -> Data {
        let count = Int(Double(sampleRate) * duration)
        var samples = [Int16](repeating: 0, count: count)
        var noiseState: UInt32 = 0x1357_9BDF

        for i in 0..<count {
            let t = Double(i) / Double(sampleRate)
            let progress = Double(i) / Double(max(1, count))
            let env = exp(-progress * 6.5) * min(1.0, progress * 16.0)
            let freq = baseFreq * pow(0.24, progress)
            let tone = sin(2.0 * .pi * freq * t)

            noiseState = noiseState &* 1664525 &+ 1013904223
            let white = (Double(noiseState & 0xFFFF) / 32768.0) - 1.0

            let mixed = (tone * 0.68 + white * 0.32) * env * gain
            samples[i] = clampToInt16(mixed)
        }
        return encodeWAV(samples: samples, sampleRate: sampleRate)
    }

    private static func makeCutterWAV() -> Data {
        let duration = 0.085
        let count = Int(Double(sampleRate) * duration)
        var samples = [Int16](repeating: 0, count: count)
        var noiseState: UInt32 = 0x2468_ACE1

        for i in 0..<count {
            let t = Double(i) / Double(sampleRate)
            noiseState = noiseState &* 1664525 &+ 1013904223
            let white = (Double(noiseState & 0xFFFF) / 32768.0) - 1.0

            // First metallic latch transient at 0ms
            let env1 = exp(-t * 95.0)
            let hit1 = (sin(2.0 * .pi * 1380.0 * t) * 0.55 + white * 0.45) * env1 * 0.28

            // Second blade-home click at 34ms
            let t2 = t - 0.034
            let hit2: Double
            if t2 >= 0 {
                let env2 = exp(-t2 * 78.0)
                hit2 = (sin(2.0 * .pi * 520.0 * t2) * 0.6 + white * 0.4) * env2 * 0.22
            } else {
                hit2 = 0
            }

            samples[i] = clampToInt16(hit1 + hit2)
        }
        return encodeWAV(samples: samples, sampleRate: sampleRate)
    }

    private static func makePaperTearWAV() -> Data {
        let duration = 0.18
        let count = Int(Double(sampleRate) * duration)
        var samples = [Int16](repeating: 0, count: count)
        var noiseState: UInt32 = 0x9E37_79B9
        var prev1 = 0.0
        var prev2 = 0.0

        for i in 0..<count {
            let progress = Double(i) / Double(max(1, count))
            noiseState = noiseState &* 1664525 &+ 1013904223
            let white = (Double(noiseState & 0xFFFF) / 32768.0) - 1.0

            // Simple crisp band-pass texture for paper fiber rip
            let highPassed = white - prev1 * 0.72
            let bandPassed = highPassed * 0.62 + prev2 * 0.38
            prev1 = white
            prev2 = bandPassed

            // Natural tear envelope: quick attack, rippled middle, crisp snap-off tail
            let attack = min(1.0, progress / 0.08)
            let decay = exp(-max(0.0, progress - 0.12) * 3.8)
            let fiberRipple = 0.78 + 0.22 * sin(progress * 48.0)
            let value = bandPassed * attack * decay * fiberRipple * 0.30

            samples[i] = clampToInt16(value)
        }
        return encodeWAV(samples: samples, sampleRate: sampleRate)
    }

    private static func makeButtonClickWAV() -> Data {
        let duration = 0.022
        let count = Int(Double(sampleRate) * duration)
        var samples = [Int16](repeating: 0, count: count)
        for i in 0..<count {
            let t = Double(i) / Double(sampleRate)
            let progress = Double(i) / Double(max(1, count))
            let env = exp(-progress * 11.0)
            let tone = sin(2.0 * .pi * (1100.0 * pow(0.35, progress)) * t)
            samples[i] = clampToInt16(tone * env * 0.24)
        }
        return encodeWAV(samples: samples, sampleRate: sampleRate)
    }

    private static func makeStampThudWAV() -> Data {
        let duration = 0.095
        let count = Int(Double(sampleRate) * duration)
        var samples = [Int16](repeating: 0, count: count)
        var noiseState: UInt32 = 0x55AA_33CC
        for i in 0..<count {
            let t = Double(i) / Double(sampleRate)
            let progress = Double(i) / Double(max(1, count))
            let env = exp(-progress * 7.2) * min(1.0, progress * 24.0)
            let lowThump = sin(2.0 * .pi * (155.0 * pow(0.45, progress)) * t)
            noiseState = noiseState &* 1664525 &+ 1013904223
            let white = (Double(noiseState & 0xFFFF) / 32768.0) - 1.0
            let mixed = (lowThump * 0.82 + white * 0.18 * exp(-progress * 16.0)) * env * 0.36
            samples[i] = clampToInt16(mixed)
        }
        return encodeWAV(samples: samples, sampleRate: sampleRate)
    }

    private static func makePocketTuckWAV() -> Data {
        let duration = 0.14
        let count = Int(Double(sampleRate) * duration)
        var samples = [Int16](repeating: 0, count: count)
        var noiseState: UInt32 = 0x7711_8822
        var lp = 0.0
        for i in 0..<count {
            let progress = Double(i) / Double(max(1, count))
            noiseState = noiseState &* 1664525 &+ 1013904223
            let white = (Double(noiseState & 0xFFFF) / 32768.0) - 1.0
            // Soft low-passed paper-into-leather slide swish
            lp = lp * 0.84 + white * 0.16
            let env = sin(.pi * progress) * exp(-progress * 1.4)
            samples[i] = clampToInt16(lp * env * 0.34)
        }
        return encodeWAV(samples: samples, sampleRate: sampleRate)
    }

    private static func clampToInt16(_ value: Double) -> Int16 {
        let clamped = max(-0.98, min(0.98, value))
        return Int16(clamped * 32767.0)
    }

    private static func encodeWAV(samples: [Int16], sampleRate: Int) -> Data {
        let numChannels: UInt16 = 1
        let bitsPerSample: UInt16 = 16
        let byteRate = UInt32(sampleRate) * UInt32(numChannels) * UInt32(bitsPerSample / 8)
        let blockAlign = numChannels * (bitsPerSample / 8)
        let dataSize = UInt32(samples.count * MemoryLayout<Int16>.size)
        let chunkSize = 36 + dataSize

        var data = Data(capacity: Int(44 + dataSize))
        data.append("RIFF".data(using: .ascii)!)
        data.append(littleEndian: chunkSize)
        data.append("WAVE".data(using: .ascii)!)
        data.append("fmt ".data(using: .ascii)!)
        data.append(littleEndian: UInt32(16))
        data.append(littleEndian: UInt16(1)) // PCM
        data.append(littleEndian: numChannels)
        data.append(littleEndian: UInt32(sampleRate))
        data.append(littleEndian: byteRate)
        data.append(littleEndian: blockAlign)
        data.append(littleEndian: bitsPerSample)
        data.append("data".data(using: .ascii)!)
        data.append(littleEndian: dataSize)

        samples.withUnsafeBufferPointer { buffer in
            data.append(UnsafeBufferPointer(
                start: UnsafeRawPointer(buffer.baseAddress)?.assumingMemoryBound(to: UInt8.self),
                count: Int(dataSize)
            ))
        }
        return data
    }
}

private extension Data {
    mutating func append<T: FixedWidthInteger>(littleEndian value: T) {
        var le = value.littleEndian
        Swift.withUnsafeBytes(of: &le) { bytes in
            self.append(contentsOf: bytes)
        }
    }
}
