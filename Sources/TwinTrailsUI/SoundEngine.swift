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
    var isMuted: Bool { get set }
    func play(_ effect: SoundEffect)
}

@MainActor
public final class SynthesizedSoundEngine: SoundPlaying {
    private static let muteDefaultsKey = "TwinTrails.SoundMuted"

    public var isMuted: Bool {
        didSet {
            UserDefaults.standard.set(isMuted, forKey: Self.muteDefaultsKey)
        }
    }

    private var engine: AVAudioEngine?
    private var playerNode: AVAudioPlayerNode?
    private let sampleRate: Double = 44100.0
    private var audioAvailable = false

    public init(enableHardware: Bool = true) {
        self.isMuted = UserDefaults.standard.bool(forKey: Self.muteDefaultsKey)
        if enableHardware {
            setupAudioEngine()
        }
    }

    private func setupAudioEngine() {
        let engine = AVAudioEngine()
        let node = AVAudioPlayerNode()
        engine.attach(node)
        guard let format = AVAudioFormat(standardFormatWithSampleRate: sampleRate, channels: 1) else {
            return
        }
        engine.connect(node, to: engine.mainMixerNode, format: format)
        do {
            try engine.start()
            self.engine = engine
            self.playerNode = node
            self.audioAvailable = true
        } catch {
            // Gracefully stay silent in headless or audio-restricted environments.
            self.audioAvailable = false
        }
    }

    public func play(_ effect: SoundEffect) {
        guard !isMuted, audioAvailable, let node = playerNode, let engine, engine.isRunning else { return }
        guard let buffer = makeBuffer(for: effect) else { return }
        if !node.isPlaying {
            node.play()
        }
        node.scheduleBuffer(buffer, at: nil, options: [], completionHandler: nil)
    }

    private func makeBuffer(for effect: SoundEffect) -> AVAudioPCMBuffer? {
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
    public var isMuted: Bool = false
    public private(set) var playedEffects: [SoundEffect] = []

    public init() {}

    public func play(_ effect: SoundEffect) {
        guard !isMuted else { return }
        playedEffects.append(effect)
    }
}
