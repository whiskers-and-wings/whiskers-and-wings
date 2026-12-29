import Foundation
import AVFoundation
#if canImport(WhiskersCore)
import WhiskersCore
#endif
#if canImport(WhiskersAudioDSP)
import WhiskersAudioDSP
#endif

/// Real-time-safe procedural sound effects + optional ambient pad host.
/// The AVAudioSourceNode is built in a `nonisolated` helper so its render block never
/// inherits `@MainActor` dynamic isolation, and captures ONLY the opaque C synth pointer.
@MainActor
public final class SoundEffectsEngine {
    private static let startFailureCooldown: Duration = .seconds(1.5)
    private static let deferredStopTimeout: Duration = .milliseconds(600)
    private static let deferredStopPollInterval: Duration = .milliseconds(25)
    private static let idleAutoStopDelay: Duration = .seconds(5)

    private var engine: AVAudioEngine?
    private var sourceNode: AVAudioSourceNode?
    private var dsp: OpaquePointer?
    private var activeSampleRate: Double = 0
    private var configObserver: NSObjectProtocol?
    private var ambientEnabled: Bool = false
    private var sfxEnabled: Bool = false
    private var ambientWorld: WorldTheme = .redPandaGrove
    private var isBackgrounded: Bool = false
    private var isInterrupted: Bool = false
    private var lastStartFailureTime: ContinuousClock.Instant?
    private var deferredStopTask: Task<Void, Never>?
    private var idleStopTask: Task<Void, Never>?
    #if os(iOS)
    private var interruptionObserver: NSObjectProtocol?
    private var routeChangeObserver: NSObjectProtocol?
    private var mediaServicesResetObserver: NSObjectProtocol?
    #endif

    public init() {
        #if os(iOS)
        installSessionObservers()
        #endif
    }

    deinit {
        deferredStopTask?.cancel()
        idleStopTask?.cancel()
        if let configObserver {
            NotificationCenter.default.removeObserver(configObserver)
        }
        #if os(iOS)
        if let interruptionObserver {
            NotificationCenter.default.removeObserver(interruptionObserver)
        }
        if let routeChangeObserver {
            NotificationCenter.default.removeObserver(routeChangeObserver)
        }
        if let mediaServicesResetObserver {
            NotificationCenter.default.removeObserver(mediaServicesResetObserver)
        }
        #endif
        if let engine {
            engine.stop()
        }
        if let dsp {
            bubble_audio_destroy(dsp)
        }
    }

    public func setAmbient(enabled: Bool, world: WorldTheme, sfxEnabled: Bool) {
        ambientEnabled = enabled
        ambientWorld = world
        self.sfxEnabled = sfxEnabled

        if enabled {
            cancelTimers()
            guard !isBackgrounded, !isInterrupted else { return }
            ensureStarted()
            if let dsp {
                bubble_audio_set_ambient(dsp, true, Int32(world.rawValue))
            }
        } else if let dsp {
            bubble_audio_set_ambient(dsp, false, Int32(world.rawValue))
            if !sfxEnabled {
                if whiskers_dsp_is_silent(dsp) {
                    stop()
                } else {
                    scheduleDeferredStop()
                }
            } else {
                deferredStopTask?.cancel()
                deferredStopTask = nil
                scheduleIdleAutoStop()
            }
        }
    }

    public func pauseForBackground() {
        isBackgrounded = true
        stop()
    }

    public func resumeIfNeeded() {
        isBackgrounded = false
        lastStartFailureTime = nil
        guard !isInterrupted else { return }
        if ambientEnabled || sfxEnabled {
            ensureStarted()
            if ambientEnabled, let dsp {
                bubble_audio_set_ambient(dsp, true, Int32(ambientWorld.rawValue))
            } else if !ambientEnabled {
                scheduleIdleAutoStop()
            }
        }
    }

