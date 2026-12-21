import AVFoundation
import Foundation

public enum SoundEffect: Sendable {
    case diceRoll
    case meepleMove
    case coinGain
    case goldSlab
    case tileFlip
    case waveClaim
    case endgame
}

@MainActor
public protocol SoundPlaying: AnyObject {
    var isSoundEffectsEnabled: Bool { get set }
    var isAmbienceEnabled: Bool { get set }
    func play(_ effect: SoundEffect)
    func play(_ effect: SoundEffect, after delay: TimeInterval)
}

public extension SoundPlaying {
    var isAllMuted: Bool {
        !isSoundEffectsEnabled && !isAmbienceEnabled
    }

    func play(_ effect: SoundEffect, after delay: TimeInterval) {
        play(effect)
    }
}

@MainActor
public final class SynthesizedSoundEngine: SoundPlaying {
    internal static let legacyMuteDefaultsKey = "TwinTrails.SoundMuted"
    internal static let soundEffectsDefaultsKey = "TwinTrails.SoundEffectsEnabled"
    internal static let ambienceDefaultsKey = "TwinTrails.AmbienceEnabled"
    private static let ambientTargetVolume: Float = 0.28

    private let defaults: UserDefaults

    public var isSoundEffectsEnabled: Bool {
        didSet {
            persistAudioPreferences()
        }
    }

    public var isAmbienceEnabled: Bool {
        didSet {
            persistAudioPreferences()
            updateAmbientPlaybackState()
        }
    }

    private func persistAudioPreferences() {
        defaults.set(isSoundEffectsEnabled, forKey: Self.soundEffectsDefaultsKey)
        defaults.set(isAmbienceEnabled, forKey: Self.ambienceDefaultsKey)
        defaults.set(isAllMuted, forKey: Self.legacyMuteDefaultsKey)
    }

    private var engine: AVAudioEngine?
    private var voiceNodes: [AVAudioPlayerNode] = []
    private var nextVoiceIndex: Int = 0
    private var variationCounter: Int = 0
    private let sampleRate: Double = 44100.0
    private var audioAvailable = false

    private var ambientPlayer: AVAudioPlayer?
    private var ambientPauseTask: Task<Void, Never>?

    public init(defaults: UserDefaults = .standard, enableHardware: Bool = true) {
        self.defaults = defaults
        let legacyMuted = defaults.bool(forKey: Self.legacyMuteDefaultsKey)
        let hasNewEffectsKey = defaults.object(forKey: Self.soundEffectsDefaultsKey) != nil
        let hasNewAmbienceKey = defaults.object(forKey: Self.ambienceDefaultsKey) != nil
        self.isSoundEffectsEnabled = hasNewEffectsKey ? defaults.bool(forKey: Self.soundEffectsDefaultsKey) : !legacyMuted
        self.isAmbienceEnabled = hasNewAmbienceKey ? defaults.bool(forKey: Self.ambienceDefaultsKey) : !legacyMuted
        if enableHardware {
            setupAudioEngine()
            setupAmbientPlayer()
            updateAmbientPlaybackState(immediate: true)
        }
    }

    internal static func ambienceResourceURL() -> URL? {
        if let direct = Bundle.module.url(forResource: "island-ambience-loop", withExtension: "m4a", subdirectory: "Audio") {
            return direct
        }
        return Bundle.module.url(forResource: "island-ambience-loop", withExtension: "m4a")
    }

    private func setupAmbientPlayer() {
        guard let url = Self.ambienceResourceURL() else { return }
        do {
            let player = try AVAudioPlayer(contentsOf: url)
            player.numberOfLoops = -1
            player.volume = 0
            player.prepareToPlay()
            self.ambientPlayer = player
        } catch {
            self.ambientPlayer = nil
        }
    }

    private func updateAmbientPlaybackState(immediate: Bool = false) {
        ambientPauseTask?.cancel()
        ambientPauseTask = nil

        guard let player = ambientPlayer else { return }
        if !isAmbienceEnabled {
            if immediate {
                player.volume = 0
                if player.isPlaying {
                    player.pause()
                }
            } else if player.isPlaying {
                player.setVolume(0, fadeDuration: 0.35)
                ambientPauseTask = Task { @MainActor [weak self] in
                    try? await Task.sleep(for: .milliseconds(380))
                    guard let self, !self.isAmbienceEnabled else { return }
                    self.ambientPlayer?.pause()
                }
            }
        } else {
            if !player.isPlaying {
                player.volume = 0
                player.play()
            }
            player.setVolume(Self.ambientTargetVolume, fadeDuration: immediate ? 1.2 : 0.75)
        }
    }

