import Foundation
import SwiftUI
#if canImport(WhiskersCore)
import WhiskersCore
#endif

public enum AppScreen: Equatable {
    case home
    case sanctuary
    case worldSelect
    case fieldGuide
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
    case bucket(index: Int)
    case fireball
    case iceCrack
    case lightning
    case animalCall(world: WorldTheme, voiceIndex: Int)
}

public enum HapticEvent: Equatable, Sendable {
    case launch
    case bounce
    case pop(combo: Int)
    case bomb
    case fireball
    case lightning
    case bucket
    case ceilingDrop
    case win
    case lose
}

struct PopBurstEffect: Identifiable {
    let id = UUID()
    let position: Point2D
    let color: Color
    var age: Double = 0
    let duration: Double = 0.36
}

struct SnapRippleEffect: Identifiable {
    let id = UUID()
    let coord: HexCoord
    let dx: Double
    let dy: Double
    var age: Double = 0
    let duration: Double = 0.24
}

struct FallingBubbleEffect: Identifiable {
    let id = UUID()
    var position: Point2D
    var vx: Double
    var vy: Double
    let kind: BubbleKind
    let targetBucket: Int
    var releaseDelay: Double = 0
    var landedInBucket: Bool = false
    var age: Double = 0
    let duration: Double = 1.65
}

struct FloatingScoreEffect: Identifiable {
    let id = UUID()
    var position: Point2D
    let text: String
    let accent: Color
    var age: Double = 0
    let duration: Double = 0.90
}

struct LightningBeamEffect: Identifiable {
    let id = UUID()
    let boardY: Double
    var age: Double = 0
    let duration: Double = 0.36
}

struct BucketFlashEffect: Identifiable {
    let id = UUID()
    let bucketIndex: Int
    var age: Double = 0
    let duration: Double = 0.42
}

struct VictoryConfettiEffect: Identifiable {
    let id = UUID()
    var position: Point2D
    var vx: Double
    var vy: Double
    let color: Color
    let radius: Double
    var age: Double = 0
    let duration: Double = 2.6
}

@MainActor
public final class AppState: ObservableObject {
    @Published public var screen: AppScreen = .home {
        didSet {
            if screen != oldValue {
                syncAmbient()
            }
        }
    }
    @Published public var preferences: GamePreferences
    @Published public var progress: PlayerProgress
    @Published public var selectedWorld: WorldTheme = .redPandaGrove {
        didSet {
            if selectedWorld != oldValue {
                syncAmbient()
            }
        }
    }
    @Published public var engine: GameEngine
    @Published public var isPaused: Bool = false {
        didSet {
            if isPaused && !oldValue {
                cancelAimDrag()
            }
        }
    }
    @Published public var isAimingDrag: Bool = false
    @Published public var isDragCancelled: Bool = false
    @Published public var companionMood: CompanionMood = .idle
    @Published public var lastUnlockedFact: AnimalFact?
    @Published public var unlockToastAnimal: SanctuaryAnimal?
    @Published public var lastUnlockedAnimals: [SanctuaryAnimal] = []
    @Published public var activeMechanicTip: MechanicTip?
    @Published public var lastAccessibilityAnnouncement: String = ""

    @Published var popBursts: [PopBurstEffect] = []
    @Published var snapRipples: [SnapRippleEffect] = []
    @Published var fallingBubbles: [FallingBubbleEffect] = []
    @Published var scoreCallouts: [FloatingScoreEffect] = []
    @Published var lightningBeams: [LightningBeamEffect] = []
    @Published var bucketFlashes: [BucketFlashEffect] = []
    @Published var victoryConfetti: [VictoryConfettiEffect] = []
    @Published var shakeTimeRemaining: Double = 0

    public var onSoundEvent: ((SoundEffectEvent) -> Void)?
    public var onAmbientChanged: ((Bool, WorldTheme, Bool) -> Void)?
    public var onHapticEvent: ((HapticEvent) -> Void)?
    public var enableVoiceOverAnnouncements: Bool = true

