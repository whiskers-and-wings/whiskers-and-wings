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
    case beam
    case superBeam
    case beamReady
    case iceCrack
    case lightning
    case animalCall(world: WorldTheme, voiceIndex: Int)
    case woodCrack
    case woodBreak
    case cloudPoof
    case blackHole
    case paintSplash
    case plusMoves
    case minusMoves
    case boosterEquip
    case fireballReady
    case finaleLaunch(index: Int)
}

public enum HapticEvent: Equatable, Sendable {
    case launch
    case bounce
    case pop(combo: Int)
    case bomb
    case fireball
    case beam
    case superBeam
    case beamReady
    case lightning
    case bucket
    case ceilingDrop
    case win
    case lose
    case swap
    case woodCrack
    case blackHole
    case paintSplash
    case plusMoves
    case minusMoves
    case boosterEquip
    case finaleLaunch
}

struct PopBurstEffect: Identifiable {
    let id = UUID()
    let position: Point2D
    let color: Color
    let isViewportSpace: Bool
    var age: Double = 0
    let duration: Double = 0.36
}

struct PoppingBubbleEffect: Identifiable {
    let id = UUID()
    let position: Point2D
    let kind: BubbleKind
    let burstColor: Color
    let scoreText: String
    var delay: Double
    var age: Double = 0
    let swellDuration: Double = 0.085
    var didBurst: Bool = false
}

struct BlackHoleSwallowEffect: Identifiable {
    let id = UUID()
    let start: Point2D
    let target: Point2D
    let kind: BubbleKind
    var age: Double = 0
    let duration: Double = 0.18
}

struct BombBlastEffect: Identifiable {
    let id = UUID()
    let position: Point2D
    var age: Double = 0
    let duration: Double = 0.45
}

struct SnapRippleEffect: Identifiable {
    let id = UUID()
    let coord: HexCoord
    let dx: Double
    let dy: Double
    var delay: Double = 0
    var amplitudeScale: Double = 1.0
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
    var bounceCount: Int = 0
    var spin: Double = 0
    var spinSpeed: Double = 0
    var hasLanded: Bool = false
    let fromBoosterShot: Bool
    var age: Double = 0
    let duration: Double = 3.6
}

struct FloatingScoreEffect: Identifiable {
    let id = UUID()
    var position: Point2D
    let text: String
    let accent: Color
    let isViewportSpace: Bool
    let isBanner: Bool
    var age: Double = 0
    let duration: Double
}

struct ComboBannerEffect: Identifiable {
    let id = UUID()
    var position: Point2D
    let comboCount: Int
    let multiplierText: String
    var age: Double = 0
    let duration: Double = 0.95
}

struct ColumnBeamEffect: Identifiable {
    let id = UUID()
    let kind: BoosterKind
    let origin: Point2D
    let endpoint: Point2D
    var age: Double = 0
    let duration: Double
}