    private func setupAudioEngine() {
        let engine = AVAudioEngine()
        guard let format = AVAudioFormat(standardFormatWithSampleRate: sampleRate, channels: 1) else {
            return
        }
        var nodes: [AVAudioPlayerNode] = []
        for _ in 0..<4 {
            let node = AVAudioPlayerNode()
            engine.attach(node)
            engine.connect(node, to: engine.mainMixerNode, format: format)
            nodes.append(node)
        }
        do {
            try engine.start()
            self.engine = engine
            self.voiceNodes = nodes
            self.audioAvailable = true
        } catch {
            // Gracefully stay silent in headless or audio-restricted environments.
            self.audioAvailable = false
        }
    }

    public func play(_ effect: SoundEffect) {
        guard isSoundEffectsEnabled, audioAvailable, !voiceNodes.isEmpty, let engine, engine.isRunning else { return }
        let variation = variationCounter
        variationCounter &+= 1
        guard let buffer = makeBuffer(for: effect, variation: variation) else { return }

        let node = voiceNodes[nextVoiceIndex % voiceNodes.count]
        nextVoiceIndex = (nextVoiceIndex + 1) % voiceNodes.count
        if !node.isPlaying {
            node.play()
        }
        node.scheduleBuffer(buffer, at: nil, options: [], completionHandler: nil)
    }

    public func play(_ effect: SoundEffect, after delay: TimeInterval) {
        guard delay > 0 else {
            play(effect)
            return
        }
        Task { @MainActor [weak self] in
            try? await Task.sleep(for: .milliseconds(Int(delay * 1000)))
            self?.play(effect)
        }
    }

    internal func makeBuffer(for effect: SoundEffect, variation: Int) -> AVAudioPCMBuffer? {
        switch effect {
        case .coinGain:
            return makeCoinClinkBuffer(variation: variation)
        case .goldSlab:
            return makeGoldClangBuffer(variation: variation)
        default:
            return makeMelodicBuffer(for: effect)
        }
    }

    private struct SeededRNG {
        var state: UInt64

        init(seed: UInt64) {
            self.state = seed == 0 ? 0x1234_5678_9ABC_DEF0 : seed
        }

        mutating func nextUInt64() -> UInt64 {
            state = state &* 6364136223846793005 &+ 1442695040888963407
            return state
        }

        mutating func nextUnit() -> Double {
            Double((nextUInt64() >> 33) & 0x7FFF_FFFF) / Double(0x7FFF_FFFF)
        }

        mutating func nextSigned() -> Double {
            nextUnit() * 2.0 - 1.0
        }
    }

    private struct Biquad {
        let b0, b1, b2, a1, a2: Double
        var z1 = 0.0
        var z2 = 0.0

        static func bandpass(freq: Double, q: Double, fs: Double) -> Biquad {
            let w0 = 2.0 * .pi * freq / fs
            let alpha = sin(w0) / (2.0 * q)
            let a0 = 1.0 + alpha
            return Biquad(
                b0: alpha / a0,
                b1: 0.0,
                b2: -alpha / a0,
                a1: (-2.0 * cos(w0)) / a0,
                a2: (1.0 - alpha) / a0
            )
        }

        static func lowpass(freq: Double, q: Double, fs: Double) -> Biquad {
            let w0 = 2.0 * .pi * freq / fs
            let alpha = sin(w0) / (2.0 * q)
            let c = cos(w0)
            let a0 = 1.0 + alpha
            return Biquad(
                b0: ((1.0 - c) / 2.0) / a0,
                b1: (1.0 - c) / a0,
                b2: ((1.0 - c) / 2.0) / a0,
                a1: (-2.0 * c) / a0,
                a2: (1.0 - alpha) / a0
            )
        }

        static func highpass(freq: Double, q: Double, fs: Double) -> Biquad {
            let w0 = 2.0 * .pi * freq / fs
            let alpha = sin(w0) / (2.0 * q)
            let c = cos(w0)
            let a0 = 1.0 + alpha
            return Biquad(
                b0: ((1.0 + c) / 2.0) / a0,
                b1: (-(1.0 + c)) / a0,
                b2: ((1.0 + c) / 2.0) / a0,
                a1: (-2.0 * c) / a0,
                a2: (1.0 - alpha) / a0
            )
        }