    private struct AimGuideCache {
        let angleRadians: Double
        let currentBubble: BubbleKind
        let grid: HexGrid
        let guide: AimGuide
    }

    private let userDefaults: UserDefaults
    private var lastFrameDate: Date?
    private var effectRng = DeterministicRNG(seed: 0xEFEC_7001)
    private var companionMoodTimer: Double = 0
    private var unlockToastTimer: Double = 0
    private var burstCoordsDuringFlight: Set<HexCoord> = []
    private var activeShotWasFireball: Bool = false
    private var aimGuideCache: AimGuideCache?

    var hasActiveVisualEffects: Bool {
        engine.status == .firing
            || shakeTimeRemaining > 0
            || companionMoodTimer > 0
            || unlockToastTimer > 0
            || !popBursts.isEmpty
            || !snapRipples.isEmpty
            || !fallingBubbles.isEmpty
            || !scoreCallouts.isEmpty
            || !lightningBeams.isEmpty
            || !bucketFlashes.isEmpty
            || !victoryConfetti.isEmpty
    }

    func cachedAimGuide() -> AimGuide? {
        guard engine.status == .ready, !isDragCancelled else { return nil }
        if let cache = aimGuideCache,
           cache.angleRadians == engine.aimAngleRadians,
           cache.currentBubble == engine.currentBubble,
           cache.grid == engine.grid {
            return cache.guide
        }
        let guide = engine.aimGuide()
        aimGuideCache = AimGuideCache(
            angleRadians: engine.aimAngleRadians,
            currentBubble: engine.currentBubble,
            grid: engine.grid,
            guide: guide
        )
        return guide
    }

    public init(userDefaults: UserDefaults = .standard, initialScreen: AppScreen = .home) {
        self.userDefaults = userDefaults
        let loadedPrefs = GamePreferences.decode(from: userDefaults.data(forKey: GamePreferences.storageKey))
        var loadedProgress = PlayerProgress.decode(from: userDefaults.data(forKey: PlayerProgress.storageKey))
        _ = loadedProgress.evaluateSanctuaryUnlocks()
        self.preferences = loadedPrefs
        self.progress = loadedProgress
        let stage = StageCatalog.stage(id: loadedProgress.highestUnlockedStage) ?? StageCatalog.stages[0]
        let comp = loadedProgress.activeCompanion(for: stage.world, unlockAll: loadedPrefs.unlockAllStages)
        let trait = loadedPrefs.companionPerksEnabled ? comp.trait : nil
        self.engine = GameEngine(stageId: stage.id, companionTrait: trait)
        self.selectedWorld = stage.world
        self.screen = initialScreen
    }

    public var activeCompanion: SanctuaryAnimal {
        let contextWorld = (screen == .playing) ? engine.worldTheme : activeWorldTheme
        return progress.activeCompanion(for: contextWorld, unlockAll: preferences.unlockAllStages)
    }

    public func activeTrait(for world: WorldTheme) -> CompanionTrait? {
        guard preferences.companionPerksEnabled else { return nil }
        return progress.activeCompanion(for: world, unlockAll: preferences.unlockAllStages).trait
    }

    public var activeWorldTheme: WorldTheme {
        switch screen {
        case .playing:
            return engine.worldTheme
        case .worldSelect, .fieldGuide, .sanctuary:
            return selectedWorld
        case .home, .settings:
            return StageCatalog.stage(id: progress.highestUnlockedStage)?.world ?? .redPandaGrove
        }
    }

    public func selectCompanion(_ animal: SanctuaryAnimal) {
        guard progress.isAnimalUnlocked(animal.id, unlockAll: preferences.unlockAllStages) else { return }
        progress.selectedCompanionId = animal.id
        saveProgress()
        hearAnimalCall(animal)
        announce("\(animal.name) the \(animal.species) is now your active companion.")
    }

    public func hearAnimalCall(_ animal: SanctuaryAnimal) {
        emitSound(.animalCall(world: animal.world, voiceIndex: animal.voiceIndex))
    }

