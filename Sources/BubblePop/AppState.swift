import Foundation
import SwiftUI
#if canImport(BubbleCore)
import BubbleCore
#endif

public enum AppScreen: Equatable {
    case home
    case worldSelect
    case playing
    case settings
}

public enum SoundEffectEvent: Equatable, Sendable {
    case launch
    case bounce
    case snap
    case pop(count: Int, combo: Int)
    case drop(count: Int)
    case bomb
    case ceilingDrop
    case swap
    case stageWin
    case gameOver
}

public enum HapticEvent: Equatable, Sendable {
    case launch
    case bounce
    case pop(combo: Int)
    case bomb
    case ceilingDrop
    case win
    case lose
}

struct PopBurstEffect: Identifiable {
    let id = UUID()
    let position: Point2D
    let color: Color
    var age: Double = 0
    let duration: Double = 0.34
}

struct FallingBubbleEffect: Identifiable {
    let id = UUID()
    var position: Point2D
    var vx: Double
    var vy: Double
    let kind: BubbleKind
    var age: Double = 0
    let duration: Double = 0.95
}

struct FloatingScoreEffect: Identifiable {
    let id = UUID()
    var position: Point2D
    let text: String
    let accent: Color
    var age: Double = 0
    let duration: Double = 0.85
}

@MainActor
public final class AppState: ObservableObject {
    @Published public var screen: AppScreen = .home
    @Published public var preferences: GamePreferences
    @Published public var progress: PlayerProgress
    @Published public var selectedWorld: WorldTheme = .coastalGlass
    @Published public var engine: GameEngine
    @Published public var isPaused: Bool = false
    @Published public var isAimingDrag: Bool = false
    @Published public var isDragCancelled: Bool = false

    @Published var popBursts: [PopBurstEffect] = []
    @Published var fallingBubbles: [FallingBubbleEffect] = []
    @Published var scoreCallouts: [FloatingScoreEffect] = []
    @Published var shakeTimeRemaining: Double = 0

    public var onSoundEvent: ((SoundEffectEvent) -> Void)?
    public var onSoundEnabledChanged: ((Bool) -> Void)?
    public var onHapticEvent: ((HapticEvent) -> Void)?

    private let userDefaults: UserDefaults
    private var lastFrameDate: Date?
    private var effectRng = DeterministicRNG(seed: 0xEFEC_7001)

    public init(userDefaults: UserDefaults = .standard, initialScreen: AppScreen = .home) {
        self.userDefaults = userDefaults
        let loadedPrefs = GamePreferences.decode(from: userDefaults.data(forKey: GamePreferences.storageKey))
        let loadedProgress = PlayerProgress.decode(from: userDefaults.data(forKey: PlayerProgress.storageKey))
        self.preferences = loadedPrefs
        self.progress = loadedProgress
        self.engine = GameEngine(stageId: loadedProgress.highestUnlockedStage)
        self.screen = initialScreen
    }

    public func savePreferences() {
        userDefaults.set(preferences.encode(), forKey: GamePreferences.storageKey)
        onSoundEnabledChanged?(preferences.soundEnabled)
    }

    public func saveProgress() {
        userDefaults.set(progress.encode(), forKey: PlayerProgress.storageKey)
    }

    public func startPuzzle(stageId: Int) {
        engine = GameEngine(stageId: stageId)
        selectedWorld = engine.worldTheme
        resetTransientEffects()
        isPaused = false
        screen = .playing
    }

    public func startNextAvailablePuzzle() {
        startPuzzle(stageId: progress.highestUnlockedStage)
    }

    public func startEndless(seed: UInt64? = nil) {
        let chosenSeed = seed ?? progress.lastEndlessSeed
        progress.lastEndlessSeed = chosenSeed
        saveProgress()
        engine = GameEngine(endlessSeed: chosenSeed)
        resetTransientEffects()
        isPaused = false
        screen = .playing
    }

    public func rollNewEndlessSeed() {
        let nextSeed = effectRng.nextUInt64() ^ UInt64(Date().timeIntervalSince1970 * 1000)
        startEndless(seed: nextSeed == 0 ? 1 : nextSeed)
    }

    public func restartCurrentGame() {
        switch engine.mode {
        case let .puzzle(stageId):
            startPuzzle(stageId: stageId)
        case let .endless(seed):
            startEndless(seed: seed)
        }
    }

    public func advanceToNextStage() {
        guard case let .puzzle(stageId) = engine.mode, stageId < 30 else {
            screen = .worldSelect
            return
        }
        startPuzzle(stageId: stageId + 1)
    }

    public func swapBubbles() {
        guard !isPaused else { return }
        if engine.swapBubbles() {
            emitSound(.swap)
        }
    }

    public func nudgeAim(degrees deltaDegrees: Double) {
        guard !isPaused, engine.status == .ready else { return }
        let deltaRad = deltaDegrees * .pi / 180.0
        engine.setAimAngle(engine.aimAngleRadians + deltaRad)
    }

    public func updateAim(boardPoint: Point2D, isDragging: Bool) {
        guard !isPaused, engine.status == .ready else { return }
        isAimingDrag = isDragging
        if let angle = Ballistics.aimAngle(from: HexGrid.launcherOrigin, toward: boardPoint) {
            isDragCancelled = false
            engine.setAimAngle(angle)
        } else {
            isDragCancelled = isDragging
        }
    }

    public func endAimDrag(boardPoint: Point2D) {
        defer {
            isAimingDrag = false
            isDragCancelled = false
        }
        guard !isPaused, engine.status == .ready else { return }
        if let angle = Ballistics.aimAngle(from: HexGrid.launcherOrigin, toward: boardPoint) {
            engine.setAimAngle(angle)
            fireCurrentBubble()
        }
    }