        mutating func process(_ x: Double) -> Double {
            let y = b0 * x + z1
            z1 = b1 * x - a1 * y + z2
            z2 = b2 * x - a2 * y
            return y
        }
    }

    private func makePCMBuffer(from samples: [Double], targetPeak: Double, fadeFrames: Int, drive: Double) -> AVAudioPCMBuffer? {
        guard let format = AVAudioFormat(standardFormatWithSampleRate: sampleRate, channels: 1) else { return nil }
        let frameCount = AVAudioFrameCount(samples.count)
        guard let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frameCount) else { return nil }
        buffer.frameLength = frameCount
        guard let channel = buffer.floatChannelData?[0] else { return nil }

        var peak = 0.0
        for v in samples {
            peak = max(peak, abs(v))
        }
        let gain = peak > 1e-6 ? targetPeak / peak : 1.0
        let normDrive = tanh(drive)
        let total = samples.count
        for i in 0..<total {
            let fade = (fadeFrames > 0 && i > total - fadeFrames) ? Double(total - i) / Double(fadeFrames) : 1.0
            let x = samples[i] * gain
            channel[i] = Float((tanh(x * drive) / normDrive) * fade)
        }
        return buffer
    }

    private func addCoinModalStrike(
        into buf: inout [Double],
        startTime: Double,
        f0: Double,
        amp: Double,
        baseDecay: Double,
        brightness: Double,
        clickAmount: Double,
        clickFreq: Double,
        rng: inout SeededRNG
    ) {
        // Circular cast-bronze coin with center hole: inharmonic Chladni/Bessel ratios + doublet shimmer
        let modes: [(ratio: Double, amp: Double, decayMul: Double)] = [
            (1.000, 0.70, 1.00),
            (1.008, 0.38, 1.06),
            (1.594, 0.95, 1.22),
            (2.136, 0.90, 1.48),
            (2.296, 0.58, 1.65),
            (2.917, 0.65 * brightness, 2.05),
            (3.156, 0.44 * brightness, 2.40),
            (3.599, 0.32 * brightness, 2.95)
        ]

        let startSample = Int(startTime * sampleRate)
        guard startSample < buf.count else { return }

        let tailSeconds = min(0.32, 8.5 / max(10.0, baseDecay))
        let len = min(buf.count - startSample, Int(tailSeconds * sampleRate))
        guard len > 0 else { return }

        let attackSamples = max(1, Int(0.00025 * sampleRate))
        var strikeBuf = [Double](repeating: 0, count: len)

        for m in modes {
            let f = f0 * m.ratio
            if f > 19200.0 { continue }
            let locVar = 0.72 + 0.56 * rng.nextUnit()
            let modeAmp = m.amp * locVar
            let decay = baseDecay * m.decayMul
            let phase = rng.nextUnit() * 2.0 * .pi

            let w = 2.0 * .pi * f / sampleRate
            let r = exp(-decay / sampleRate)
            let dcr = cos(w) * r
            let dsr = sin(w) * r
            var re = modeAmp * cos(phase)
            var im = modeAmp * sin(phase)

            let modeLen = min(len, Int(8.5 / max(1.0, decay) * sampleRate))
            for i in 0..<modeLen {
                strikeBuf[i] += im
                let nextRe = re * dcr - im * dsr
                im = im * dcr + re * dsr
                re = nextRe
            }
        }

        let clickLen = min(len, Int(0.0045 * sampleRate))
        if clickLen > 0 {
            var clickBP = Biquad.bandpass(freq: clickFreq, q: 1.4, fs: sampleRate)
            var clickHP = Biquad.highpass(freq: 3800.0, q: 0.707, fs: sampleRate)
            let clickDecayStep = exp(-1150.0 / sampleRate)
            var clickEnv = 1.0
            let clickGain = clickAmount * 2.4
            for i in 0..<clickLen {
                let tick = clickHP.process(clickBP.process(rng.nextSigned() * clickEnv))
                strikeBuf[i] += tick * clickGain
                clickEnv *= clickDecayStep
            }
        }

        for i in 0..<len {
            let attack = i < attackSamples ? Double(i) / Double(attackSamples) : 1.0
            buf[startSample + i] += strikeBuf[i] * attack * amp
        }
    }

    private func addWoodTap(into buf: inout [Double], startTime: Double, amp: Double, rng: inout SeededRNG) {
        let startSample = Int(startTime * sampleRate)
        guard startSample < buf.count else { return }
        let len = min(buf.count - startSample, Int(0.035 * sampleRate))
        let f1 = 290.0 + 40.0 * rng.nextSigned()
        let f2 = 640.0 + 70.0 * rng.nextSigned()
        for i in 0..<len {
            let dt = Double(i) / sampleRate
            let env = exp(-dt * 165.0) * min(1.0, dt / 0.0008)
            let s = (sin(2.0 * .pi * f1 * dt) * 0.6 + sin(2.0 * .pi * f2 * dt) * 0.4) * env
            buf[startSample + i] += s * amp
        }
    }

    private func addPlateStrike(
        into buf: inout [Double],
        startTime: Double,
        f0: Double,
        amp: Double,
        baseDecay: Double,
        brightness: Double,
        clackAmount: Double,
        clackFreq: Double,
        rng: inout SeededRNG
    ) {
        // Thick solid metal plate modes (dense inharmonic cluster, tightly damped)
        let modes: [(ratio: Double, amp: Double, decayMul: Double)] = [
            (1.000, 0.55, 1.00),
            (1.018, 0.28, 1.08),
            (1.378, 0.72, 1.18),
            (1.714, 0.85, 1.32),
            (2.238, 0.78, 1.50),
            (2.681, 0.65, 1.72),
            (3.194, 0.56 * brightness, 1.98),
            (3.847, 0.45 * brightness, 2.30),
            (4.421, 0.36 * brightness, 2.65),
            (5.182, 0.26 * brightness, 3.10),
            (6.048, 0.18 * brightness, 3.60)
        ]

        let startSample = Int(startTime * sampleRate)
        guard startSample < buf.count else { return }

        let tailSeconds = min(0.36, 8.5 / max(12.0, baseDecay))
        let len = min(buf.count - startSample, Int(tailSeconds * sampleRate))
        guard len > 0 else { return }

        let attackSamples = max(1, Int(0.00045 * sampleRate))
        var strikeBuf = [Double](repeating: 0, count: len)

        for m in modes {
            let f = f0 * m.ratio
            if f > 18500.0 { continue }
            let locVar = 0.75 + 0.50 * rng.nextUnit()
            let modeAmp = m.amp * locVar
            let decay = baseDecay * m.decayMul
            let phase = rng.nextUnit() * 2.0 * .pi

            let w = 2.0 * .pi * f / sampleRate
            let r = exp(-decay / sampleRate)
            let dcr = cos(w) * r
            let dsr = sin(w) * r
            var re = modeAmp * cos(phase)
            var im = modeAmp * sin(phase)

            let modeLen = min(len, Int(8.5 / max(1.0, decay) * sampleRate))
            for i in 0..<modeLen {
                strikeBuf[i] += im
                let nextRe = re * dcr - im * dsr
                im = im * dcr + re * dsr
                re = nextRe
            }
        }

        let clackLen = min(len, Int(0.009 * sampleRate))
        if clackLen > 0 {
            var bp = Biquad.bandpass(freq: clackFreq, q: 1.1, fs: sampleRate)
            var hp = Biquad.highpass(freq: 1400.0, q: 0.707, fs: sampleRate)
            let clackDecayStep = exp(-520.0 / sampleRate)
            var clackEnv = 1.0
            let clackGain = clackAmount * 2.6
            for i in 0..<clackLen {
                let clack = hp.process(bp.process(rng.nextSigned() * clackEnv))
                strikeBuf[i] += clack * clackGain
                clackEnv *= clackDecayStep
            }
        }

        for i in 0..<len {
            let attack = i < attackSamples ? Double(i) / Double(attackSamples) : 1.0
            buf[startSample + i] += strikeBuf[i] * attack * amp
        }
    }

    private func addWeightThump(
        into buf: inout [Double],
        startTime: Double,
        baseFreq: Double,
        amp: Double,
        decay: Double,
        rng: inout SeededRNG
    ) {
        let startSample = Int(startTime * sampleRate)
        guard startSample < buf.count else { return }
        let len = min(buf.count - startSample, Int(0.08 * sampleRate))
        var lp = Biquad.lowpass(freq: 520.0, q: 0.85, fs: sampleRate)
        let f1 = baseFreq
        let f2 = baseFreq * 1.92
        for i in 0..<len {
            let dt = Double(i) / sampleRate
            let attack = min(1.0, dt / 0.0012)
            let fInst = f1 * (1.0 + 0.35 * exp(-dt * 180.0))
            let body = (sin(2.0 * .pi * fInst * dt) * 0.75 + sin(2.0 * .pi * f2 * dt) * 0.25) * exp(-dt * decay)
            let impactNoise = dt < 0.014 ? lp.process(rng.nextSigned() * exp(-dt * 260.0)) * 0.85 : 0.0
            buf[startSample + i] += (body + impactNoise) * attack * amp
        }
    }

    private func addMetalScrape(
        into buf: inout [Double],
        startTime: Double,
        duration: Double,
        centerFreq: Double,
        amp: Double,
        rng: inout SeededRNG
    ) {
        let startSample = Int(startTime * sampleRate)
        guard startSample < buf.count else { return }
        let len = min(buf.count - startSample, Int(duration * sampleRate))
        var bp1 = Biquad.bandpass(freq: centerFreq, q: 2.2, fs: sampleRate)
        var bp2 = Biquad.bandpass(freq: centerFreq * 1.62, q: 2.8, fs: sampleRate)
        for i in 0..<len {
            let u = Double(i) / Double(max(1, len))
            let env = sin(u * .pi) * pow(u, 0.4)
            let x = rng.nextSigned()
            let y = (bp1.process(x) * 0.65 + bp2.process(x) * 0.35) * env
            buf[startSample + i] += y * amp
        }
    }

    /// Synthesizes weighty antique bronze Japanese cash coins (*mon*) cascading and clattering onto a wooden tray.
    private func makeCoinClinkBuffer(variation: Int) -> AVAudioPCMBuffer? {
        let duration = 0.44
        var buf = [Double](repeating: 0, count: Int(duration * sampleRate))
        let seed = 0xC01A_3003 &+ (UInt64(bitPattern: Int64(variation)) &* 0x9E37_79B9_7F4A_7C15)
        var rng = SeededRNG(seed: seed)

        let pitchOffsets: [Double] = [1.0, 0.96, 1.035, 0.985, 1.02]
        let offsetIdx = Int(UInt(bitPattern: variation) % UInt(pitchOffsets.count))
        let shift = pitchOffsets[offsetIdx]
        let coins = [3680.0 * shift, 4120.0 * shift, 4590.0 * shift, 3910.0 * shift]

        // 3 cast-bronze coins tumbling in rapid succession with accelerating damped settles
        let events: [(t: Double, cA: Int, cB: Int, amp: Double, decay: Double, wood: Double)] = [
            (0.000, 0, 1, 0.95, 34.0, 0.22),
            (0.022, 1, 2, 0.80, 38.0, 0.16),
            (0.039, 0, 3, 0.62, 46.0, 0.12),
            (0.058, 2, 3, 0.85, 36.0, 0.18),
            (0.081, 1, 0, 0.52, 50.0, 0.09),
            (0.099, 2, 1, 0.38, 60.0, 0.06),
            (0.114, 3, 0, 0.26, 72.0, 0.04),
            (0.127, 2, 3, 0.16, 85.0, 0.02),
            (0.138, 1, 2, 0.09, 98.0, 0.00)
        ]

        for e in events {
            addCoinModalStrike(
                into: &buf,
                startTime: e.t,
                f0: coins[e.cA],
                amp: e.amp * 0.72,
                baseDecay: e.decay,
                brightness: 0.92,
                clickAmount: 0.95,
                clickFreq: 7600,
                rng: &rng
            )
            addCoinModalStrike(
                into: &buf,
                startTime: e.t + 0.0007,
                f0: coins[e.cB],
                amp: e.amp * 0.55,
                baseDecay: e.decay * 1.15,
                brightness: 0.88,
                clickAmount: 0.50,
                clickFreq: 9000,
                rng: &rng
            )
            if e.wood > 0 {
                addWoodTap(into: &buf, startTime: e.t + 0.001, amp: e.wood, rng: &rng)
            }
        }

        return makePCMBuffer(from: buf, targetPeak: 0.42, fadeFrames: 441, drive: 1.08)
    }

    /// Synthesizes a hammered solid gold plate (*koban* / slab) sliding briefly and dropping flat into its tray slot.
    private func makeGoldClangBuffer(variation: Int) -> AVAudioPCMBuffer? {
        let duration = 0.42
        var buf = [Double](repeating: 0, count: Int(duration * sampleRate))
        let seed = 0x601D_3003 &+ (UInt64(bitPattern: Int64(variation)) &* 0xBF58_476D_1CE4_E5B9)
        var rng = SeededRNG(seed: seed)

        let pitchOffsets: [Double] = [1.0, 0.975, 1.025, 0.99]
        let offsetIdx = Int(UInt(bitPattern: variation) % UInt(pitchOffsets.count))
        let shift = pitchOffsets[offsetIdx]
        let fPlate = 2120.0 * shift

        // Brief metallic edge slide-in kiss
        addMetalScrape(into: &buf, startTime: 0.000, duration: 0.026, centerFreq: 4200 * shift, amp: 0.42, rng: &rng)
        addPlateStrike(
            into: &buf,
            startTime: 0.004,
            f0: fPlate * 1.07,
            amp: 0.24,
            baseDecay: 34.0,
            brightness: 1.05,
            clackAmount: 0.55,
            clackFreq: 5600,
            rng: &rng
        )

        // Heavy flat plate drop into tray slot
        addWeightThump(into: &buf, startTime: 0.024, baseFreq: 152.0 * shift, amp: 1.15, decay: 62.0, rng: &rng)
        addPlateStrike(
            into: &buf,
            startTime: 0.024,
            f0: fPlate,
            amp: 0.72,
            baseDecay: 21.0,
            brightness: 1.05,
            clackAmount: 1.05,
            clackFreq: 4600,
            rng: &rng
        )
        addPlateStrike(
            into: &buf,
            startTime: 0.025,
            f0: fPlate * 0.81,
            amp: 0.38,
            baseDecay: 28.0,
            brightness: 0.85,
            clackAmount: 0.40,
            clackFreq: 3600,
            rng: &rng
        )

        // Tight flat settle clack
        addWeightThump(into: &buf, startTime: 0.056, baseFreq: 168.0 * shift, amp: 0.42, decay: 82.0, rng: &rng)
        addPlateStrike(
            into: &buf,
            startTime: 0.056,
            f0: fPlate * 1.01,
            amp: 0.30,
            baseDecay: 40.0,
            brightness: 0.90,
            clackAmount: 0.80,
            clackFreq: 5100,
            rng: &rng
        )

        return makePCMBuffer(from: buf, targetPeak: 0.48, fadeFrames: 660, drive: 1.12)
    }

    private func makeMelodicBuffer(for effect: SoundEffect) -> AVAudioPCMBuffer? {
        let spec: (freqs: [Double], duration: Double, gain: Float)
        switch effect {
        case .diceRoll:
            spec = ([260, 340, 290, 410], 0.16, 0.16)
        case .meepleMove:
            spec = ([320, 240], 0.08, 0.18)
        case .coinGain:
            spec = ([880, 1175], 0.14, 0.14)
        case .goldSlab:
            spec = ([523, 659, 784, 1046], 0.28, 0.18)
        case .tileFlip:
            spec = ([480, 620], 0.09, 0.14)
        case .waveClaim:
            spec = ([392, 494, 587], 0.22, 0.15)
        case .endgame:
            spec = ([523, 659, 784, 1046, 1318], 0.42, 0.18)
        }

        guard let format = AVAudioFormat(standardFormatWithSampleRate: sampleRate, channels: 1) else {
            return nil
        }
        let frameCount = AVAudioFrameCount(spec.duration * sampleRate)
        guard let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frameCount) else {
            return nil
        }
        buffer.frameLength = frameCount
        guard let channel = buffer.floatChannelData?[0] else { return nil }

        let total = Int(frameCount)
        let segment = max(1, total / spec.freqs.count)
        for i in 0..<total {
            let t = Double(i) / sampleRate
            let segIndex = min(spec.freqs.count - 1, i / segment)
            let localProgress = Double(i % segment) / Double(segment)
            let envelope = sin(localProgress * .pi)
            let wave = sin(2.0 * .pi * spec.freqs[segIndex] * t)
            channel[i] = Float(wave * envelope) * spec.gain
        }
        return buffer
    }
}

@MainActor
public final class NoOpSoundEngine: SoundPlaying {
    public var isSoundEffectsEnabled: Bool = true
    public var isAmbienceEnabled: Bool = true
    public private(set) var playedEffects: [SoundEffect] = []

    public init(isSoundEffectsEnabled: Bool = true, isAmbienceEnabled: Bool = true) {
        self.isSoundEffectsEnabled = isSoundEffectsEnabled
        self.isAmbienceEnabled = isAmbienceEnabled
    }

    public func play(_ effect: SoundEffect) {
        guard isSoundEffectsEnabled else { return }
        playedEffects.append(effect)
    }
}