    public func play(_ event: SoundEffectEvent) {
        guard !isBackgrounded, !isInterrupted else { return }
        sfxEnabled = true
        deferredStopTask?.cancel()
        deferredStopTask = nil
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
        case let .bucket(index):
            _ = bubble_audio_enqueue(dsp, BUBBLE_SFX_BUCKET, Int32(index), 0)
        case .fireball:
            _ = bubble_audio_enqueue(dsp, BUBBLE_SFX_FIREBALL, 0, 0)
        case .beam:
            _ = bubble_audio_enqueue(dsp, BUBBLE_SFX_BEAM, 0, 0)
        case .superBeam:
            _ = bubble_audio_enqueue(dsp, BUBBLE_SFX_SUPER_BEAM, 0, 0)
        case .beamReady:
            _ = bubble_audio_enqueue(dsp, BUBBLE_SFX_BEAM_READY, 0, 0)
        case .iceCrack:
            _ = bubble_audio_enqueue(dsp, BUBBLE_SFX_ICE_CRACK, 0, 0)
        case .lightning:
            _ = bubble_audio_enqueue(dsp, BUBBLE_SFX_LIGHTNING, 0, 0)
        case let .animalCall(world, voiceIndex):
            _ = bubble_audio_enqueue(dsp, BUBBLE_SFX_ANIMAL_CALL, Int32(world.rawValue), Int32(voiceIndex))
        case .woodCrack:
            _ = bubble_audio_enqueue(dsp, BUBBLE_SFX_WOOD_CRACK, 0, 0)
        case .woodBreak:
            _ = bubble_audio_enqueue(dsp, BUBBLE_SFX_WOOD_BREAK, 0, 0)
        case .cloudPoof:
            _ = bubble_audio_enqueue(dsp, BUBBLE_SFX_CLOUD_POOF, 0, 0)
        case .blackHole:
            _ = bubble_audio_enqueue(dsp, BUBBLE_SFX_BLACK_HOLE, 0, 0)
        case .paintSplash:
            _ = bubble_audio_enqueue(dsp, BUBBLE_SFX_PAINT_SPLASH, 0, 0)
        case .plusMoves:
            _ = bubble_audio_enqueue(dsp, BUBBLE_SFX_PLUS_MOVES, 0, 0)
        case .minusMoves:
            _ = bubble_audio_enqueue(dsp, BUBBLE_SFX_MINUS_MOVES, 0, 0)
        case .boosterEquip:
            _ = bubble_audio_enqueue(dsp, BUBBLE_SFX_BOOSTER_EQUIP, 0, 0)
        case .fireballReady:
            _ = bubble_audio_enqueue(dsp, BUBBLE_SFX_FIREBALL_READY, 0, 0)
        case let .finaleLaunch(index):
            _ = bubble_audio_enqueue(dsp, BUBBLE_SFX_FINALE_LAUNCH, Int32(index), 0)
        }

