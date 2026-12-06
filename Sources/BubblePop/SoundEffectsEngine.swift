import Foundation
import AVFoundation
#if canImport(BubbleAudioDSP)
import BubbleAudioDSP
#endif

/// Real-time-safe procedural sound effects host.
/// The AVAudioSourceNode is built in a `nonisolated` helper so its render block never
/// inherits `@MainActor` dynamic isolation, and captures ONLY the opaque C synth pointer.
@MainActor
public final class SoundEffectsEngine {
    private var engine: AVAudioEngine?
    private var sourceNode: AVAudioSourceNode?
    private var dsp: OpaquePointer?
    private var configObserver: NSObjectProtocol?
    #if os(iOS)
    private var interruptionObserver: NSObjectProtocol?
    #endif

    public init() {}

    deinit {
        if let configObserver {
            NotificationCenter.default.removeObserver(configObserver)
        }
        #if os(iOS)
        if let interruptionObserver {
            NotificationCenter.default.removeObserver(interruptionObserver)
        }
        #endif
        if let engine {
            engine.stop()
        }
        if let dsp {
            bubble_audio_destroy(dsp)
        }
    }

    public func play(_ event: SoundEffectEvent) {
        ensureStarted()
        guard let dsp else { return }

        switch event {
        case .launch:
            _ = bubble_audio_enqueue(dsp, BUBBLE_SFX_LAUNCH, 0, 0)
        case .bounce:
            _ = bubble_audio_enqueue(dsp, BUBBLE_SFX_BOUNCE, 0, 0)
        case .snap:
            _ = bubble_audio_enqueue(dsp, BUBBLE_SFX_SNAP, 0, 0)
        case let .pop(count, combo):
            _ = bubble_audio_enqueue(dsp, BUBBLE_SFX_POP, Int32(count), Int32(combo))
        case let .drop(count):
            _ = bubble_audio_enqueue(dsp, BUBBLE_SFX_DROP, Int32(count), 0)
        case .bomb:
            _ = bubble_audio_enqueue(dsp, BUBBLE_SFX_BOMB, 0, 0)
        case .ceilingDrop:
            _ = bubble_audio_enqueue(dsp, BUBBLE_SFX_CEILING, 0, 0)
        case .swap:
            _ = bubble_audio_enqueue(dsp, BUBBLE_SFX_SWAP, 0, 0)
        case .stageWin:
            _ = bubble_audio_enqueue(dsp, BUBBLE_SFX_WIN, 0, 0)
        case .gameOver:
            _ = bubble_audio_enqueue(dsp, BUBBLE_SFX_LOSE, 0, 0)
        }
    }

    public func stop() {
        if let configObserver {
            NotificationCenter.default.removeObserver(configObserver)
            self.configObserver = nil
        }
        #if os(iOS)
        if let interruptionObserver {
            NotificationCenter.default.removeObserver(interruptionObserver)
            self.interruptionObserver = nil
        }
        #endif
        engine?.stop()
        if let engine, let sourceNode {
            engine.detach(sourceNode)
        }
        sourceNode = nil
        engine = nil
        if let dsp {
            bubble_audio_destroy(dsp)
            self.dsp = nil
        }
    }

    /// Constructed outside `@MainActor` so Swift never injects a main-queue assertion
    /// into CoreAudio's real-time IO render callback.
    private nonisolated static func makeSourceNode(
        format: AVAudioFormat,
        dsp: OpaquePointer
    ) -> AVAudioSourceNode {
        AVAudioSourceNode(format: format) { _, _, frameCount, audioBufferList -> OSStatus in
            let buffers = UnsafeMutableAudioBufferListPointer(audioBufferList)
            guard buffers.count >= 2,
                  let left = buffers[0].mData?.assumingMemoryBound(to: Float.self),
                  let right = buffers[1].mData?.assumingMemoryBound(to: Float.self)
            else {
                return noErr
            }
            bubble_audio_render(dsp, left, right, Int32(frameCount))
            return noErr
        }
    }

    private func ensureStarted() {
        if let engine, engine.isRunning, dsp != nil {
            return
        }
        if engine != nil || dsp != nil {
            stop()
        }

        #if os(iOS)
        let session = AVAudioSession.sharedInstance()
        try? session.setCategory(.ambient, options: [.mixWithOthers])
        try? session.setActive(true)
        #endif

        let audioEngine = AVAudioEngine()
        let outputFormat = audioEngine.outputNode.outputFormat(forBus: 0)
        let sampleRate = outputFormat.sampleRate > 0 ? outputFormat.sampleRate : 48_000.0
        guard let format = AVAudioFormat(standardFormatWithSampleRate: sampleRate, channels: 2) else {
            return
        }
        guard let createdDSP = bubble_audio_create(sampleRate, 0xB0BB_1E01) else {
            return
        }

        let node = Self.makeSourceNode(format: format, dsp: createdDSP)
        audioEngine.attach(node)
        audioEngine.connect(node, to: audioEngine.mainMixerNode, format: format)

        do {
            try audioEngine.start()
            self.engine = audioEngine
            self.sourceNode = node
            self.dsp = createdDSP

            configObserver = NotificationCenter.default.addObserver(
                forName: .AVAudioEngineConfigurationChange,
                object: audioEngine,
                queue: .main
            ) { [weak self] _ in
                Task { @MainActor [weak self] in
                    self?.stop()
                }
            }
            #if os(iOS)
            interruptionObserver = NotificationCenter.default.addObserver(
                forName: AVAudioSession.interruptionNotification,
                object: nil,
                queue: .main
            ) { [weak self] _ in
                Task { @MainActor [weak self] in
                    self?.stop()
                }
            }
            #endif
        } catch {
            audioEngine.detach(node)
            bubble_audio_destroy(createdDSP)
        }
    }
}