    public func savePreferences() {
        userDefaults.set(preferences.encode(), forKey: GamePreferences.storageKey)
        syncAmbient()
    }

    public func saveProgress() {
        userDefaults.set(progress.encode(), forKey: PlayerProgress.storageKey)
    }

    public func dismissMechanicTip() {
        guard let tip = activeMechanicTip else { return }
        progress.markTipSeen(tip)
        saveProgress()
        activeMechanicTip = nil
    }

    private func triggerFirstEncounterTipIfNeeded() {
        var candidate: MechanicTip?
        switch engine.stageObjective {
        case .rescueLanterns where !progress.seenMechanicTips.contains(.rescueLanterns):
            candidate = .rescueLanterns
        case .shotLimit where !progress.seenMechanicTips.contains(.shotLimit):
            candidate = .shotLimit
        default:
            break
        }
        if candidate == nil {
            let values = engine.grid.cells.values
            if !progress.seenMechanicTips.contains(.ice),
               values.contains(where: { if case .ice = $0 { return true }; return false }) {
                candidate = .ice
            } else if !progress.seenMechanicTips.contains(.lightning),
                      values.contains(.lightning) {
                candidate = .lightning
            } else if !progress.seenMechanicTips.contains(.chameleon),
                      values.contains(where: { if case .chameleon = $0 { return true }; return false }) {
                candidate = .chameleon
            }
        }
        activeMechanicTip = candidate
    }

    public func startPuzzle(stageId: Int) {
        let stageWorld = StageCatalog.stage(id: stageId)?.world ?? .redPandaGrove
        engine = GameEngine(stageId: stageId, companionTrait: activeTrait(for: stageWorld))
        selectedWorld = engine.worldTheme
        lastUnlockedFact = nil
        lastUnlockedAnimals = []
        resetTransientEffects()
        triggerFirstEncounterTipIfNeeded()
        isPaused = false
        screen = .playing
        syncAmbient()
    }

    public func startNextAvailablePuzzle() {
        startPuzzle(stageId: progress.highestUnlockedStage)
    }

    public func startDailyChallenge(dateKey: String = DailyChallenge.todayDateKey()) {
        let stageWorld = DailyChallenge.stage(forDateKey: dateKey).world
        engine = GameEngine(dailyDateKey: dateKey, companionTrait: activeTrait(for: stageWorld))
        selectedWorld = engine.worldTheme
        lastUnlockedFact = nil
        lastUnlockedAnimals = []
        resetTransientEffects()
        triggerFirstEncounterTipIfNeeded()
        isPaused = false
        screen = .playing
        syncAmbient()
    }