        if !ambientEnabled {
            scheduleIdleAutoStop()
        }
    }

    public func stop() {
        cancelTimers()
        if let configObserver {
            NotificationCenter.default.removeObserver(configObserver)
            self.configObserver = nil
        }
        engine?.stop()
        if let engine, let sourceNode {
            engine.detach(sourceNode)
        }
        sourceNode = nil
        engine = nil
        activeSampleRate = 0
        if let dsp {
            bubble_audio_destroy(dsp)
            self.dsp = nil
        }
    }

    private func cancelTimers() {
        deferredStopTask?.cancel()
        deferredStopTask = nil
        idleStopTask?.cancel()
        idleStopTask = nil
    }

    private func scheduleDeferredStop() {
        deferredStopTask?.cancel()
        idleStopTask?.cancel()
        idleStopTask = nil
        deferredStopTask = Task { @MainActor [weak self] in
            let deadline = ContinuousClock.now + Self.deferredStopTimeout
            while !Task.isCancelled {
                guard let self else { return }
                if self.ambientEnabled || self.sfxEnabled {
                    self.deferredStopTask = nil
                    return
                }
                guard let dsp = self.dsp else {
                    self.deferredStopTask = nil
                    return
                }
                if whiskers_dsp_is_silent(dsp) || ContinuousClock.now >= deadline {
                    self.deferredStopTask = nil
                    self.stop()
                    return
                }
                try? await Task.sleep(for: Self.deferredStopPollInterval)
            }
        }
    }

    private func scheduleIdleAutoStop() {
        idleStopTask?.cancel()
        guard !ambientEnabled, engine != nil else {
            idleStopTask = nil
            return
        }
        idleStopTask = Task { @MainActor [weak self] in
            var silentSince: ContinuousClock.Instant?
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(1))
                guard !Task.isCancelled, let self else { return }
                if self.ambientEnabled || self.engine == nil {
                    self.idleStopTask = nil
                    return
                }
                guard let dsp = self.dsp else {
                    self.idleStopTask = nil
                    return
                }
                if whiskers_dsp_is_silent(dsp) {
                    let now = ContinuousClock.now
                    if let silentSince {
                        if now - silentSince >= Self.idleAutoStopDelay {
                            self.idleStopTask = nil
                            self.stop()
                            return
                        }
                    } else {
                        silentSince = now
                    }
                } else {
                    silentSince = nil
                }
            }
        }
    }

    private nonisolated static func zeroAllBuffers(_ buffers: UnsafeMutableAudioBufferListPointer) {
        for i in 0..<buffers.count {
            if let data = buffers[i].mData, buffers[i].mDataByteSize > 0 {
                memset(data, 0, Int(buffers[i].mDataByteSize))
            }
        }
    }

    private nonisolated static func makeSourceNode(
        format: AVAudioFormat,
        dsp: OpaquePointer
    ) -> AVAudioSourceNode {
        AVAudioSourceNode(format: format) { isSilence, _, frameCount, audioBufferList -> OSStatus in
            let buffers = UnsafeMutableAudioBufferListPointer(audioBufferList)
            let floatSize = UInt32(MemoryLayout<Float>.size)

            guard frameCount > 0,
                  buffers.count >= 2,
                  let leftRaw = buffers[0].mData,
                  let rightRaw = buffers[1].mData
            else {
                Self.zeroAllBuffers(buffers)
                isSilence.pointee = true
                return noErr
            }

            let leftCapacity = buffers[0].mDataByteSize / floatSize
            let rightCapacity = buffers[1].mDataByteSize / floatSize
            let safeFrames = min(frameCount, min(min(leftCapacity, rightCapacity), UInt32(Int32.max)))

            guard safeFrames > 0 else {
                Self.zeroAllBuffers(buffers)
                isSilence.pointee = true
                return noErr
            }

            let left = leftRaw.assumingMemoryBound(to: Float.self)
            let right = rightRaw.assumingMemoryBound(to: Float.self)
            bubble_audio_render(dsp, left, right, Int32(safeFrames))

            let renderedBytes = Int(safeFrames) * MemoryLayout<Float>.size
            if Int(buffers[0].mDataByteSize) > renderedBytes {
                memset(leftRaw.advanced(by: renderedBytes), 0, Int(buffers[0].mDataByteSize) - renderedBytes)
            }
            if Int(buffers[1].mDataByteSize) > renderedBytes {
                memset(rightRaw.advanced(by: renderedBytes), 0, Int(buffers[1].mDataByteSize) - renderedBytes)
            }
            if buffers.count > 2 {
                for i in 2..<buffers.count {
                    if let data = buffers[i].mData, buffers[i].mDataByteSize > 0 {
                        memset(data, 0, Int(buffers[i].mDataByteSize))
                    }
                }
            }

            if whiskers_dsp_is_silent(dsp) {
                var allZero = true
                for i in 0..<Int(safeFrames) {
                    if left[i] != 0.0 || right[i] != 0.0 {
                        allZero = false
                        break
                    }
                }
                isSilence.pointee = ObjCBool(allZero)
            } else {
                isSilence.pointee = false
            }

            return noErr
        }
    }

    private func handleConfigurationChange() {
        stop()
        if ambientEnabled && !isBackgrounded && !isInterrupted {
            ensureStarted()
        }
    }

    #if os(iOS)
    private func installSessionObservers() {
        let session = AVAudioSession.sharedInstance()
        interruptionObserver = NotificationCenter.default.addObserver(
            forName: AVAudioSession.interruptionNotification,
            object: session,
            queue: .main
        ) { [weak self] notification in
            MainActor.assumeIsolated {
                guard let self,
                      notification.object as AnyObject? === AVAudioSession.sharedInstance()
                else { return }
                if let raw = notification.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt {
                    self.handleInterruption(typeRawValue: raw)
                } else {
                    self.isInterrupted = false
                    self.stop()
                }
            }
        }

        routeChangeObserver = NotificationCenter.default.addObserver(
            forName: AVAudioSession.routeChangeNotification,
            object: session,
            queue: .main
        ) { [weak self] notification in
            MainActor.assumeIsolated {
                guard let self,
                      notification.object as AnyObject? === AVAudioSession.sharedInstance()
                else { return }
                let raw = notification.userInfo?[AVAudioSessionRouteChangeReasonKey] as? UInt
                self.handleRouteChange(reasonRawValue: raw)
            }
        }

        mediaServicesResetObserver = NotificationCenter.default.addObserver(
            forName: AVAudioSession.mediaServicesWereResetNotification,
            object: session,
            queue: .main
        ) { [weak self] notification in
            MainActor.assumeIsolated {
                guard let self,
                      notification.object as AnyObject? === AVAudioSession.sharedInstance()
                else { return }
                self.handleMediaServicesReset()
            }
        }
    }

    private func handleInterruption(typeRawValue: UInt) {
        guard let type = AVAudioSession.InterruptionType(rawValue: typeRawValue) else { return }
        switch type {
        case .began:
            isInterrupted = true
            cancelTimers()
            engine?.pause()
        case .ended:
            isInterrupted = false
            lastStartFailureTime = nil
            stop()
            if !isBackgrounded && (ambientEnabled || sfxEnabled) {
                ensureStarted()
                if !ambientEnabled {
                    scheduleIdleAutoStop()
                }
            }
        @unknown default:
            isInterrupted = false
            stop()
        }
    }

    private func handleRouteChange(reasonRawValue: UInt?) {
        guard let engine, !isBackgrounded, !isInterrupted else { return }
        let currentRate = engine.outputNode.outputFormat(forBus: 0).sampleRate
        let rateChanged = currentRate > 0 && activeSampleRate > 0 && abs(currentRate - activeSampleRate) > 1.0
        let needsRestart = !engine.isRunning || rateChanged
        guard needsRestart else { return }

        _ = reasonRawValue
        stop()
        if ambientEnabled {
            ensureStarted()
        }
    }

    private func handleMediaServicesReset() {
        isInterrupted = false
        lastStartFailureTime = nil
        stop()
        guard !isBackgrounded, ambientEnabled || sfxEnabled else { return }
        ensureStarted()
        if ambientEnabled, let dsp {
            bubble_audio_set_ambient(dsp, true, Int32(ambientWorld.rawValue))
        } else if !ambientEnabled {
            scheduleIdleAutoStop()
        }
    }
    #endif

    private func ensureStarted() {
        guard !isBackgrounded, !isInterrupted else { return }
        if let engine, engine.isRunning, dsp != nil {
            return
        }
        if let lastFailure = lastStartFailureTime,
           ContinuousClock.now - lastFailure < Self.startFailureCooldown {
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
            lastStartFailureTime = .now
            return
        }
        guard let createdDSP = bubble_audio_create(sampleRate, 0xB0BB_1E01) else {
            lastStartFailureTime = .now
            return
        }
        bubble_audio_set_ambient(createdDSP, ambientEnabled, Int32(ambientWorld.rawValue))

        let node = Self.makeSourceNode(format: format, dsp: createdDSP)
        audioEngine.attach(node)
        audioEngine.connect(node, to: audioEngine.mainMixerNode, format: format)

        do {
            try audioEngine.start()
            self.engine = audioEngine
            self.sourceNode = node
            self.dsp = createdDSP
            self.activeSampleRate = sampleRate
            self.lastStartFailureTime = nil

            configObserver = NotificationCenter.default.addObserver(
                forName: .AVAudioEngineConfigurationChange,
                object: audioEngine,
                queue: .main
            ) { [weak self] notification in
                MainActor.assumeIsolated {
                    guard let self,
                          let currentEngine = self.engine,
                          notification.object as AnyObject? === currentEngine
                    else { return }
                    self.handleConfigurationChange()
                }
            }
        } catch {
            lastStartFailureTime = .now
            audioEngine.detach(node)
            bubble_audio_destroy(createdDSP)
        }
    }
}