struct EnergyOrbEffect: Identifiable {
    let id = UUID()
    let startPoint: Point2D
    let isStartViewportSpace: Bool
    let targetPoint: Point2D
    let color: Color
    let arcBias: Double
    var age: Double = 0
    let duration: Double = 0.45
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

struct FinaleFireworkBubble: Identifiable {
    let id = UUID()
    var position: Point2D
    var vx: Double
    var vy: Double
    let color: Color
    let bucketIndex: Int
    var releaseDelay: Double
    var burstAtAge: Double
    var hasLaunched: Bool = false
    var hasBurst: Bool = false
    var age: Double = 0
    let duration: Double = 1.15
}

struct StarFlyEffect: Identifiable {
    let id = UUID()
    let startPoint: Point2D
    let targetPoint: Point2D
    let starIndex: Int
    var age: Double = 0
    let duration: Double = 0.65
}

struct TrailSegment: Identifiable {
    let id = UUID()
    let point: Point2D
    var age: Double = 0
    let duration: Double = 0.14
}

public enum PendingRunStart: Equatable {
    case nextPuzzle
    case puzzle(stageId: Int)
    case daily
    case endless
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
    @Published public var isConfirmingAction: Bool = false {
        didSet {
            if isConfirmingAction && !oldValue {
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
    @Published public var savedRunSnapshot: SavedRunSnapshot?
    @Published public var todayKey: String = DailyChallenge.todayDateKey()
    @Published public var pendingRunStart: PendingRunStart?
    @Published public var lastAccessibilityAnnouncement: String = ""
    @Published public var boosterGrantBanner: String? = nil

    var popBursts: [PopBurstEffect] = []
    var poppingBubbles: [PoppingBubbleEffect] = []
    var blackHoleSwallows: [BlackHoleSwallowEffect] = []
    var bombBlasts: [BombBlastEffect] = []
    var snapRipples: [SnapRippleEffect] = []
    var fallingBubbles: [FallingBubbleEffect] = []
    var scoreCallouts: [FloatingScoreEffect] = []
    var comboBanners: [ComboBannerEffect] = []
    var columnBeams: [ColumnBeamEffect] = []
    var energyOrbs: [EnergyOrbEffect] = []
    var lightningBeams: [LightningBeamEffect] = []
    var bucketFlashes: [BucketFlashEffect] = []
    var victoryConfetti: [VictoryConfettiEffect] = []
    var finaleBubbles: [FinaleFireworkBubble] = []
    var starFlyEffects: [StarFlyEffect] = []
    var projectileTrail: [TrailSegment] = []
    var shakeTimeRemaining: Double = 0
    public var displayCameraTopRow: Double = 0.0
    var beamReadyPulseRemaining: Double = 0
    var reduceMotionEnabled: Bool = false {
        didSet {
            if reduceMotionEnabled {
                skipOpeningPan()
            }
        }
    }
    var swapAnimElapsed: Double = -1.0
    var swapAnimDuration: Double = 0.18
    var swapFromCurrent: BubbleKind?
    var swapFromNext: BubbleKind?
    var reloadAnimElapsed: Double = -1.0
    var reloadAnimDuration: Double = 0.15
    var launcherRecoilElapsed: Double = -1.0
    var launcherRecoilDuration: Double = 0.14
    var openingPanElapsed: Double = -1.0
    var openingPanDuration: Double = 1.2
    var openingPanTargetTopRow: Double = 0.0
    var objectivePillRemaining: Double = 0.0
    var stageClearBannerRemaining: Double = 0.0
    private var winFinaleCountdown: Double = 0.0
    private var lastProjectedStars: Int = 0
    private var finaleRemainingToDisplay: Int = 0

    @Published public private(set) var isBeamReadyPulsing: Bool = false
    @Published public private(set) var isSimulatingEffects: Bool = false
    @Published public private(set) var showWinOverlay: Bool = false
    @Published public private(set) var displayedWinFinaleShots: Int? = nil

    private static let maxPopBursts = 28
    private static let maxScoreCallouts = 18
    private static let maxEnergyOrbs = 16
    private static let maxFallingBubbles = 36

    static let beamMeterBoardPoint = Point2D(
        x: HexGrid.launcherOrigin.x - 4.8,
        y: HexGrid.launcherOrigin.y - 0.15
    )

    public var onSoundEvent: ((SoundEffectEvent) -> Void)?
    public var onAmbientChanged: ((Bool, WorldTheme, Bool) -> Void)?
    public var onHapticEvent: ((HapticEvent) -> Void)?
    public var enableVoiceOverAnnouncements: Bool = true

    private struct AimGuideCache {
        let angleRadians: Double
        let currentBubble: BubbleKind
        let equippedBooster: BoosterKind?
        let cameraTopRow: Double
        let grid: HexGrid
        let guide: AimGuide
    }

    private let userDefaults: UserDefaults
    private var lastFrameDate: Date?
    private var effectRng = DeterministicRNG(seed: 0xEFEC_7001)
    private var companionMoodTimer: Double = 0
    private var unlockToastTimer: Double = 0
    private var boosterGrantTimer: Double = 0
    private var burstCoordsDuringFlight: Set<HexCoord> = []
    private var activeShotWasFireball: Bool = false
    private var aimGuideCache: AimGuideCache?
    private var pendingMechanicTips: [MechanicTip] = []

    var hasActiveVisualEffects: Bool {
        engine.status == .firing
            || shakeTimeRemaining > 0
            || beamReadyPulseRemaining > 0
            || companionMoodTimer > 0
            || unlockToastTimer > 0
            || boosterGrantTimer > 0
            || swapAnimElapsed >= 0
            || reloadAnimElapsed >= 0
            || launcherRecoilElapsed >= 0
            || openingPanElapsed >= 0
            || objectivePillRemaining > 0
            || stageClearBannerRemaining > 0
            || winFinaleCountdown > 0
            || abs(displayCameraTopRow - engine.cameraTopRow) > 1e-4
            || !popBursts.isEmpty
            || !poppingBubbles.isEmpty
            || !blackHoleSwallows.isEmpty
            || !bombBlasts.isEmpty
            || !snapRipples.isEmpty
            || !fallingBubbles.isEmpty
            || !scoreCallouts.isEmpty
            || !comboBanners.isEmpty
            || !columnBeams.isEmpty
            || !energyOrbs.isEmpty
            || !lightningBeams.isEmpty
            || !bucketFlashes.isEmpty
            || !victoryConfetti.isEmpty
            || !finaleBubbles.isEmpty
            || !starFlyEffects.isEmpty
            || !projectileTrail.isEmpty
    }

    func cachedAimGuide() -> AimGuide? {
        guard engine.status == .ready, !isDragCancelled else { return nil }
        if let cache = aimGuideCache,
           cache.angleRadians == engine.aimAngleRadians,
           cache.currentBubble == engine.currentBubble,
           cache.equippedBooster == engine.equippedBooster,
           cache.cameraTopRow == engine.cameraTopRow,
           cache.grid == engine.grid {
            return cache.guide
        }
        let guide = engine.aimGuide()
        aimGuideCache = AimGuideCache(
            angleRadians: engine.aimAngleRadians,
            currentBubble: engine.currentBubble,
            equippedBooster: engine.equippedBooster,
            cameraTopRow: engine.cameraTopRow,
            grid: engine.grid,
            guide: guide
        )
        return guide
    }

    public init(userDefaults: UserDefaults = .standard, initialScreen: AppScreen = .home) {
        self.userDefaults = userDefaults
        let today = DailyChallenge.todayDateKey()
        let loadedPrefs = GamePreferences.decode(from: userDefaults.data(forKey: GamePreferences.storageKey))
        var loadedProgress: PlayerProgress
        let loadedRun: SavedRunSnapshot?
        if let checkpoint = PersistedCheckpoint.decode(
            from: userDefaults.data(forKey: PersistedCheckpoint.storageKey),
            todayDateKey: today
        ) {
            loadedProgress = checkpoint.progress
            loadedRun = checkpoint.activeRun
        } else {
            loadedProgress = PlayerProgress.decode(from: userDefaults.data(forKey: PlayerProgress.storageKey))
            loadedRun = SavedRunSnapshot.decode(
                from: userDefaults.data(forKey: SavedRunSnapshot.storageKey),
                todayDateKey: today
            )
        }
        _ = loadedProgress.evaluateSanctuaryUnlocks()
        self.preferences = loadedPrefs
        self.progress = loadedProgress
        let stage = StageCatalog.stage(id: loadedProgress.highestUnlockedStage) ?? StageCatalog.stages[0]
        let comp = loadedProgress.activeCompanion(for: stage.world, unlockAll: loadedPrefs.unlockAllStages)
        let trait = loadedPrefs.companionPerksEnabled ? comp.trait : nil
        let initialEngine = GameEngine(
            stageId: stage.id,
            companionTrait: trait,
            superBeamAvailable: loadedProgress.stageWinStreak >= GameEngine.superBeamStreakThreshold
        )
        self.engine = initialEngine
        self.displayCameraTopRow = initialEngine.cameraTopRow
        self.selectedWorld = stage.world
        self.savedRunSnapshot = loadedRun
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

    public var isCompanionPinned: Bool {
        progress.hasActivePinnedCompanion(unlockAll: preferences.unlockAllStages)
    }

    public func refreshTodayKey() {
        let current = DailyChallenge.todayDateKey()
        if todayKey != current {
            todayKey = current
        }
    }

    public func resumableSavedRun(todayDateKey: String? = nil) -> SavedRunSnapshot? {
        let key = todayDateKey ?? todayKey
        guard let saved = savedRunSnapshot, saved.isResumable(todayDateKey: key) else {
            return nil
        }
        return saved
    }

    public func savedRunAbandonsStreak(todayDateKey: String? = nil) -> Bool {
        let key = todayDateKey ?? todayKey
        guard let saved = savedRunSnapshot else { return false }
        return saved.abandonsWinStreak(todayDateKey: key)
    }

    public var replaceSavedRunMessage: String {
        let streakNote = (savedRunAbandonsStreak(todayDateKey: todayKey) && progress.stageWinStreak > 0)
            ? " This will also reset your \(progress.stageWinStreak)-win streak."
            : ""
        return "Starting a new game will discard your saved in-progress run.\(streakNote)"
    }

    public func requestStart(_ target: PendingRunStart) {
        refreshTodayKey()
        if resumableSavedRun(todayDateKey: todayKey) != nil {
            pendingRunStart = target
        } else {
            executeRunStart(target)
        }
    }

    public func confirmPendingRunStart() {
        guard let target = pendingRunStart else { return }
        pendingRunStart = nil
        refreshTodayKey()
        executeRunStart(target)
    }

    public func cancelPendingRunStart() {
        guard pendingRunStart != nil else { return }
        pendingRunStart = nil
    }

    public func requestUnlockDestination(_ destination: UnlockDestination) {
        switch destination {
        case .world:
            navigateToUnlockDestination(destination)
        case .anyPlay:
            requestStart(.nextPuzzle)
        case .daily:
            requestStart(.daily)
        case .endless:
            requestStart(.endless)
        }
    }

    private func executeRunStart(_ target: PendingRunStart) {
        switch target {
        case .nextPuzzle:
            startNextAvailablePuzzle()
        case let .puzzle(stageId):
            startPuzzle(stageId: stageId)
        case .daily:
            startDailyChallenge(dateKey: DailyChallenge.todayDateKey())
        case .endless:
            startEndless()
        }
    }

    public func selectCompanion(_ animal: SanctuaryAnimal) {
        guard progress.isAnimalUnlocked(animal.id, unlockAll: preferences.unlockAllStages) else { return }
        progress.selectedCompanionId = animal.id
        saveProgress()
        hearAnimalCall(animal)
        announce("\(animal.name) the \(animal.species) is now your active companion.")
    }

    public func clearSelectedCompanion() {
        guard progress.selectedCompanionId != nil else { return }
        progress.selectedCompanionId = nil
        saveProgress()
        let founder = activeCompanion
        hearAnimalCall(founder)
        announce("Following each sanctuary's founding companion. Now with \(founder.name).")
    }

    private func persistCheckpoint() {
        let envelope = PersistedCheckpoint(progress: progress, activeRun: savedRunSnapshot)
        userDefaults.set(envelope.encode(), forKey: PersistedCheckpoint.storageKey)
    }

    public func saveActiveRunSnapshot() {
        guard screen == .playing else { return }
        if let snapshot = engine.makeSnapshot() {
            savedRunSnapshot = snapshot
            persistCheckpoint()
        } else if engine.status == .won || engine.status == .lost {
            clearSavedRunSnapshot()
        }
    }

    public func clearSavedRunSnapshot() {
        savedRunSnapshot = nil
        userDefaults.removeObject(forKey: SavedRunSnapshot.storageKey)
        persistCheckpoint()
    }

    public func resumeSavedRun() {
        let todayKey = DailyChallenge.todayDateKey()
        guard let snapshot = savedRunSnapshot else {
            startNextAvailablePuzzle()
            return
        }
        if case let .daily(dateKey, _) = snapshot.mode, dateKey != todayKey {
            clearSavedRunSnapshot()
            startDailyChallenge(dateKey: todayKey)
            return
        }
        engine = GameEngine(snapshot: snapshot)
        if engine.equippedBoosterFromInventory, let armed = engine.equippedBooster {
            let trayKind: TrayBoosterKind? = {
                switch armed {
                case .bomb: return .bomb
                case .rainbow: return .rainbow
                case .rowLightning: return .rowLightning
                case .beam: return .beam
                case .superBeam: return nil
                }
            }()
            if let trayKind, progress.boosterInventory.count(for: trayKind) <= 0 {
                _ = engine.cancelBooster()
            }
        }
        selectedWorld = engine.worldTheme
        lastUnlockedFact = nil
        lastUnlockedAnimals = []
        resetTransientEffects()
        lastProjectedStars = engine.projectedStarsForPuzzle()
        refreshBaselineCompanionMood()
        isPaused = false
        screen = .playing
        syncAmbient()
    }

    public func navigateToUnlockDestination(_ destination: UnlockDestination) {
        switch destination {
        case .anyPlay:
            startNextAvailablePuzzle()
        case let .world(world):
            selectedWorld = world
            screen = .worldSelect
        case .daily:
            startDailyChallenge()
        case .endless:
            startEndless()
        }
    }

    public func resetAllProgress() {
        progress = PlayerProgress()
        savedRunSnapshot = nil
        userDefaults.removeObject(forKey: PlayerProgress.storageKey)
        userDefaults.removeObject(forKey: SavedRunSnapshot.storageKey)
        persistCheckpoint()
        lastUnlockedFact = nil
        lastUnlockedAnimals = []
        selectedWorld = .redPandaGrove
        let trait = activeTrait(for: .redPandaGrove)
        engine = GameEngine(stageId: 1, companionTrait: trait)
        resetTransientEffects()
        announce("All sanctuary progress has been reset.")
    }

    public func hearAnimalCall(_ animal: SanctuaryAnimal) {
        emitSound(.animalCall(world: animal.world, voiceIndex: animal.voiceIndex))
    }

    public static let packMilestoneMailtoURL = URL(
        string: "mailto:?subject=Whiskers%20%26%20Wings%20Pack%20Complete&body=pack%3Dcurated-v1"
    )!

    public func setPackMilestoneChoice(_ choice: PackMilestoneChoice) {
        preferences.packMilestoneChoice = choice
        savePreferences()
    }

    public func savePreferences() {
        userDefaults.set(preferences.encode(), forKey: GamePreferences.storageKey)
        if let selected = progress.selectedCompanionId,
           !progress.isAnimalUnlocked(selected, unlockAll: preferences.unlockAllStages) {
            progress.selectedCompanionId = nil
            saveProgress()
        }
        syncAmbient()
    }

    public func saveProgress() {
        persistCheckpoint()
    }

    public func dismissMechanicTip() {
        guard let tip = activeMechanicTip else { return }
        progress.markTipSeen(tip)
        saveProgress()
        if !pendingMechanicTips.isEmpty {
            activeMechanicTip = pendingMechanicTips.removeFirst()
        } else {
            activeMechanicTip = nil
        }
    }

    private func triggerFirstEncounterTipIfNeeded() {
        var queue: [MechanicTip] = []
        if case .puzzle(1) = engine.mode, !progress.seenMechanicTips.contains(.basics) {
            queue.append(.basics)
        }
        switch engine.stageObjective {
        case .rescueLanterns where !progress.seenMechanicTips.contains(.rescueLanterns):
            queue.append(.rescueLanterns)
        case .shotLimit where !progress.seenMechanicTips.contains(.shotLimit):
            queue.append(.shotLimit)
        case .clearTopRow:
            break
        default:
            break
        }
        let values = engine.grid.cells.values
        if !progress.seenMechanicTips.contains(.stone), values.contains(.stone) {
            queue.append(.stone)
        }
        if !progress.seenMechanicTips.contains(.ice),
           values.contains(where: { if case .ice = $0 { return true }; return false }) {
            queue.append(.ice)
        }
        if !progress.seenMechanicTips.contains(.lightning), values.contains(.lightning) {
            queue.append(.lightning)
        }
        if !progress.seenMechanicTips.contains(.chameleon),
           values.contains(where: { if case .chameleon = $0 { return true }; return false }) {
            queue.append(.chameleon)
        }
        if !progress.seenMechanicTips.contains(.wood),
           values.contains(where: { if case .wood = $0 { return true }; return false }) {
            queue.append(.wood)
        }
        if !progress.seenMechanicTips.contains(.cloud), values.contains(.cloud) {
            queue.append(.cloud)
        }
        if !progress.seenMechanicTips.contains(.blackHole),
           values.contains(where: { if case .blackHole = $0 { return true }; return false }) {
            queue.append(.blackHole)
        }
        if !progress.seenMechanicTips.contains(.ghost),
           values.contains(where: { if case .ghost = $0 { return true }; return false }) {
            queue.append(.ghost)
        }
        if !progress.seenMechanicTips.contains(.duo),
           values.contains(where: { if case .duo = $0 { return true }; return false }) {
            queue.append(.duo)
        }
        if !progress.seenMechanicTips.contains(.paint),
           values.contains(where: { if case .paint = $0 { return true }; return false }) {
            queue.append(.paint)
        }
        if !progress.seenMechanicTips.contains(.moveModifiers),
           values.contains(where: {
               switch $0 {
               case .plusMoves, .minusMoves: return true
               default: return false
               }
           }) {
            queue.append(.moveModifiers)
        }
        if !progress.seenMechanicTips.contains(.boardBomb), values.contains(.bomb) {
            queue.append(.boardBomb)
        }
        if !queue.isEmpty {
            activeMechanicTip = queue.removeFirst()
            pendingMechanicTips = queue
        } else {
            activeMechanicTip = nil
            pendingMechanicTips = []
        }
    }

    private func isPuzzleOrDailyMode(_ mode: GameMode) -> Bool {
        switch mode {
        case .puzzle, .daily: return true
        case .endless: return false
        }
    }

    private func resetStreakIfAbandoningRun() {
        let activeInProgress = (screen == .playing)
            && (engine.status == .ready || engine.status == .firing)
            && engine.shotsFired >= 1
            && isPuzzleOrDailyMode(engine.mode)
        if activeInProgress || savedRunAbandonsStreak(todayDateKey: DailyChallenge.todayDateKey()) {
            progress.recordLevelLoss()
            saveProgress()
        }
    }

    public func startPuzzle(stageId: Int) {
        resetStreakIfAbandoningRun()
        clearSavedRunSnapshot()
        let stageWorld = StageCatalog.stage(id: stageId)?.world ?? .redPandaGrove
        engine = GameEngine(
            stageId: stageId,
            companionTrait: activeTrait(for: stageWorld),
            superBeamAvailable: progress.stageWinStreak >= GameEngine.superBeamStreakThreshold
        )
        selectedWorld = engine.worldTheme
        lastUnlockedFact = nil
        lastUnlockedAnimals = []
        resetTransientEffects()
        beginOpeningPanIfTall()
        triggerFirstEncounterTipIfNeeded()
        isPaused = false
        screen = .playing
        syncAmbient()
    }

    public func startNextAvailablePuzzle() {
        startPuzzle(stageId: progress.highestUnlockedStage)
    }

    public func startDailyChallenge(dateKey: String = DailyChallenge.todayDateKey()) {
        resetStreakIfAbandoningRun()
        clearSavedRunSnapshot()
        let stageWorld = DailyChallenge.stage(forDateKey: dateKey).world
        engine = GameEngine(
            dailyDateKey: dateKey,
            companionTrait: activeTrait(for: stageWorld),
            superBeamAvailable: progress.stageWinStreak >= GameEngine.superBeamStreakThreshold
        )
        selectedWorld = engine.worldTheme
        lastUnlockedFact = nil
        lastUnlockedAnimals = []
        resetTransientEffects()
        beginOpeningPanIfTall()
        triggerFirstEncounterTipIfNeeded()
        isPaused = false
        screen = .playing
        syncAmbient()
    }

    public func startEndless(seed: UInt64? = nil, world: WorldTheme? = nil) {
        resetStreakIfAbandoningRun()
        clearSavedRunSnapshot()
        let chosenSeed = seed ?? progress.lastEndlessSeed
        let chosenWorld = world ?? (isCompanionPinned ? activeCompanion.world : selectedWorld)
        progress.lastEndlessSeed = chosenSeed
        saveProgress()
        engine = GameEngine(
            endlessSeed: chosenSeed,
            world: chosenWorld,
            companionTrait: activeTrait(for: chosenWorld),
            superBeamAvailable: false
        )
        selectedWorld = engine.worldTheme
        lastUnlockedFact = nil
        lastUnlockedAnimals = []
        resetTransientEffects()
        isPaused = false
        screen = .playing
        syncAmbient()
    }

    public func rollNewEndlessSeed() {
        let nextSeed = effectRng.nextUInt64() ^ UInt64(Date().timeIntervalSince1970 * 1000)
        startEndless(seed: nextSeed == 0 ? 1 : nextSeed, world: engine.worldTheme)
    }

    public func restartCurrentGame() {
        resetStreakIfAbandoningRun()
        switch engine.mode {
        case let .puzzle(stageId):
            startPuzzle(stageId: stageId)
        case let .endless(seed):
            startEndless(seed: seed, world: engine.worldTheme)
        case let .daily(dateKey, _):
            startDailyChallenge(dateKey: dateKey)
        }
    }

    public func abandonRunToHome() {
        resetStreakIfAbandoningRun()
        clearSavedRunSnapshot()
        isPaused = false
        screen = .home
    }

    public func advanceToNextStage() {
        guard case let .puzzle(stageId) = engine.mode, stageId < SaveBounds.maxStageId else {
            screen = .worldSelect
            return
        }
        startPuzzle(stageId: stageId + 1)
    }

    public func swapBubbles() {
        guard !isPaused else { return }
        let prevCurrent = engine.currentBubble
        let prevNext = engine.nextBubble
        if engine.swapBubbles() {
            if !reduceMotionEnabled {
                swapFromCurrent = prevCurrent
                swapFromNext = prevNext
                swapAnimElapsed = 0.0
            }
            emitSound(.swap)
            emitHaptic(.swap)
            setTransientCompanionMood(.swap, duration: 0.75)
            announce("Swapped to \(engine.currentBubble.accessibilityName)")
            syncSimulationEffectFlags()
        }
    }

    public func skipOpeningPan() {
        if openingPanElapsed >= 0 {
            openingPanElapsed = -1.0
            displayCameraTopRow = engine.cameraTopRow
            objectivePillRemaining = 0.0
            syncSimulationEffectFlags()
        }
    }

    public func skipWinFinale() {
        guard engine.status == .won, !showWinOverlay else { return }
        finaleBubbles.removeAll()
        stageClearBannerRemaining = 0.0
        winFinaleCountdown = 0.0
        displayedWinFinaleShots = nil
        showWinOverlay = true
        syncSimulationEffectFlags()
    }

    private func beginOpeningPanIfTall() {
        if !reduceMotionEnabled && engine.cameraTopRow > 0.5 {
            openingPanTargetTopRow = engine.cameraTopRow
            displayCameraTopRow = 0.0
            openingPanElapsed = 0.0
            objectivePillRemaining = 0.75
        } else {
            displayCameraTopRow = engine.cameraTopRow
            openingPanElapsed = -1.0
            objectivePillRemaining = engine.stageDefinition != nil ? 0.75 : 0.0
        }
        syncSimulationEffectFlags()
    }

    public func equipTrayBooster(_ kind: TrayBoosterKind) {
        guard !isPaused, engine.status == .ready else { return }
        if engine.equippedBooster == kind.boosterKind {
            cancelBooster()
            return
        }
        let hasFree: Bool
        switch kind {
        case .bomb: hasFree = engine.freeBombReady
        case .beam: hasFree = engine.beamReady
        case .rainbow, .rowLightning: hasFree = false
        }
        guard hasFree || progress.boosterInventory.count(for: kind) > 0 else {
            announce("No \(kind.displayName) boosters left.")
            return
        }
        if engine.equipTrayBooster(kind) {
            aimGuideCache = nil
            emitSound(.boosterEquip)
            emitHaptic(.boosterEquip)
            setTransientCompanionMood(.celebrate, duration: 0.75)
            announce("\(kind.displayName) equipped. Aim to fire, or cancel.")
        }
    }

    public func applyRetryAssistAndRestart(_ offer: RetryAssistOffer) {
        guard preferences.adaptiveAssistsEnabled else {
            restartCurrentGame()
            return
        }
        startPuzzle(stageId: offer.stageId)
        if offer.bonusShots > 0 {
            engine.grantBonusShots(offer.bonusShots)
        }
        if let free = offer.freeBooster {
            progress.grantBooster(free, count: 1)
            saveProgress()
            _ = engine.equipTrayBooster(free)
        }
        boosterGrantBanner = "Companion Care Package: +\(offer.bonusShots) shots\(offer.freeBooster.map { " & free \($0.displayName)" } ?? "")!"
        boosterGrantTimer = 3.8
        announce(boosterGrantBanner!)
    }

    public func equipBeam() {
        guard !isPaused else { return }
        if engine.beamReady {
            if engine.equipBeam() {
                aimGuideCache = nil
                emitSound(.swap)
                setTransientCompanionMood(.celebrate, duration: 0.9)
                announce("Column Beam equipped! Aim straight through the stack, or tap Cancel.")
            }
        } else {
            equipTrayBooster(.beam)
        }
    }

    public func equipSuperBeam() {
        guard !isPaused else { return }
        if engine.equipSuperBeam() {
            aimGuideCache = nil
            emitSound(.swap)
            setTransientCompanionMood(.celebrate, duration: 1.0)
            announce("Super Beam equipped! Aim a wide piercing column, or tap Cancel.")
        }
    }

    public func cancelBooster() {
        guard !isPaused else { return }
        let previous = engine.equippedBooster
        if engine.cancelBooster() {
            aimGuideCache = nil
            emitSound(.swap)
            refreshBaselineCompanionMood()
            let label = previous?.displayName ?? "Booster"
            announce("\(label) cancelled. Returned to \(engine.currentBubble.accessibilityName).")
        }
    }

    public func activateFireball() {
        equipBeam()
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
        lastFrameDate = nil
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
        skipOpeningPan()
        if displayCameraTopRow != engine.cameraTopRow {
            displayCameraTopRow = engine.cameraTopRow
        }
        let deltaRad = deltaDegrees * .pi / 180.0
        engine.setAimAngle(engine.aimAngleRadians + deltaRad)
        if companionMoodTimer <= 0 && companionMood != .aiming {
            companionMood = .aiming
        }
    }

    public func updateAim(boardPoint: Point2D, isDragging: Bool) {
        guard !isPaused, (engine.status == .ready || engine.status == .firing) else { return }
        if isDragging {
            skipOpeningPan()
        }
        if isDragging && displayCameraTopRow != engine.cameraTopRow {
            displayCameraTopRow = engine.cameraTopRow
        }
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
        skipOpeningPan()
        if activeMechanicTip != nil {
            dismissMechanicTip()
        }
        if displayCameraTopRow != engine.cameraTopRow {
            displayCameraTopRow = engine.cameraTopRow
        }
        let equippedBooster = engine.equippedBooster
        // Pre-flight funding guard: never launch an inventory-funded booster with zero stock.
        if let armed = equippedBooster {
            let funded: Bool
            switch armed {
            case .superBeam:
                funded = engine.superBeamAvailable
            case .bomb:
                funded = engine.freeBombReady || progress.boosterInventory.bomb > 0
            case .beam:
                funded = engine.freeBeamReady || progress.boosterInventory.beam > 0
            case .rainbow:
                funded = progress.boosterInventory.rainbow > 0
            case .rowLightning:
                funded = progress.boosterInventory.rowLightning > 0
            }
            if !funded {
                _ = engine.cancelBooster()
                aimGuideCache = nil
                announce("No \(armed.displayName) boosters left.")
                syncSimulationEffectFlags()
                return
            }
        }
        let isFireball = (equippedBooster == nil && engine.currentBubble == .fireball)
        if engine.fire() {
            lastFrameDate = nil
            aimGuideCache = nil
            activeShotWasFireball = isFireball
            burstCoordsDuringFlight.removeAll()
            projectileTrail.removeAll()
            if !reduceMotionEnabled {
                launcherRecoilElapsed = 0.0
            }
            if equippedBooster == nil {
                emitSound(isFireball ? .fireball : .launch)
                emitHaptic(isFireball ? .fireball : .launch)
            }
            syncSimulationEffectFlags()
        }
    }

    public func tick(now: Date) {
        guard screen == .playing, !isPaused, !isConfirmingAction else {
            lastFrameDate = nil
            return
        }
        let dt: Double
        if let previous = lastFrameDate {
            let elapsed = now.timeIntervalSince(previous)
            dt = elapsed > 0.25 ? (1.0 / 60.0) : min(0.05, max(0.0, elapsed))
        } else {
            dt = 1.0 / 60.0
        }
        lastFrameDate = now

        stepSimulation(dt: dt)
    }

    public func stepSimulation(dt: Double) {
        if engine.status == .firing {
            let wasBeamReady = engine.beamReady
            let preScrollCameraTopRow = engine.cameraTopRow
            let resolution = engine.step(dt: dt)
            if engine.activeProjectile?.bouncedOnLastStep == true {
                emitSound(.bounce)
                emitHaptic(.bounce)
            }
            if let proj = engine.activeProjectile {
                projectileTrail.append(TrailSegment(point: proj.position))
                if projectileTrail.count > 10 {
                    projectileTrail.removeFirst(projectileTrail.count - 10)
                }
            }
            if let pierced = engine.activeProjectile?.newlyPiercedThisStep, !pierced.isEmpty {
                for item in pierced {
                    burstCoordsDuringFlight.insert(item.coord)
                    popBursts.append(
                        PopBurstEffect(
                            position: item.position,
                            color: Color.orange,
                            isViewportSpace: false
                        )
                    )
                }
            }
            if let resolution {
                let wasFireball = activeShotWasFireball || resolution.fireballPierced
                activeShotWasFireball = false
                handleShotResolution(
                    resolution,
                    wasBeamReady: wasBeamReady,
                    wasFireball: wasFireball,
                    preScrollCameraTopRow: preScrollCameraTopRow
                )
            }
        }

        let targetTopRow = engine.cameraTopRow
        if openingPanElapsed >= 0 {
            if reduceMotionEnabled {
                displayCameraTopRow = targetTopRow
                openingPanElapsed = -1.0
            } else {
                openingPanElapsed += dt
                let t = min(1.0, openingPanElapsed / openingPanDuration)
                let eased = t * t * (3.0 - 2.0 * t)
                displayCameraTopRow = openingPanTargetTopRow * eased
                if t >= 1.0 {
                    displayCameraTopRow = targetTopRow
                    openingPanElapsed = -1.0
                }
            }
        } else if abs(displayCameraTopRow - targetTopRow) > 1e-4 {
            if reduceMotionEnabled {
                displayCameraTopRow = targetTopRow
            } else {
                let factor = min(1.0, dt * 8.5)
                displayCameraTopRow += (targetTopRow - displayCameraTopRow) * factor
                if abs(displayCameraTopRow - targetTopRow) < 0.002 {
                    displayCameraTopRow = targetTopRow
                }
            }
        } else if displayCameraTopRow != targetTopRow {
            displayCameraTopRow = targetTopRow
        }

        if objectivePillRemaining > 0 && openingPanElapsed < 0 {
            objectivePillRemaining = max(0, objectivePillRemaining - dt)
        }

        if swapAnimElapsed >= 0 {
            swapAnimElapsed += dt
            if swapAnimElapsed >= swapAnimDuration {
                swapAnimElapsed = -1.0
                swapFromCurrent = nil
                swapFromNext = nil
            }
        }

        if reloadAnimElapsed >= 0 {
            reloadAnimElapsed += dt
            if reloadAnimElapsed >= reloadAnimDuration {
                reloadAnimElapsed = -1.0
            }
        }

        if launcherRecoilElapsed >= 0 {
            launcherRecoilElapsed += dt
            if launcherRecoilElapsed >= launcherRecoilDuration {
                launcherRecoilElapsed = -1.0
            }
        }

        if !projectileTrail.isEmpty {
            for index in projectileTrail.indices {
                projectileTrail[index].age += dt
            }
            projectileTrail.removeAll { $0.age >= $0.duration }
        }

        if !starFlyEffects.isEmpty {
            for index in starFlyEffects.indices {
                starFlyEffects[index].age += dt
            }
            starFlyEffects.removeAll { $0.age >= $0.duration }
        }

        if stageClearBannerRemaining > 0 {
            stageClearBannerRemaining = max(0, stageClearBannerRemaining - dt)
        }

        if !finaleBubbles.isEmpty {
            for index in finaleBubbles.indices {
                if finaleBubbles[index].releaseDelay > 0 {
                    finaleBubbles[index].releaseDelay = max(0, finaleBubbles[index].releaseDelay - dt)
                    if finaleBubbles[index].releaseDelay == 0 && !finaleBubbles[index].hasLaunched {
                        finaleBubbles[index].hasLaunched = true
                        if finaleRemainingToDisplay > 0 {
                            finaleRemainingToDisplay -= 1
                            displayedWinFinaleShots = finaleRemainingToDisplay
                        }
                        emitSound(.finaleLaunch(index: index))
                        emitHaptic(.finaleLaunch)
                    }
                    continue
                }
                if !finaleBubbles[index].hasLaunched {
                    finaleBubbles[index].hasLaunched = true
                    if finaleRemainingToDisplay > 0 {
                        finaleRemainingToDisplay -= 1
                        displayedWinFinaleShots = finaleRemainingToDisplay
                    }
                }
                finaleBubbles[index].age += dt
                finaleBubbles[index].vy += 28.0 * dt
                finaleBubbles[index].position.x += finaleBubbles[index].vx * dt
                finaleBubbles[index].position.y += finaleBubbles[index].vy * dt
                if !finaleBubbles[index].hasBurst && finaleBubbles[index].age >= finaleBubbles[index].burstAtAge {
                    finaleBubbles[index].hasBurst = true
                    appendPopBurst(
                        PopBurstEffect(
                            position: finaleBubbles[index].position,
                            color: finaleBubbles[index].color,
                            isViewportSpace: true
                        )
                    )
                    appendScoreCallout(
                        FloatingScoreEffect(
                            position: finaleBubbles[index].position,
                            text: "+500",
                            accent: Color.yellow,
                            isViewportSpace: true,
                            isBanner: false,
                            duration: 0.72
                        )
                    )
                    emitSound(.pop(count: 2, combo: min(6, 2 + (index % 5))))
                }
            }
            finaleBubbles.removeAll { $0.hasBurst || $0.age >= $0.duration }
        }

        if winFinaleCountdown > 0 {
            winFinaleCountdown = max(0, winFinaleCountdown - dt)
            if winFinaleCountdown == 0 && !showWinOverlay && engine.status == .won {
                displayedWinFinaleShots = nil
                showWinOverlay = true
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

        if beamReadyPulseRemaining > 0 {
            beamReadyPulseRemaining = max(0, beamReadyPulseRemaining - dt)
        }

        if unlockToastTimer > 0 {
            unlockToastTimer = max(0, unlockToastTimer - dt)
            if unlockToastTimer == 0 {
                if reduceMotionEnabled {
                    unlockToastAnimal = nil
                } else {
                    withAnimation(.easeIn(duration: 0.25)) {
                        unlockToastAnimal = nil
                    }
                }
            }
        }

        if boosterGrantTimer > 0 {
            boosterGrantTimer = max(0, boosterGrantTimer - dt)
            if boosterGrantTimer == 0 {
                boosterGrantBanner = nil
            }
        }

        if !popBursts.isEmpty {
            for index in popBursts.indices {
                popBursts[index].age += dt
            }
            popBursts.removeAll { $0.age >= $0.duration }
        }

        if !poppingBubbles.isEmpty {
            for index in poppingBubbles.indices {
                if poppingBubbles[index].delay > 0 {
                    poppingBubbles[index].delay = max(0, poppingBubbles[index].delay - dt)
                    continue
                }
                poppingBubbles[index].age += dt
                if !poppingBubbles[index].didBurst && poppingBubbles[index].age >= poppingBubbles[index].swellDuration {
                    poppingBubbles[index].didBurst = true
                    let p = poppingBubbles[index]
                    appendPopBurst(
                        PopBurstEffect(position: p.position, color: p.burstColor, isViewportSpace: false)
                    )
                    appendScoreCallout(
                        FloatingScoreEffect(
                            position: Point2D(
                                x: min(HexGrid.boardWidth - 1.4, max(1.4, p.position.x)),
                                y: max(1.6, p.position.y - 0.35)
                            ),
                            text: p.scoreText,
                            accent: p.burstColor,
                            isViewportSpace: false,
                            isBanner: false,
                            duration: 0.72
                        )
                    )
                }
            }
            poppingBubbles.removeAll { $0.didBurst }
        }

        if !blackHoleSwallows.isEmpty {
            for index in blackHoleSwallows.indices {
                blackHoleSwallows[index].age += dt
            }
            blackHoleSwallows.removeAll { $0.age >= $0.duration }
        }

        if !bombBlasts.isEmpty {
            for index in bombBlasts.indices {
                bombBlasts[index].age += dt
            }
            bombBlasts.removeAll { $0.age >= $0.duration }
        }

        if !snapRipples.isEmpty {
            for index in snapRipples.indices {
                if snapRipples[index].delay > 0 {
                    snapRipples[index].delay = max(0, snapRipples[index].delay - dt)
                    continue
                }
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

        if !columnBeams.isEmpty {
            for index in columnBeams.indices {
                columnBeams[index].age += dt
            }
            columnBeams.removeAll { $0.age >= $0.duration }
        }

        if !energyOrbs.isEmpty {
            for index in energyOrbs.indices {
                energyOrbs[index].age += dt
            }
            energyOrbs.removeAll { $0.age >= $0.duration }
        }

        if !comboBanners.isEmpty {
            for index in comboBanners.indices {
                comboBanners[index].age += dt
                comboBanners[index].position.y -= 1.2 * dt
            }
            comboBanners.removeAll { $0.age >= $0.duration }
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
            var indicesToRemove: [Int] = []

            for index in fallingBubbles.indices {
                if fallingBubbles[index].releaseDelay > 0 {
                    fallingBubbles[index].releaseDelay = max(0, fallingBubbles[index].releaseDelay - dt)
                    continue
                }
                fallingBubbles[index].age += dt
                fallingBubbles[index].spin += fallingBubbles[index].spinSpeed * dt
                fallingBubbles[index].vy += gravity * dt
                let targetX = HexGrid.bucketCenterX(forIndex: fallingBubbles[index].targetBucket)
                let dx = targetX - fallingBubbles[index].position.x
                if fallingBubbles[index].vy > 0 {
                    fallingBubbles[index].vx += dx * 5.2 * dt
                    fallingBubbles[index].vx *= max(0.80, 1.0 - 2.6 * dt)
                } else {
                    fallingBubbles[index].vx *= max(0.88, 1.0 - 0.8 * dt)
                }
                fallingBubbles[index].position.x += fallingBubbles[index].vx * dt
                fallingBubbles[index].position.y += fallingBubbles[index].vy * dt

                if fallingBubbles[index].position.x < minX {
                    fallingBubbles[index].position.x = minX
                    fallingBubbles[index].vx = abs(fallingBubbles[index].vx) * 0.72
                } else if fallingBubbles[index].position.x > maxX {
                    fallingBubbles[index].position.x = maxX
                    fallingBubbles[index].vx = -abs(fallingBubbles[index].vx) * 0.72
                }

                if fallingBubbles[index].bounceCount == 0 && fallingBubbles[index].position.y >= HexGrid.bucketTopY {
                    let bIdx = fallingBubbles[index].targetBucket
                    let bucketW = HexGrid.boardWidth / Double(HexGrid.bucketCount)
                    let bMinX = Double(bIdx) * bucketW + 0.55
                    let bMaxX = Double(bIdx + 1) * bucketW - 0.55
                    fallingBubbles[index].position.x = min(bMaxX, max(bMinX, fallingBubbles[index].position.x))
                    fallingBubbles[index].position.y = HexGrid.bucketTopY
                    fallingBubbles[index].vy = -max(5.5, abs(fallingBubbles[index].vy) * 0.44)
                    fallingBubbles[index].vx *= 0.55
                    fallingBubbles[index].bounceCount = 1
                    fallingBubbles[index].hasLanded = true

                    triggerBucketFlash(index: bIdx)
                    let basePts = HexGrid.bucketValues[bIdx]
                    let pts = (bIdx == 2 && engine.companionTrait == .wideCenterBucket)
                        ? Int((Double(basePts) * 1.25).rounded())
                        : basePts
                    appendScoreCallout(
                        FloatingScoreEffect(
                            position: Point2D(
                                x: min(HexGrid.boardWidth - 1.5, max(1.5, fallingBubbles[index].position.x)),
                                y: HexGrid.bucketTopY - 0.6
                            ),
                            text: "+\(pts)",
                            accent: bIdx == 2 ? Color.yellow : Color.cyan,
                            isViewportSpace: true,
                            isBanner: false,
                            duration: 0.78
                        )
                    )
                    if !fallingBubbles[index].fromBoosterShot {
                        let bias = (Double(effectRng.nextInt(upperBound: 200)) / 100.0) - 1.0
                        appendEnergyOrb(
                            EnergyOrbEffect(
                                startPoint: fallingBubbles[index].position,
                                isStartViewportSpace: true,
                                targetPoint: Point2D(x: HexGrid.boardWidth * 0.16, y: HexGrid.boardHeight + 1.2),
                                color: Color.orange,
                                arcBias: bias
                            )
                        )
                    }
                    if bucketAudioThisFrame < 2 {
                        bucketAudioThisFrame += 1
                        emitSound(.bucket(index: bIdx))
                        emitHaptic(.bucket)
                    }
                } else if fallingBubbles[index].bounceCount >= 1
                            && fallingBubbles[index].vy > 0
                            && fallingBubbles[index].position.y >= HexGrid.bucketTopY + 0.45 {
                    appendPopBurst(
                        PopBurstEffect(
                            position: Point2D(x: fallingBubbles[index].position.x, y: HexGrid.bucketTopY + 0.35),
                            color: BubblePalette.accentColor(for: fallingBubbles[index].kind),
                            isViewportSpace: true
                        )
                    )
                    indicesToRemove.append(index)
                }
            }
            for idx in indicesToRemove.reversed() {
                fallingBubbles.remove(at: idx)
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

        syncSimulationEffectFlags()
    }

    private func syncSimulationEffectFlags() {
        let pulsing = beamReadyPulseRemaining > 0
        if isBeamReadyPulsing != pulsing {
            isBeamReadyPulsing = pulsing
        }
        let simulating = hasActiveVisualEffects
        if isSimulatingEffects != simulating {
            isSimulatingEffects = simulating
        }
    }

    private func appendPopBurst(_ effect: PopBurstEffect) {
        if popBursts.count >= Self.maxPopBursts {
            popBursts.removeFirst()
        }
        popBursts.append(effect)
    }

    private func appendScoreCallout(_ effect: FloatingScoreEffect) {
        if scoreCallouts.count >= Self.maxScoreCallouts {
            if let nonBannerIdx = scoreCallouts.firstIndex(where: { !$0.isBanner }) {
                scoreCallouts.remove(at: nonBannerIdx)
            } else {
                scoreCallouts.removeFirst()
            }
        }
        scoreCallouts.append(effect)
    }

    private func appendEnergyOrb(_ effect: EnergyOrbEffect) {
        if energyOrbs.count >= Self.maxEnergyOrbs {
            energyOrbs.removeFirst()
        }
        energyOrbs.append(effect)
    }

    private func triggerBucketFlash(index: Int) {
        if let existing = bucketFlashes.firstIndex(where: { $0.bucketIndex == index }) {
            bucketFlashes[existing].age = 0
        } else {
            bucketFlashes.append(BucketFlashEffect(bucketIndex: index))
        }
    }

    public func syncAmbient() {
        onAmbientChanged?(preferences.ambientEnabled, activeWorldTheme, preferences.soundEnabled)
    }

    private func handleShotResolution(
        _ resolution: ShotResolution,
        wasBeamReady: Bool,
        wasFireball: Bool,
        preScrollCameraTopRow: Double
    ) {
        // Atomically debit inventory-funded tray boosters and commit progress + board snapshot in ONE checkpoint write.
        let wasTrayOrBeamShot = (engine.lastFiredTrayBooster != nil) || engine.lastFiredBoosterWasFree || (resolution.beamKindFired != nil) || wasFireball
        if let tray = engine.lastFiredTrayBooster, !engine.lastFiredBoosterWasFree {
            _ = progress.consumeBooster(tray)
        }
        progress.recordShotResolution(resolution, runBankShots: engine.bankShotCount)
        if !reduceMotionEnabled && resolution.statusAfterShot == .ready && !wasTrayOrBeamShot {
            reloadAnimElapsed = 0.0
        }

        let firedBooster = resolution.beamKindFired
        let isPiercingShot = (firedBooster != nil) || wasFireball

        // Tactile 2-ring damped hex neighbor impact ripple on snap (never for Beam / Fireball shots)
        if !isPiercingShot && !resolution.blackHoleSwallowed {
            let originPos = resolution.snappedPosition
            let ring1 = engine.grid.neighbors(of: resolution.snappedCoord)
            var visitedRipple: Set<HexCoord> = [resolution.snappedCoord]
            for neighbor in ring1 {
                visitedRipple.insert(neighbor)
                guard engine.grid.bubble(at: neighbor) != nil else { continue }
                let nPos = engine.grid.center(for: neighbor)
                let vx = nPos.x - originPos.x
                let vy = nPos.y - originPos.y
                let len = max(0.001, hypot(vx, vy))
                snapRipples.append(SnapRippleEffect(coord: neighbor, dx: vx / len, dy: vy / len, delay: 0.0, amplitudeScale: 1.0))
            }
            for n1 in ring1 {
                for n2 in engine.grid.neighbors(of: n1) where visitedRipple.insert(n2).inserted && engine.grid.bubble(at: n2) != nil {
                    let nPos = engine.grid.center(for: n2)
                    let vx = nPos.x - originPos.x
                    let vy = nPos.y - originPos.y
                    let len = max(0.001, hypot(vx, vy))
                    snapRipples.append(SnapRippleEffect(coord: n2, dx: vx / len, dy: vy / len, delay: 0.040, amplitudeScale: 0.42))
                }
            }
        }

        if resolution.blackHoleSwallowed, let holeCoord = resolution.blackHoleCoord {
            emitSound(.blackHole)
            emitHaptic(.blackHole)
            blackHoleSwallows.append(
                BlackHoleSwallowEffect(
                    start: resolution.snappedPosition,
                    target: engine.grid.center(for: holeCoord),
                    kind: resolution.snappedKind
                )
            )
        }
        if !resolution.crackedWood.isEmpty {
            emitSound(.woodCrack)
            emitHaptic(.woodCrack)
        }
        if !resolution.destroyedWood.isEmpty {
            emitSound(.woodBreak)
            emitHaptic(.woodCrack)
        }
        if !resolution.dissipatedClouds.isEmpty {
            emitSound(.cloudPoof)
            for cloud in resolution.dissipatedClouds {
                appendPopBurst(PopBurstEffect(position: cloud.position, color: Color.white, isViewportSpace: false))
            }
        }
        if !resolution.paintSplashed.isEmpty {
            emitSound(.paintSplash)
            emitHaptic(.paintSplash)
            for splash in resolution.paintSplashed {
                appendPopBurst(PopBurstEffect(position: splash.position, color: BubblePalette.accentColor(for: splash.kind), isViewportSpace: false))
            }
        }
        if resolution.movesDelta > 0 {
            emitSound(.plusMoves)
            emitHaptic(.plusMoves)
            appendScoreCallout(
                FloatingScoreEffect(
                    position: resolution.snappedPosition,
                    text: "+\(resolution.movesDelta) SHOTS!",
                    accent: Color.green,
                    isViewportSpace: false,
                    isBanner: true,
                    duration: 0.95
                )
            )
        } else if resolution.movesDelta < 0 {
            emitSound(.minusMoves)
            emitHaptic(.minusMoves)
            appendScoreCallout(
                FloatingScoreEffect(
                    position: resolution.snappedPosition,
                    text: "\(resolution.movesDelta) SHOTS",
                    accent: Color.red,
                    isViewportSpace: false,
                    isBanner: true,
                    duration: 0.95
                )
            )
        }

        if let firedBooster {
            shakeTimeRemaining = max(shakeTimeRemaining, firedBooster == .superBeam ? 0.30 : 0.22)
            emitSound(firedBooster == .superBeam ? .superBeam : .beam)
            emitHaptic(firedBooster == .superBeam ? .superBeam : .beam)
            setTransientCompanionMood(.celebrate, duration: 1.25)
            if let origin = resolution.beamOrigin, let endpoint = resolution.beamEndpoint {
                let viewportOrigin = Point2D(
                    x: origin.x,
                    y: origin.y - preScrollCameraTopRow * HexGrid.rowHeight
                )
                let viewportEndpoint = Point2D(
                    x: endpoint.x,
                    y: endpoint.y - preScrollCameraTopRow * HexGrid.rowHeight
                )
                columnBeams.append(
                    ColumnBeamEffect(
                        kind: firedBooster,
                        origin: viewportOrigin,
                        endpoint: viewportEndpoint,
                        duration: firedBooster == .superBeam ? 0.95 : 0.90
                    )
                )
            }
        } else if resolution.bombDetonated {
            shakeTimeRemaining = 0.24
            bombBlasts.append(BombBlastEffect(position: resolution.snappedPosition))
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
        } else if !resolution.blackHoleSwallowed {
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
                popBursts.append(
                    PopBurstEffect(
                        position: cracked.position,
                        color: Color.cyan,
                        isViewportSpace: false
                    )
                )
            }
        }

        let comboMult = GameEngine.comboMultiplier(forCombo: max(1, resolution.comboCount))
        let perBubblePopScore = max(10, Int((10.0 * comboMult).rounded()))

        // Distance-ordered staggered popping wave (45ms per hex hop, 85ms swell before burst)
        for popped in resolution.popped {
            let burstColor: Color = {
                if let firedBooster {
                    return firedBooster == .superBeam ? BubblePalette.superBeamGold : BubblePalette.beamCyan
                }
                if wasFireball { return Color.orange }
                return BubblePalette.accentColor(for: popped.kind)
            }()

            if !(wasFireball && burstCoordsDuringFlight.contains(popped.coord)) {
                if reduceMotionEnabled {
                    appendPopBurst(
                        PopBurstEffect(position: popped.position, color: burstColor, isViewportSpace: false)
                    )
                    appendScoreCallout(
                        FloatingScoreEffect(
                            position: Point2D(
                                x: min(HexGrid.boardWidth - 1.4, max(1.4, popped.position.x)),
                                y: max(1.6, popped.position.y - 0.35)
                            ),
                            text: "+\(perBubblePopScore)",
                            accent: burstColor,
                            isViewportSpace: false,
                            isBanner: false,
                            duration: 0.72
                        )
                    )
                } else {
                    let hopDist = Int(round(hypot(popped.position.x - resolution.snappedPosition.x, popped.position.y - resolution.snappedPosition.y) / HexGrid.bubbleDiameter))
                    let delay = min(0.32, Double(max(0, hopDist)) * 0.045)
                    if poppingBubbles.count >= 48 { poppingBubbles.removeFirst() }
                    poppingBubbles.append(
                        PoppingBubbleEffect(
                            position: popped.position,
                            kind: popped.kind,
                            burstColor: burstColor,
                            scoreText: "+\(perBubblePopScore)",
                            delay: delay
                        )
                    )
                }
            }

            if !isPiercingShot {
                let bias = (Double(effectRng.nextInt(upperBound: 200)) / 100.0) - 1.0
                appendEnergyOrb(
                    EnergyOrbEffect(
                        startPoint: popped.position,
                        isStartViewportSpace: false,
                        targetPoint: Point2D(x: HexGrid.boardWidth * 0.84, y: HexGrid.boardHeight + 1.2),
                        color: BubblePalette.accentColor(for: popped.kind),
                        arcBias: bias
                    )
                )
            }
        }
        burstCoordsDuringFlight.removeAll()

        if !resolution.dropped.isEmpty {
            emitSound(.drop(count: resolution.dropped.count))
            let sortedDropped = resolution.dropped.sorted {
                if $0.coord.row != $1.coord.row { return $0.coord.row > $1.coord.row }
                return $0.coord.col < $1.coord.col
            }
            let uniqueRowsDesc = Array(Set(sortedDropped.map(\.coord.row))).sorted(by: >)
            let rowRankByRow = Dictionary(uniqueKeysWithValues: uniqueRowsDesc.enumerated().map { ($1, $0) })
            let clusterCenterX = sortedDropped.map(\.position.x).reduce(0.0, +) / Double(max(1, sortedDropped.count))

            for dropped in sortedDropped.prefix(Self.maxFallingBubbles) {
                let rowRank = rowRankByRow[dropped.coord.row] ?? 0
                let releaseDelay = min(0.14, Double(rowRank) * 0.018)
                let jitter = Double(effectRng.nextInt(upperBound: 1000)) / 1000.0 - 0.5
                let outwardSign: Double = (dropped.position.x - clusterCenterX) >= 0 ? 1.0 : -1.0
                let outwardMag = min(3.2, abs(dropped.position.x - clusterCenterX) * 0.65 + 1.1)
                let vx = outwardSign * outwardMag + jitter * 5.2
                let vy = -6.5 - Double(effectRng.nextInt(upperBound: 450)) / 100.0
                let spinSpeed = (jitter >= 0 ? 1.0 : -1.0) * (4.0 + abs(jitter) * 6.0)
                let bucketIdx = HexGrid.bucketIndex(forX: dropped.position.x)
                let viewportPos = Point2D(
                    x: dropped.position.x,
                    y: max(-3.0, dropped.position.y - preScrollCameraTopRow * HexGrid.rowHeight)
                )
                if fallingBubbles.count >= Self.maxFallingBubbles {
                    fallingBubbles.removeFirst()
                }
                fallingBubbles.append(
                    FallingBubbleEffect(
                        position: viewportPos,
                        vx: vx,
                        vy: vy,
                        kind: dropped.kind,
                        targetBucket: bucketIdx,
                        releaseDelay: releaseDelay,
                        spinSpeed: spinSpeed,
                        fromBoosterShot: isPiercingShot
                    )
                )
            }
        }

        if resolution.comboCount >= 2 {
            let multText = String(format: "%.1fx", GameEngine.comboMultiplier(forCombo: resolution.comboCount))
            let snapViewportY = resolution.snappedPosition.y - preScrollCameraTopRow * HexGrid.rowHeight
            let bannerY = max(3.6, min(HexGrid.dangerLineY - 2.6, snapViewportY - 1.4))
            comboBanners.append(
                ComboBannerEffect(
                    position: Point2D(x: HexGrid.boardWidth * 0.5, y: bannerY),
                    comboCount: resolution.comboCount,
                    multiplierText: multText
                )
            )
            let praise: String = {
                switch resolution.comboCount {
                case 2: return "NICE!"
                case 3: return "COOL!"
                case 4: return "GOOD!"
                case 5: return "GREAT!"
                case 6: return "AWESOME!"
                default: return "AMAZING!"
                }
            }()
            appendScoreCallout(
                FloatingScoreEffect(
                    position: Point2D(x: HexGrid.boardWidth * 0.5, y: max(2.2, bannerY - 1.3)),
                    text: praise,
                    accent: Color(red: 1.0, green: 0.84, blue: 0.18),
                    isViewportSpace: true,
                    isBanner: true,
                    duration: 0.90
                )
            )
        }

        if resolution.bankShotMatch {
            scoreCallouts.append(
                FloatingScoreEffect(
                    position: Point2D(
                        x: min(HexGrid.boardWidth - 4.4, max(4.4, resolution.snappedPosition.x)),
                        y: max(2.2, resolution.snappedPosition.y - 1.25)
                    ),
                    text: "BANK SHOT! +\(resolution.bankShotBonus)",
                    accent: Color(red: 0.98, green: 0.68, blue: 0.16),
                    isViewportSpace: false,
                    isBanner: true,
                    duration: 0.95
                )
            )
        }

        if resolution.dropBonus > 0 {
            let dropAvgX = resolution.dropped.isEmpty
                ? resolution.snappedPosition.x
                : resolution.dropped.map(\.position.x).reduce(0.0, +) / Double(resolution.dropped.count)
            let dropAvgY = resolution.dropped.isEmpty
                ? resolution.snappedPosition.y
                : resolution.dropped.map(\.position.y).reduce(0.0, +) / Double(resolution.dropped.count)
            scoreCallouts.append(
                FloatingScoreEffect(
                    position: Point2D(
                        x: min(HexGrid.boardWidth - 4.5, max(4.5, dropAvgX)),
                        y: max(2.4, dropAvgY - 0.6)
                    ),
                    text: "AVALANCHE! +\(resolution.dropBonus)",
                    accent: Color.orange,
                    isViewportSpace: false,
                    isBanner: true,
                    duration: 0.95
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
        if let firedBooster {
            let beamName = firedBooster == .superBeam ? "Super Beam" : "Column Beam"
            if !resolution.popped.isEmpty {
                announcementParts.append("\(beamName) blasted \(resolution.popped.count)")
            } else {
                announcementParts.append("\(beamName) fired")
            }
        } else if wasFireball {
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

        let projectedAfter = engine.projectedStarsForPuzzle()
        if projectedAfter > lastProjectedStars && engine.stageDefinition != nil {
            for starIdx in (lastProjectedStars + 1)...projectedAfter {
                let targetX = HexGrid.boardWidth * (0.28 + Double(starIdx - 1) * 0.22)
                starFlyEffects.append(
                    StarFlyEffect(
                        startPoint: Point2D(x: HexGrid.boardWidth * 0.5, y: 8.5),
                        targetPoint: Point2D(x: targetX, y: -0.6),
                        starIndex: starIdx
                    )
                )
            }
            lastProjectedStars = projectedAfter
        }

        switch resolution.statusAfterShot {
        case .won:
            savedRunSnapshot = nil
            var grantNotes: [String] = []
            switch engine.mode {
            case let .puzzle(stageId):
                let prevStars = progress.stageRecords[stageId]?.stars ?? 0
                let earnedStars = engine.starsForCurrentPuzzle()
                progress.recordStageWin(stageId: stageId, score: engine.score, stars: earnedStars)
                if earnedStars >= 3 && prevStars < 3 {
                    let rotating = TrayBoosterKind.allCases[stageId % TrayBoosterKind.allCases.count]
                    progress.grantBooster(rotating, count: 1)
                    grantNotes.append("+1 \(rotating.displayName) (3★)")
                }
                if stageId > 30 && stageId % 5 == 0 {
                    progress.grantBooster(.bomb, count: 1)
                    progress.grantBooster(.beam, count: 1)
                    grantNotes.append("Chapter Bonus: +1 Bomb, +1 Beam")
                }
                if let diversity = progress.grantDiversityWinIfNew(companionId: activeCompanion.id) {
                    grantNotes.append("+1 \(diversity.kind.displayName) (\(activeCompanion.name) Gift)")
                }
                lastUnlockedFact = AnimalFactCatalog.fact(forStageId: stageId)
            case let .daily(dateKey, _):
                let firstToday = (progress.dailyBestScores[dateKey] == nil)
                progress.recordDailyWin(dateKey: dateKey, score: engine.score)
                if firstToday {
                    progress.grantBooster(.rainbow, count: 1)
                    progress.grantBooster(.bomb, count: 1)
                    grantNotes.append("Daily Reward: +1 Rainbow, +1 Bomb")
                }
                lastUnlockedFact = AnimalFactCatalog.dailyFact(forDateKey: dateKey)
            case .endless:
                break
            }
            if !grantNotes.isEmpty {
                boosterGrantBanner = grantNotes.joined(separator: " · ")
                boosterGrantTimer = 4.5
            }
            companionMoodTimer = 0
            if companionMood != .victory {
                companionMood = .victory
            }
            spawnVictoryRain()
            if !reduceMotionEnabled && resolution.finaleShotCount > 0 {
                stageClearBannerRemaining = 0.85
                finaleRemainingToDisplay = resolution.finaleShotCount
                displayedWinFinaleShots = resolution.finaleShotCount
                let cadence = resolution.finaleShotCount > 20 ? 0.08 : 0.105
                let paletteColors = BubbleColor.allCases.map { BubblePalette.sphereColors(for: $0).light }
                for idx in 0..<resolution.finaleShotCount {
                    let bIdx = idx < resolution.finaleBucketHits.count ? resolution.finaleBucketHits[idx] : (idx % HexGrid.bucketCount)
                    let targetX = Double(effectRng.nextInt(upperBound: 1000)) / 1000.0 * (HexGrid.boardWidth - 4.0) + 2.0
                    let vx = (targetX - HexGrid.launcherOrigin.x) * 1.45
                    let vy = -38.0 - Double(effectRng.nextInt(upperBound: 1000)) / 1000.0 * 14.0
                    let color = paletteColors[idx % paletteColors.count]
                    finaleBubbles.append(
                        FinaleFireworkBubble(
                            position: HexGrid.launcherOrigin,
                            vx: vx,
                            vy: vy,
                            color: color,
                            bucketIndex: bIdx,
                            releaseDelay: 0.40 + Double(idx) * cadence,
                            burstAtAge: 0.45 + Double(effectRng.nextInt(upperBound: 220)) / 1000.0
                        )
                    )
                }
                winFinaleCountdown = 0.40 + Double(resolution.finaleShotCount) * cadence + 0.65
                showWinOverlay = false
            } else {
                displayedWinFinaleShots = nil
                winFinaleCountdown = 0.0
                showWinOverlay = true
            }
            emitSound(.stageWin)
            emitHaptic(.win)
            let unlockAnnouncement = checkAndNotifySanctuaryUnlocks(showToast: false, persist: false)
            persistCheckpoint()
            var message = "Stage cleared! Score \(engine.score)."
            if let fact = lastUnlockedFact {
                message += " New field note discovered: \(fact.title)."
            }
            if let unlockAnnouncement {
                message += " \(unlockAnnouncement)"
            }
            announce(message)
        case .lost:
            savedRunSnapshot = nil
            switch engine.mode {
            case let .puzzle(stageId):
                progress.recordStageLoss(stageId: stageId)
            case .daily:
                progress.recordLevelLoss()
            case let .endless(seed):
                progress.recordEndlessScore(engine.score, seed: seed)
            }
            companionMoodTimer = 0
            if companionMood != .danger {
                companionMood = .danger
            }
            emitSound(.gameOver)
            emitHaptic(.lose)
            let unlockAnnouncement = checkAndNotifySanctuaryUnlocks(showToast: false, persist: false)
            persistCheckpoint()
            let outOfShots = engine.remainingShotBudget == 0 && !engine.hasReachedDangerLine
            var message = outOfShots
                ? "Out of shots. Final score \(engine.score)."
                : "Board full. Final score \(engine.score)."
            if let unlockAnnouncement {
                message += " \(unlockAnnouncement)"
            }
            announce(message)
        case .ready, .firing:
            if screen == .playing {
                savedRunSnapshot = engine.makeSnapshot()
            }
            if case let .endless(seed) = engine.mode, engine.score > progress.endlessHighScore {
                progress.recordEndlessScore(engine.score, seed: seed)
            }
            if !wasBeamReady && engine.beamReady {
                beamReadyPulseRemaining = 0.90
                emitSound(.beamReady)
                emitHaptic(.beamReady)
                setTransientCompanionMood(.celebrate, duration: 1.25)
                announcementParts.append("Column Beam ready")
                if !progress.seenMechanicTips.contains(.fireball) {
                    if let current = activeMechanicTip, current != .fireball {
                        pendingMechanicTips.insert(current, at: 0)
                    }
                    activeMechanicTip = .fireball
                }
            }
            let unlockAnnouncement = checkAndNotifySanctuaryUnlocks(showToast: true, persist: false)
            persistCheckpoint()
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

        syncSimulationEffectFlags()
    }

    private func checkAndNotifySanctuaryUnlocks(showToast: Bool, persist: Bool = true) -> String? {
        let newlyIds = progress.evaluateSanctuaryUnlocks()
        guard !newlyIds.isEmpty else { return nil }
        if persist {
            saveProgress()
        }
        let unlocked = newlyIds.compactMap { SanctuaryCatalog.animal(id: $0) }
        guard let first = unlocked.first else { return nil }
        lastUnlockedAnimals.append(contentsOf: unlocked)
        hearAnimalCall(first)
        if showToast {
            if reduceMotionEnabled {
                unlockToastAnimal = first
            } else {
                withAnimation(.easeOut(duration: 0.28)) {
                    unlockToastAnimal = first
                }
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
            target = engine.isInDangerZone ? .danger : .idle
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
        poppingBubbles.removeAll()
        blackHoleSwallows.removeAll()
        bombBlasts.removeAll()
        snapRipples.removeAll()
        fallingBubbles.removeAll()
        scoreCallouts.removeAll()
        comboBanners.removeAll()
        columnBeams.removeAll()
        energyOrbs.removeAll()
        lightningBeams.removeAll()
        bucketFlashes.removeAll()
        victoryConfetti.removeAll()
        finaleBubbles.removeAll()
        starFlyEffects.removeAll()
        projectileTrail.removeAll()
        burstCoordsDuringFlight.removeAll()
        activeShotWasFireball = false
        aimGuideCache = nil
        shakeTimeRemaining = 0
        beamReadyPulseRemaining = 0
        swapAnimElapsed = -1.0
        swapFromCurrent = nil
        swapFromNext = nil
        reloadAnimElapsed = -1.0
        launcherRecoilElapsed = -1.0
        openingPanElapsed = -1.0
        objectivePillRemaining = 0.0
        stageClearBannerRemaining = 0.0
        winFinaleCountdown = 0.0
        lastProjectedStars = 0
        finaleRemainingToDisplay = 0
        displayedWinFinaleShots = nil
        showWinOverlay = false
        displayCameraTopRow = engine.cameraTopRow
        companionMood = .idle
        companionMoodTimer = 0
        unlockToastAnimal = nil
        unlockToastTimer = 0
        activeMechanicTip = nil
        pendingMechanicTips = []
        isAimingDrag = false
        isDragCancelled = false
        lastFrameDate = nil
        syncSimulationEffectFlags()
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