    public func startEndless(seed: UInt64? = nil) {
        let chosenSeed = seed ?? progress.lastEndlessSeed
        progress.lastEndlessSeed = chosenSeed
        saveProgress()
        engine = GameEngine(endlessSeed: chosenSeed, companionTrait: activeTrait(for: .redPandaGrove))
        lastUnlockedFact = nil
        lastUnlockedAnimals = []
        resetTransientEffects()
        isPaused = false
        screen = .playing
        syncAmbient()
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
        case let .daily(dateKey, _):
            startDailyChallenge(dateKey: dateKey)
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
            setTransientCompanionMood(.swap, duration: 0.75)
            announce("Swapped to \(engine.currentBubble.accessibilityName)")
        }
    }

    public func activateFireball() {
        guard !isPaused else { return }
        if engine.activateFireball() {
            emitSound(.fireball)
            emitHaptic(.fireball)
            setTransientCompanionMood(.celebrate, duration: 1.1)
            announce("Fireball loaded! Aim and fire to pierce straight to the ceiling.")
        }
    }

    public func pokeCompanion() {
        guard !isPaused else { return }
        let comp = activeCompanion
        setTransientCompanionMood(.celebrate, duration: 1.2)
        hearAnimalCall(comp)
        announce("\(comp.name) the \(comp.species): \(comp.quip)")
    }

    public func togglePause() {
        guard engine.status == .ready || engine.status == .firing else { return }
        isPaused.toggle()
        if isPaused {
            cancelAimDrag()
        }
    }

    public func cancelAimDrag() {
        if isAimingDrag { isAimingDrag = false }
        if isDragCancelled { isDragCancelled = false }
        if companionMoodTimer <= 0 {
            refreshBaselineCompanionMood()
        }
    }

    public func nudgeAim(degrees deltaDegrees: Double) {
        guard !isPaused, engine.status == .ready else { return }
        let deltaRad = deltaDegrees * .pi / 180.0
        engine.setAimAngle(engine.aimAngleRadians + deltaRad)
        if companionMoodTimer <= 0 && companionMood != .aiming {
            companionMood = .aiming
        }
    }

    public func updateAim(boardPoint: Point2D, isDragging: Bool) {
        guard !isPaused, engine.status == .ready else { return }
        if isAimingDrag != isDragging {
            isAimingDrag = isDragging
        }
        if let angle = Ballistics.aimAngle(from: HexGrid.launcherOrigin, toward: boardPoint) {
            if isDragCancelled {
                isDragCancelled = false
            }
            if engine.aimAngleRadians != angle {
                engine.setAimAngle(angle)
            }
            if isDragging && companionMoodTimer <= 0 && companionMood != .aiming {
                companionMood = .aiming
            }
        } else {
            if isDragCancelled != isDragging {
                isDragCancelled = isDragging
            }
        }
    }

    public func endAimDrag(boardPoint: Point2D) {
        let wasDragging = isAimingDrag
        defer {
            if isAimingDrag { isAimingDrag = false }
            if isDragCancelled { isDragCancelled = false }
        }
        guard wasDragging, !isPaused, engine.status == .ready else { return }
        if let angle = Ballistics.aimAngle(from: HexGrid.launcherOrigin, toward: boardPoint) {
            engine.setAimAngle(angle)
            fireCurrentBubble()
        }
    }

    public func fireCurrentBubble() {
        guard !isPaused else { return }
        let isFireball = engine.currentBubble == .fireball
        if engine.fire() {
            activeShotWasFireball = isFireball
            burstCoordsDuringFlight.removeAll()
            emitSound(isFireball ? .fireball : .launch)
            emitHaptic(isFireball ? .fireball : .launch)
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
            let wasFireballReady = engine.fireballReady
            let resolution = engine.step(dt: dt)
            if engine.activeProjectile?.bouncedOnLastStep == true {
                emitSound(.bounce)
                emitHaptic(.bounce)
            }
            if let pierced = engine.activeProjectile?.newlyPiercedThisStep, !pierced.isEmpty {
                for item in pierced {
                    burstCoordsDuringFlight.insert(item.coord)
                    popBursts.append(PopBurstEffect(position: item.position, color: Color.orange))
                }
            }
            if let resolution {
                let wasFireball = activeShotWasFireball || resolution.fireballPierced
                activeShotWasFireball = false
                handleShotResolution(resolution, wasFireballReady: wasFireballReady, wasFireball: wasFireball)
            }
        }

        if companionMoodTimer > 0 {
            companionMoodTimer = max(0, companionMoodTimer - dt)
            if companionMoodTimer == 0 {
                refreshBaselineCompanionMood()
            }
        } else if engine.status == .ready && !isAimingDrag {
            refreshBaselineCompanionMood()
        }

        if shakeTimeRemaining > 0 {
            shakeTimeRemaining = max(0, shakeTimeRemaining - dt)
        }

        if unlockToastTimer > 0 {
            unlockToastTimer = max(0, unlockToastTimer - dt)
            if unlockToastTimer == 0 {
                withAnimation(.easeIn(duration: 0.25)) {
                    unlockToastAnimal = nil
                }
            }
        }

        if !popBursts.isEmpty {
            for index in popBursts.indices {
                popBursts[index].age += dt
            }
            popBursts.removeAll { $0.age >= $0.duration }
        }

        if !snapRipples.isEmpty {
            for index in snapRipples.indices {
                snapRipples[index].age += dt
            }
            snapRipples.removeAll { $0.age >= $0.duration }
        }

        if !lightningBeams.isEmpty {
            for index in lightningBeams.indices {
                lightningBeams[index].age += dt
            }
            lightningBeams.removeAll { $0.age >= $0.duration }
        }

        if !bucketFlashes.isEmpty {
            for index in bucketFlashes.indices {
                bucketFlashes[index].age += dt
            }
            bucketFlashes.removeAll { $0.age >= $0.duration }
        }

        if !fallingBubbles.isEmpty {
            let gravity = 58.0
            let minX = HexGrid.bubbleRadius
            let maxX = HexGrid.boardWidth - HexGrid.bubbleRadius
            var bucketAudioThisFrame = 0
            for index in fallingBubbles.indices {
                if fallingBubbles[index].releaseDelay > 0 {
                    fallingBubbles[index].releaseDelay = max(0, fallingBubbles[index].releaseDelay - dt)
                    continue
                }
                fallingBubbles[index].age += dt
                fallingBubbles[index].vy += gravity * dt
                let targetX = HexGrid.bucketCenterX(forIndex: fallingBubbles[index].targetBucket)
                let dx = targetX - fallingBubbles[index].position.x
                fallingBubbles[index].vx += dx * 2.2 * dt
                fallingBubbles[index].vx *= max(0.85, 1.0 - 1.2 * dt)
                fallingBubbles[index].position.x += fallingBubbles[index].vx * dt
                fallingBubbles[index].position.y += fallingBubbles[index].vy * dt

                if fallingBubbles[index].position.x < minX {
                    fallingBubbles[index].position.x = minX
                    fallingBubbles[index].vx = abs(fallingBubbles[index].vx) * 0.6
                } else if fallingBubbles[index].position.x > maxX {
                    fallingBubbles[index].position.x = maxX
                    fallingBubbles[index].vx = -abs(fallingBubbles[index].vx) * 0.6
                }

                if !fallingBubbles[index].landedInBucket && fallingBubbles[index].position.y >= HexGrid.bucketTopY + 0.4 {
                    fallingBubbles[index].landedInBucket = true
                    let bIdx = fallingBubbles[index].targetBucket
                    bucketFlashes.append(BucketFlashEffect(bucketIndex: bIdx))
                    let basePts = HexGrid.bucketValues[bIdx]
                    let pts = (bIdx == 2 && engine.companionTrait == .wideCenterBucket)
                        ? Int((Double(basePts) * 1.25).rounded())
                        : basePts
                    scoreCallouts.append(
                        FloatingScoreEffect(
                            position: Point2D(x: HexGrid.bucketCenterX(forIndex: bIdx), y: HexGrid.bucketTopY - 0.6),
                            text: "+\(pts)",
                            accent: bIdx == 2 ? Color.yellow : Color.cyan
                        )
                    )
                    if bucketAudioThisFrame < 2 {
                        bucketAudioThisFrame += 1
                        emitSound(.bucket(index: bIdx))
                        emitHaptic(.bucket)
                    }
                }
            }
            fallingBubbles.removeAll { $0.age >= $0.duration || $0.position.y > HexGrid.boardHeight + 2.0 }
        }

        if !scoreCallouts.isEmpty {
            for index in scoreCallouts.indices {
                scoreCallouts[index].age += dt
                scoreCallouts[index].position.y -= 2.6 * dt
            }
            scoreCallouts.removeAll { $0.age >= $0.duration }
        }

        if !victoryConfetti.isEmpty {
            let gravity = 18.0
            for index in victoryConfetti.indices {
                victoryConfetti[index].age += dt
                victoryConfetti[index].vy += gravity * dt
                victoryConfetti[index].position.x += victoryConfetti[index].vx * dt
                victoryConfetti[index].position.y += victoryConfetti[index].vy * dt
            }
            victoryConfetti.removeAll { $0.age >= $0.duration }
        }
    }

    public func syncAmbient() {
        onAmbientChanged?(preferences.ambientEnabled, activeWorldTheme, preferences.soundEnabled)
    }

    private func handleShotResolution(_ resolution: ShotResolution, wasFireballReady: Bool, wasFireball: Bool) {
        progress.recordShotResolution(resolution, runBankShots: engine.bankShotCount)
        saveProgress()

        // Tactile 1-ring hex neighbor impact ripple on snap (never for piercing Fireball shots)
        if !wasFireball {
            let originPos = resolution.snappedPosition
            for neighbor in engine.grid.neighbors(of: resolution.snappedCoord) where engine.grid.bubble(at: neighbor) != nil {
                let nPos = engine.grid.center(for: neighbor)
                let vx = nPos.x - originPos.x
                let vy = nPos.y - originPos.y
                let len = max(0.001, hypot(vx, vy))
                snapRipples.append(SnapRippleEffect(coord: neighbor, dx: vx / len, dy: vy / len))
            }
        }

        if resolution.bombDetonated {
            shakeTimeRemaining = 0.24
            emitSound(.bomb)
            emitHaptic(.bomb)
            setTransientCompanionMood(.celebrate, duration: 1.2)
        } else if wasFireball {
            if !resolution.popped.isEmpty {
                shakeTimeRemaining = 0.20
                emitSound(.pop(count: max(3, resolution.popped.count), combo: max(3, resolution.comboCount)))
                setTransientCompanionMood(.celebrate, duration: 1.2)
            }
        } else if !resolution.popped.isEmpty {
            emitSound(.pop(count: resolution.popped.count, combo: resolution.comboCount))
            emitHaptic(.pop(combo: resolution.comboCount))
            if resolution.comboCount >= 2 || !resolution.dropped.isEmpty {
                setTransientCompanionMood(.celebrate, duration: 1.1)
            }
        } else {
            emitSound(.snap)
        }

        if !resolution.lightningVisualYs.isEmpty {
            shakeTimeRemaining = max(shakeTimeRemaining, 0.22)
            emitSound(.lightning)
            emitHaptic(.lightning)
            for y in resolution.lightningVisualYs {
                lightningBeams.append(LightningBeamEffect(boardY: y))
            }
        }

        if !resolution.crackedIce.isEmpty {
            emitSound(.iceCrack)
            for cracked in resolution.crackedIce {
                popBursts.append(PopBurstEffect(position: cracked.position, color: Color.cyan))
            }
        }

        for popped in resolution.popped {
            if wasFireball && burstCoordsDuringFlight.contains(popped.coord) {
                continue
            }
            popBursts.append(
                PopBurstEffect(
                    position: popped.position,
                    color: wasFireball ? Color.orange : BubblePalette.accentColor(for: popped.kind)
                )
            )
        }
        burstCoordsDuringFlight.removeAll()

        if !resolution.dropped.isEmpty {
            emitSound(.drop(count: resolution.dropped.count))
            for (idx, dropped) in resolution.dropped.enumerated() {
                let jitter = Double(effectRng.nextInt(upperBound: 100)) / 100.0 - 0.5
                let bucketIdx = idx < resolution.bucketHits.count
                    ? resolution.bucketHits[idx]
                    : HexGrid.bucketIndex(forX: dropped.position.x)
                let stagger = min(0.30, Double(idx) * 0.025)
                fallingBubbles.append(
                    FallingBubbleEffect(
                        position: dropped.position,
                        vx: jitter * 4.6,
                        vy: -4.2 - abs(jitter) * 3.0,
                        kind: dropped.kind,
                        targetBucket: bucketIdx,
                        releaseDelay: stagger
                    )
                )
            }
        }

        let popOnlyScore = resolution.scoreAwarded - resolution.bucketBonus
        if popOnlyScore > 0 {
            var label = "+\(popOnlyScore)"
            if resolution.bankShotMatch {
                label = "BANK SHOT! " + label
            }
            if resolution.comboCount >= 2 {
                label += "  x\(String(format: "%.1f", GameEngine.comboMultiplier(forCombo: resolution.comboCount)))"
            }
            if resolution.dropBonus > 0 {
                label += "  DROP!"
            }
            scoreCallouts.append(
                FloatingScoreEffect(
                    position: Point2D(
                        x: min(HexGrid.boardWidth - 4.2, max(4.2, resolution.snappedPosition.x)),
                        y: max(2.0, resolution.snappedPosition.y - 0.9)
                    ),
                    text: label,
                    accent: resolution.bankShotMatch
                        ? Color(red: 0.96, green: 0.64, blue: 0.14)
                        : (resolution.dropBonus > 0 ? Color.orange : BubblePalette.accentColor(for: resolution.snappedKind))
                )
            )
        }

        if resolution.ceilingDropped || resolution.endlessRowPushed {
            shakeTimeRemaining = max(shakeTimeRemaining, 0.22)
            emitSound(.ceilingDrop)
            emitHaptic(.ceilingDrop)
        }

        // Concise VoiceOver summary of meaningful outcomes (combined with any sanctuary unlock into a single announcement)
        var announcementParts: [String] = []
        if resolution.bankShotMatch {
            setTransientCompanionMood(.celebrate, duration: 1.25)
            announcementParts.insert("Bank shot!", at: 0)
        }
        if wasFireball {
            if !resolution.popped.isEmpty {
                announcementParts.append("Fireball pierced \(resolution.popped.count)")
            } else {
                announcementParts.append("Fireball pierced through")
            }
        } else if !resolution.popped.isEmpty {
            announcementParts.append("Popped \(resolution.popped.count)")
        }
        if !resolution.dropped.isEmpty {
            announcementParts.append("dropped \(resolution.dropped.count)")
        }
        if resolution.bucketBonus > 0 {
            announcementParts.append("bucket bonus \(resolution.bucketBonus)")
        }
        if !resolution.lightningRows.isEmpty {
            let n = resolution.lightningRows.count
            announcementParts.append("lightning cleared \(n) row\(n == 1 ? "" : "s")")
        }
        if !resolution.crackedIce.isEmpty {
            announcementParts.append("thawed \(resolution.crackedIce.count) ice")
        }
        if resolution.ceilingDropped {
            announcementParts.append("ceiling lowered")
        } else if resolution.endlessRowPushed {
            announcementParts.append("new row added")
        }

        switch resolution.statusAfterShot {
        case .won:
            switch engine.mode {
            case let .puzzle(stageId):
                progress.recordStageWin(stageId: stageId, score: engine.score, stars: engine.starsForCurrentPuzzle())
                saveProgress()
                lastUnlockedFact = AnimalFactCatalog.fact(forStageId: stageId)
            case let .daily(dateKey, _):
                progress.recordDailyWin(dateKey: dateKey, score: engine.score)
                saveProgress()
                lastUnlockedFact = AnimalFactCatalog.dailyFact(forDateKey: dateKey)
            case .endless:
                break
            }
            companionMoodTimer = 0
            if companionMood != .victory {
                companionMood = .victory
            }
            spawnVictoryRain()
            emitSound(.stageWin)
            emitHaptic(.win)
            let unlockAnnouncement = checkAndNotifySanctuaryUnlocks(showToast: false)
            var message = "Stage cleared! Score \(engine.score)."
            if let fact = lastUnlockedFact {
                message += " New field note discovered: \(fact.title)."
            }
            if let unlockAnnouncement {
                message += " \(unlockAnnouncement)"
            }
            announce(message)
        case .lost:
            if case let .endless(seed) = engine.mode {
                progress.recordEndlessScore(engine.score, seed: seed)
                saveProgress()
            }
            companionMoodTimer = 0
            if companionMood != .danger {
                companionMood = .danger
            }
            emitSound(.gameOver)
            emitHaptic(.lose)
            let unlockAnnouncement = checkAndNotifySanctuaryUnlocks(showToast: false)
            let outOfShots = engine.remainingShotBudget == 0 && !engine.grid.hasReachedDangerLine()
            var message = outOfShots
                ? "Out of shots. Final score \(engine.score)."
                : "Board full. Final score \(engine.score)."
            if let unlockAnnouncement {
                message += " \(unlockAnnouncement)"
            }
            announce(message)
        case .ready, .firing:
            if case let .endless(seed) = engine.mode, engine.score > progress.endlessHighScore {
                progress.recordEndlessScore(engine.score, seed: seed)
                saveProgress()
            }
            if !wasFireballReady && engine.fireballReady {
                announcementParts.append("Fireball ready")
                if !progress.seenMechanicTips.contains(.fireball) {
                    activeMechanicTip = .fireball
                }
            }
            let unlockAnnouncement = checkAndNotifySanctuaryUnlocks(showToast: true)
            var segments: [String] = []
            if !announcementParts.isEmpty {
                segments.append(announcementParts.joined(separator: ", "))
            }
            if let unlockAnnouncement {
                segments.append(unlockAnnouncement)
            }
            if !segments.isEmpty {
                announce(segments.joined(separator: ". "))
            }
        }
    }

    private func checkAndNotifySanctuaryUnlocks(showToast: Bool) -> String? {
        let newlyIds = progress.evaluateSanctuaryUnlocks()
        guard !newlyIds.isEmpty else { return nil }
        saveProgress()
        let unlocked = newlyIds.compactMap { SanctuaryCatalog.animal(id: $0) }
        guard let first = unlocked.first else { return nil }
        lastUnlockedAnimals.append(contentsOf: unlocked)
        hearAnimalCall(first)
        if showToast {
            withAnimation(.easeOut(duration: 0.28)) {
                unlockToastAnimal = first
            }
            unlockToastTimer = 4.5
            setTransientCompanionMood(.celebrate, duration: 1.8)
        }
        return "New sanctuary visitor unlocked: \(first.name) the \(first.species)!"
    }

    private func setTransientCompanionMood(_ mood: CompanionMood, duration: Double) {
        if companionMood != mood {
            companionMood = mood
        }
        companionMoodTimer = duration
    }

    private func refreshBaselineCompanionMood() {
        let target: CompanionMood
        switch engine.status {
        case .won:
            target = .victory
        case .lost:
            target = .danger
        case .ready, .firing:
            target = engine.grid.isInDangerZone() ? .danger : .idle
        }
        if companionMood != target {
            companionMood = target
        }
    }

    private func announce(_ message: String) {
        lastAccessibilityAnnouncement = message
        guard enableVoiceOverAnnouncements else { return }
        AccessibilityNotification.Announcement(message).post()
    }

    private func spawnVictoryRain() {
        let colors = BubbleColor.allCases.map { BubblePalette.sphereColors(for: $0).light }
        for i in 0..<28 {
            let x = Double(effectRng.nextInt(upperBound: 1000)) / 1000.0 * (HexGrid.boardWidth - 2.0) + 1.0
            let y = Double(effectRng.nextInt(upperBound: 1000)) / 1000.0 * 14.0 + 4.0
            let vx = (Double(effectRng.nextInt(upperBound: 100)) / 100.0 - 0.5) * 10.0
            let vy = -8.0 - Double(effectRng.nextInt(upperBound: 100)) / 100.0 * 10.0
            victoryConfetti.append(
                VictoryConfettiEffect(
                    position: Point2D(x: x, y: y),
                    vx: vx,
                    vy: vy,
                    color: colors[i % colors.count],
                    radius: 0.35 + Double(i % 4) * 0.14
                )
            )
        }
    }

    private func resetTransientEffects() {
        popBursts.removeAll()
        snapRipples.removeAll()
        fallingBubbles.removeAll()
        scoreCallouts.removeAll()
        lightningBeams.removeAll()
        bucketFlashes.removeAll()
        victoryConfetti.removeAll()
        burstCoordsDuringFlight.removeAll()
        activeShotWasFireball = false
        aimGuideCache = nil
        shakeTimeRemaining = 0
        companionMood = .idle
        companionMoodTimer = 0
        unlockToastAnimal = nil
        unlockToastTimer = 0
        activeMechanicTip = nil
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