    public func fireCurrentBubble() {
        guard !isPaused else { return }
        if engine.fire() {
            emitSound(.launch)
            emitHaptic(.launch)
        }
    }

    public func tick(now: Date) {
        guard screen == .playing, !isPaused else {
            lastFrameDate = nil
            return
        }
        let dt: Double
        if let previous = lastFrameDate {
            dt = min(0.05, max(0.0, now.timeIntervalSince(previous)))
        } else {
            dt = 1.0 / 60.0
        }
        lastFrameDate = now

        stepSimulation(dt: dt)
    }

    public func stepSimulation(dt: Double) {
        if engine.status == .firing {
            let resolution = engine.step(dt: dt)
            if engine.activeProjectile?.bouncedOnLastStep == true {
                emitSound(.bounce)
                emitHaptic(.bounce)
            }
            if let resolution {
                handleShotResolution(resolution)
            }
        }

        // Advance transient visual effects only when active (avoid idle @Published churn).
        if shakeTimeRemaining > 0 {
            shakeTimeRemaining = max(0, shakeTimeRemaining - dt)
        }

        if !popBursts.isEmpty {
            for index in popBursts.indices {
                popBursts[index].age += dt
            }
            popBursts.removeAll { $0.age >= $0.duration }
        }

        if !fallingBubbles.isEmpty {
            let gravity = 52.0
            for index in fallingBubbles.indices {
                fallingBubbles[index].age += dt
                fallingBubbles[index].vy += gravity * dt
                fallingBubbles[index].position.x += fallingBubbles[index].vx * dt
                fallingBubbles[index].position.y += fallingBubbles[index].vy * dt
            }
            fallingBubbles.removeAll { $0.age >= $0.duration }
        }

        if !scoreCallouts.isEmpty {
            for index in scoreCallouts.indices {
                scoreCallouts[index].age += dt
                scoreCallouts[index].position.y -= 2.4 * dt
            }
            scoreCallouts.removeAll { $0.age >= $0.duration }
        }
    }

    private func handleShotResolution(_ resolution: ShotResolution) {
        if resolution.bombDetonated {
            shakeTimeRemaining = 0.24
            emitSound(.bomb)
            emitHaptic(.bomb)
        } else if !resolution.popped.isEmpty {
            emitSound(.pop(count: resolution.popped.count, combo: resolution.comboCount))
            emitHaptic(.pop(combo: resolution.comboCount))
        } else {
            emitSound(.snap)
        }

        for popped in resolution.popped {
            popBursts.append(
                PopBurstEffect(
                    position: popped.position,
                    color: BubblePalette.accentColor(for: popped.kind)
                )
            )
        }

        if !resolution.dropped.isEmpty {
            emitSound(.drop(count: resolution.dropped.count))
            for dropped in resolution.dropped {
                let jitter = Double(effectRng.nextInt(upperBound: 100)) / 100.0 - 0.5
                fallingBubbles.append(
                    FallingBubbleEffect(
                        position: dropped.position,
                        vx: jitter * 6.0,
                        vy: -4.0 - abs(jitter) * 3.0,
                        kind: dropped.kind
                    )
                )
            }
        }

        if resolution.scoreAwarded > 0 {
            var label = "+\(resolution.scoreAwarded)"
            if resolution.comboCount >= 2 {
                label += "  x\(String(format: "%.1f", GameEngine.comboMultiplier(forCombo: resolution.comboCount)))"
            }
            if resolution.dropBonus > 0 {
                label += "  DROP!"
            }
            scoreCallouts.append(
                FloatingScoreEffect(
                    position: Point2D(
                        x: min(HexGrid.boardWidth - 2.6, max(2.6, resolution.snappedPosition.x)),
                        y: max(1.8, resolution.snappedPosition.y - 0.8)
                    ),
                    text: label,
                    accent: resolution.dropBonus > 0 ? Color.orange : BubblePalette.accentColor(for: resolution.snappedKind)
                )
            )
        }

        if resolution.ceilingDropped || resolution.endlessRowPushed {
            shakeTimeRemaining = max(shakeTimeRemaining, 0.22)
            emitSound(.ceilingDrop)
            emitHaptic(.ceilingDrop)
        }

        switch resolution.statusAfterShot {
        case .won:
            if case let .puzzle(stageId) = engine.mode {
                progress.recordStageWin(stageId: stageId, score: engine.score, stars: engine.starsForCurrentPuzzle())
                saveProgress()
            }
            emitSound(.stageWin)
            emitHaptic(.win)
        case .lost:
            if case let .endless(seed) = engine.mode {
                progress.recordEndlessScore(engine.score, seed: seed)
                saveProgress()
            }
            emitSound(.gameOver)
            emitHaptic(.lose)
        case .ready, .firing:
            if case let .endless(seed) = engine.mode, engine.score > progress.endlessHighScore {
                progress.recordEndlessScore(engine.score, seed: seed)
                saveProgress()
            }
        }
    }

    private func resetTransientEffects() {
        popBursts.removeAll()
        fallingBubbles.removeAll()
        scoreCallouts.removeAll()
        shakeTimeRemaining = 0
        isAimingDrag = false
        isDragCancelled = false
        lastFrameDate = nil
    }

    private func emitSound(_ event: SoundEffectEvent) {
        guard preferences.soundEnabled else { return }
        onSoundEvent?(event)
    }

    private func emitHaptic(_ event: HapticEvent) {
        guard preferences.hapticsEnabled else { return }
        onHapticEvent?(event)
    }
}
