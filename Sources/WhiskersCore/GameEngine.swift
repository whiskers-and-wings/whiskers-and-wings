import Foundation

/// Pure deterministic Bubble Shooter state machine for Curated Puzzle, Daily Challenge, and Endless Arcade modes.
public struct GameEngine: Equatable, Sendable {
    public static let endlessMissesPerRowPush = 5
    public static let endlessInitialRows = 8
    public static let endlessSpecialProbability = 0.08
    public static let beamChargeThreshold = 18
    public static let fasterBeamChargeThreshold = 14
    public static let dropBombThresholdDefault = 20
    public static let fasterDropBombThreshold = 15
    public static let beamStreakThresholdDefault = 7
    public static let fasterBeamStreakThreshold = 5
    public static let superBeamStreakThreshold = 3
    public static let comboChargeThreshold = beamChargeThreshold

    private struct ActiveBeamShot: Equatable, Sendable {
        let kind: BoosterKind
        let angleRadians: Double
    }

    public let mode: GameMode
    public let companionTrait: CompanionTrait?
    private let endlessWorld: WorldTheme
    public private(set) var status: GameStatus
    public private(set) var grid: HexGrid
    public private(set) var rng: DeterministicRNG
    public private(set) var currentBubble: BubbleKind
    public private(set) var nextBubble: BubbleKind
    public private(set) var upcomingBubble: BubbleKind?
    public private(set) var activeProjectile: ActiveProjectile?
    private var activeBeamShot: ActiveBeamShot?
    public private(set) var aimAngleRadians: Double
    public private(set) var score: Int
    public private(set) var comboCount: Int
    public private(set) var comboCharge: Int
    public private(set) var dropBombCharge: Int
    public private(set) var popStreakCharge: Int
    public private(set) var freeBombReady: Bool
    public private(set) var freeBeamReady: Bool
    public private(set) var superBeamAvailable: Bool
    public private(set) var equippedBooster: BoosterKind?
    public private(set) var lastFiredTrayBooster: TrayBoosterKind?
    public private(set) var lastFiredBoosterWasFree: Bool = false
    public private(set) var cameraTopRow: Double
    public private(set) var shotsFired: Int
    public private(set) var remainingShots: Int
    public private(set) var bonusShotsAwarded: Int
    public private(set) var shotsUntilCeilingDrop: Int
    public private(set) var missesUntilRowPush: Int
    public private(set) var poppedCount: Int
    public private(set) var droppedCount: Int
    public private(set) var bankShotCount: Int
    public private(set) var endlessRowsPushed: Int
    public private(set) var remainingLanternCoords: Set<HexCoord>
    public private(set) var lastResolution: ShotResolution?
    public let stageDefinition: StageDefinition?

    public var beamCharge: Int {
        comboCharge
    }

    public var beamChargeThreshold: Int {
        companionTrait == .fasterFireball ? Self.fasterBeamChargeThreshold : Self.beamChargeThreshold
    }

    public var dropBombThreshold: Int {
        companionTrait == .avalancheBonus ? Self.fasterDropBombThreshold : Self.dropBombThresholdDefault
    }

    public var beamStreakThreshold: Int {
        companionTrait == .fasterFireball ? Self.fasterBeamStreakThreshold : Self.beamStreakThresholdDefault
    }

    public var fireballChargeThreshold: Int {
        beamChargeThreshold
    }

    public var beamReady: Bool {
        comboCharge >= beamChargeThreshold || freeBeamReady
    }

    public var fireballReady: Bool {
        beamReady && equippedBooster == nil && currentBubble != .fireball
    }

    public var superBeamReady: Bool {
        superBeamAvailable
    }

    public var isInDangerZone: Bool {
        grid.isInDangerZone(cameraTopRow: cameraTopRow)
    }

    public var hasReachedDangerLine: Bool {
        grid.hasReachedDangerLine(cameraTopRow: cameraTopRow)
    }

    public var worldLauncherOrigin: Point2D {
        Point2D(
            x: HexGrid.launcherOrigin.x,
            y: HexGrid.launcherOrigin.y + cameraTopRow * HexGrid.rowHeight
        )
    }

    /// Visible top-edge stop coordinate used by piercing Beam / Super Beam / Fireball shots.
    /// Regular non-piercing projectiles travel to the real ceiling (`grid.ceilingY() + bubbleRadius`).
    public var visibleCeilingStopY: Double {
        max(grid.ceilingY(), cameraTopRow * HexGrid.rowHeight) + HexGrid.bubbleRadius
    }

    /// Top-most logical row currently visible in the scrolled viewport (used for Beam/Fireball metadata).
    public var minVisibleSnapRow: Int {
        max(0, Int(floor(cameraTopRow)) - grid.ceilingDropOffset)
    }

    public var worldTheme: WorldTheme {
        stageDefinition?.world ?? endlessWorld
    }

    public var stageObjective: StageObjective {
        stageDefinition?.objective ?? .clearAll
    }

    public var totalLanternCount: Int {
        guard case let .rescueLanterns(coords) = stageObjective else { return 0 }
        return coords.count
    }

    public var ceilingDropInterval: Int? {
        stageDefinition?.ceilingDropInterval
    }

    public var remainingShotBudget: Int? {
        switch mode {
        case .puzzle, .daily:
            return remainingShots
        case .endless:
            return nil
        }
    }

    public var objectiveSummary: String {
        switch stageObjective {
        case .clearAll:
            return "Clear all bubbles"
        case let .rescueLanterns(coords):
            let freed = coords.count - remainingLanternCoords.count
            return "Lanterns freed: \(freed)/\(coords.count)"
        case .shotLimit:
            return "Zen shots left: \(remainingShots)"
        case .clearTopRow:
            let left = grid.cells.keys.filter { $0.row == 0 }.count
            return "Crown bubbles left: \(left)"
        }
    }

    public init(
        stageId: Int,
        seed: UInt64? = nil,
        companionTrait: CompanionTrait? = nil,
        superBeamAvailable: Bool = false
    ) {
        let stage = StageCatalog.stage(id: stageId) ?? StageCatalog.stages[0]
        let resolvedSeed = seed ?? (0x57A6_E000_0000_0000 ^ UInt64(stage.id) &* 0x9E37_79B9_7F4A_7C15)
        self.init(
            mode: .puzzle(stageId: stage.id),
            stage: stage,
            seed: resolvedSeed,
            companionTrait: companionTrait,
            superBeamAvailable: superBeamAvailable
        )
    }

    internal init(
        customStage: StageDefinition,
        seed: UInt64,
        companionTrait: CompanionTrait? = nil,
        initialBubble: BubbleKind? = nil,
        superBeamAvailable: Bool = false
    ) {
        self.init(
            mode: .puzzle(stageId: customStage.id),
            stage: customStage,
            seed: seed,
            companionTrait: companionTrait,
            superBeamAvailable: superBeamAvailable
        )
        if let initialBubble {
            self.currentBubble = initialBubble
        }
    }

    public init(
        dailyDateKey: String,
        companionTrait: CompanionTrait? = nil,
        superBeamAvailable: Bool = false
    ) {
        let stage = DailyChallenge.stage(forDateKey: dailyDateKey)
        let seed = DailyChallenge.seed(forDateKey: dailyDateKey) ^ 0xDA11_7000_0000_0001
        self.init(
            mode: .daily(dateKey: dailyDateKey, seed: seed),
            stage: stage,
            seed: seed,
            companionTrait: companionTrait,
            superBeamAvailable: superBeamAvailable
        )
    }

    private init(
        mode: GameMode,
        stage: StageDefinition,
        seed: UInt64,
        companionTrait: CompanionTrait?,
        superBeamAvailable: Bool
    ) {
        self.mode = mode
        self.companionTrait = companionTrait
        self.endlessWorld = stage.world
        self.stageDefinition = stage
        self.status = .ready
        let initialGrid = HexGrid(parityOffset: stage.initialParity, ceilingDropOffset: 0, cells: stage.layout)
        self.grid = initialGrid
        self.rng = DeterministicRNG(seed: seed)
        self.aimAngleRadians = .pi * 0.5
        self.score = 0
        self.comboCount = 0
        self.comboCharge = 0
        self.dropBombCharge = 0
        self.popStreakCharge = 0
        self.freeBombReady = false
        self.freeBeamReady = false
        self.superBeamAvailable = superBeamAvailable
        self.equippedBooster = nil
        self.lastFiredTrayBooster = nil
        self.lastFiredBoosterWasFree = false
        if let lowest = initialGrid.lowestVisualRow(), lowest >= HexGrid.dangerRow {
            self.cameraTopRow = Double(max(0, lowest - HexGrid.targetBottomVisibleRow))
        } else {
            self.cameraTopRow = 0.0
        }
        self.shotsFired = 0
        self.bonusShotsAwarded = 0
        self.remainingShots = stage.shotBudget + (companionTrait == .extraCeilingShot ? 2 : 0)
        self.shotsUntilCeilingDrop = (stage.ceilingDropInterval ?? stage.shotsPerCeilingDrop) + (companionTrait == .extraCeilingShot ? 1 : 0)
        self.missesUntilRowPush = 0
        self.poppedCount = 0
        self.droppedCount = 0
        self.bankShotCount = 0
        self.endlessRowsPushed = 0
        if case let .rescueLanterns(coords) = stage.objective {
            self.remainingLanternCoords = coords.filter { stage.layout[$0] != nil }
        } else {
            self.remainingLanternCoords = []
        }
        self.activeProjectile = nil
        self.activeBeamShot = nil
        self.lastResolution = nil

        self.currentBubble = .color(.red)
        self.nextBubble = .color(.blue)
        self.upcomingBubble = nil
        self.currentBubble = drawNextBubble(allowSpecial: false)
        self.nextBubble = drawNextBubble(allowSpecial: stage.allowSpecials)
        self.upcomingBubble = drawNextBubble(allowSpecial: stage.allowSpecials)
    }

    public init(
        endlessSeed: UInt64,
        world: WorldTheme = .redPandaGrove,
        companionTrait: CompanionTrait? = nil,
        superBeamAvailable: Bool = false
    ) {
        self.mode = .endless(seed: endlessSeed)
        self.companionTrait = companionTrait
        self.endlessWorld = world
        self.stageDefinition = nil
        self.status = .ready
        self.grid = HexGrid(parityOffset: 0, ceilingDropOffset: 0)
        self.rng = DeterministicRNG(seed: endlessSeed)
        self.aimAngleRadians = .pi * 0.5
        self.score = 0
        self.comboCount = 0
        self.comboCharge = 0
        self.dropBombCharge = 0
        self.popStreakCharge = 0
        self.freeBombReady = false
        self.freeBeamReady = false
        self.superBeamAvailable = superBeamAvailable
        self.equippedBooster = nil
        self.lastFiredTrayBooster = nil
        self.lastFiredBoosterWasFree = false
        self.cameraTopRow = 0.0
        self.shotsFired = 0
        self.bonusShotsAwarded = 0
        self.remainingShots = 0
        self.shotsUntilCeilingDrop = 0
        self.missesUntilRowPush = Self.endlessMissesPerRowPush
        self.poppedCount = 0
        self.droppedCount = 0
        self.bankShotCount = 0
        self.endlessRowsPushed = 0
        self.remainingLanternCoords = []
        self.activeProjectile = nil
        self.activeBeamShot = nil
        self.lastResolution = nil

        let initialColors: [BubbleColor] = [.red, .blue, .green, .yellow, .purple]
        for row in 0..<Self.endlessInitialRows {
            let cols = grid.columnCount(forRow: row)
            var previousColor: BubbleColor?
            for col in 0..<cols {
                let color: BubbleColor
                if let prev = previousColor, rng.nextInt(upperBound: 100) < 35 {
                    color = prev
                } else {
                    color = initialColors[rng.nextInt(upperBound: initialColors.count)]
                }
                grid.set(.color(color), at: HexCoord(row: row, col: col))
                previousColor = color
            }
        }

        self.currentBubble = .color(.red)
        self.nextBubble = .color(.blue)
        self.upcomingBubble = nil
        self.currentBubble = drawNextBubble(allowSpecial: false)
        self.nextBubble = drawNextBubble(allowSpecial: true)
        self.upcomingBubble = drawNextBubble(allowSpecial: true)
    }

    /// Captures a bit-exact snapshot when an in-progress run is idle between shots.
    public func makeSnapshot() -> SavedRunSnapshot? {
        guard status == .ready, shotsFired >= 1 else { return nil }
        return SavedRunSnapshot(
            mode: mode,
            endlessWorld: endlessWorld,
            companionTrait: companionTrait,
            grid: grid,
            rng: rng,
            currentBubble: currentBubble,
            nextBubble: nextBubble,
            upcomingBubble: upcomingBubble,
            aimAngleRadians: aimAngleRadians,
            score: score,
            comboCount: comboCount,
            comboCharge: comboCharge,
            shotsFired: shotsFired,
            shotsUntilCeilingDrop: shotsUntilCeilingDrop,
            missesUntilRowPush: missesUntilRowPush,
            poppedCount: poppedCount,
            droppedCount: droppedCount,
            bankShotCount: bankShotCount,
            endlessRowsPushed: endlessRowsPushed,
            remainingLanternCoords: remainingLanternCoords.sorted(),
            superBeamAvailable: superBeamAvailable,
            equippedBooster: equippedBooster,
            cameraTopRow: cameraTopRow,
            shotsRemaining: remainingShotBudget,
            bonusShotsAwarded: bonusShotsAwarded,
            dropBombCharge: dropBombCharge,
            popStreakCharge: popStreakCharge,
            freeBombReady: freeBombReady,
            freeBeamReady: freeBeamReady
        )
    }

    /// Restores a previously saved in-progress run bit-for-bit.
    public init(snapshot: SavedRunSnapshot) {
        self.mode = snapshot.mode
        self.companionTrait = snapshot.companionTrait
        self.endlessWorld = snapshot.endlessWorld
        switch snapshot.mode {
        case let .puzzle(stageId):
            self.stageDefinition = StageCatalog.stage(id: stageId) ?? StageCatalog.stages[0]
        case let .daily(dateKey, _):
            self.stageDefinition = DailyChallenge.stage(forDateKey: dateKey)
        case .endless:
            self.stageDefinition = nil
        }
        self.status = .ready
        self.grid = snapshot.grid
        self.rng = snapshot.rng
        self.currentBubble = snapshot.currentBubble
        self.nextBubble = snapshot.nextBubble
        self.upcomingBubble = snapshot.upcomingBubble
        self.activeProjectile = nil
        self.activeBeamShot = nil
        self.aimAngleRadians = Ballistics.clampAngle(radians: snapshot.aimAngleRadians)
        self.score = snapshot.score
        self.comboCount = snapshot.comboCount
        let threshold = (snapshot.companionTrait == .fasterFireball) ? Self.fasterBeamChargeThreshold : Self.beamChargeThreshold
        let sanitizedCharge = max(0, min(threshold, snapshot.comboCharge))
        self.comboCharge = sanitizedCharge
        self.dropBombCharge = snapshot.dropBombCharge
        self.popStreakCharge = snapshot.popStreakCharge
        self.freeBombReady = snapshot.freeBombReady
        self.freeBeamReady = snapshot.freeBeamReady
        self.superBeamAvailable = snapshot.superBeamAvailable
        self.lastFiredTrayBooster = nil
        self.lastFiredBoosterWasFree = false
        switch snapshot.equippedBooster {
        case .beam where sanitizedCharge >= threshold || snapshot.freeBeamReady:
            self.equippedBooster = .beam
        case .superBeam where snapshot.superBeamAvailable:
            self.equippedBooster = .superBeam
        case .bomb, .rainbow, .rowLightning:
            self.equippedBooster = snapshot.equippedBooster
        default:
            self.equippedBooster = nil
        }
        let maxCameraTop = Double(max(0, snapshot.grid.lowestVisualRow() ?? 0))
        let alignedCamera = (snapshot.cameraTopRow.isFinite && snapshot.cameraTopRow >= 0.0)
            ? min(maxCameraTop, floor(snapshot.cameraTopRow))
            : 0.0
        self.cameraTopRow = alignedCamera
        self.shotsFired = snapshot.shotsFired
        self.bonusShotsAwarded = snapshot.bonusShotsAwarded
        if let savedRemaining = snapshot.shotsRemaining {
            self.remainingShots = savedRemaining
        } else if let stage = self.stageDefinition {
            let traitBonus = (snapshot.companionTrait == .extraCeilingShot) ? 2 : 0
            self.remainingShots = max(0, stage.shotBudget + traitBonus + snapshot.bonusShotsAwarded - snapshot.shotsFired)
        } else {
            self.remainingShots = 0
        }
        self.shotsUntilCeilingDrop = snapshot.shotsUntilCeilingDrop
        self.missesUntilRowPush = snapshot.missesUntilRowPush
        self.poppedCount = snapshot.poppedCount
        self.droppedCount = snapshot.droppedCount
        self.bankShotCount = snapshot.bankShotCount
        self.endlessRowsPushed = snapshot.endlessRowsPushed
        self.remainingLanternCoords = Set(snapshot.remainingLanternCoords.filter { snapshot.grid.cells[$0] != nil })
        self.lastResolution = nil
    }

    internal mutating func debugSetComboCharge(_ value: Int) {
        comboCharge = max(0, min(beamChargeThreshold, value))
    }

    internal mutating func debugSetDropBombCharge(_ value: Int) {
        dropBombCharge = max(0, min(dropBombThreshold, value))
        freeBombReady = dropBombCharge >= dropBombThreshold
    }

    internal mutating func debugSetPopStreakCharge(_ value: Int) {
        popStreakCharge = max(0, min(beamStreakThreshold, value))
        freeBeamReady = popStreakCharge >= beamStreakThreshold
    }

    public mutating func grantBonusShots(_ count: Int) {
        guard count > 0 else { return }
        switch mode {
        case .puzzle, .daily:
            bonusShotsAwarded += count
            remainingShots += count
        case .endless:
            break
        }
    }

    public mutating func setAimAngle(_ radians: Double) {
        aimAngleRadians = Ballistics.clampAngle(radians: radians)
    }

    public func aimGuide() -> AimGuide {
        if let booster = equippedBooster {
            switch booster {
            case .beam, .superBeam:
                let hitRadius = (booster == .superBeam) ? Ballistics.superBeamHitRadius : Ballistics.beamHitRadius
                let trace = Ballistics.computeBeamTrace(
                    grid: grid,
                    origin: worldLauncherOrigin,
                    angleRadians: aimAngleRadians,
                    hitRadius: hitRadius,
                    cameraTopRow: cameraTopRow
                )
                return AimGuide(
                    points: [worldLauncherOrigin, trace.endpoint],
                    bounced: false,
                    predictedSnapCoord: nil,
                    predictedMatchCoords: [],
                    predictedBeamCoords: Set(trace.hitCoords),
                    beamEndpoint: trace.endpoint
                )
            case .bomb:
                return Ballistics.computeAimGuide(
                    grid: grid,
                    origin: worldLauncherOrigin,
                    angleRadians: aimAngleRadians,
                    maxBounces: 2,
                    piercing: false,
                    bubbleKind: .bomb,
                    cameraTopRow: cameraTopRow
                )
            case .rainbow:
                return Ballistics.computeAimGuide(
                    grid: grid,
                    origin: worldLauncherOrigin,
                    angleRadians: aimAngleRadians,
                    maxBounces: 2,
                    piercing: false,
                    bubbleKind: .rainbow,
                    cameraTopRow: cameraTopRow
                )
            case .rowLightning:
                return Ballistics.computeAimGuide(
                    grid: grid,
                    origin: worldLauncherOrigin,
                    angleRadians: aimAngleRadians,
                    maxBounces: 2,
                    piercing: false,
                    bubbleKind: .lightning,
                    cameraTopRow: cameraTopRow
                )
            }
        }
        return Ballistics.computeAimGuide(
            grid: grid,
            origin: worldLauncherOrigin,
            angleRadians: aimAngleRadians,
            maxBounces: 2,
            piercing: currentBubble == .fireball,
            bubbleKind: currentBubble == .fireball ? nil : currentBubble,
            cameraTopRow: cameraTopRow
        )
    }

    @discardableResult
    public mutating func swapBubbles() -> Bool {
        guard status == .ready, equippedBooster == nil, currentBubble != .fireball else { return false }
        swap(&currentBubble, &nextBubble)
        return true
    }

    @discardableResult
    public mutating func equipBeam() -> Bool {
        guard status == .ready, beamReady, equippedBooster != .beam else { return false }
        equippedBooster = .beam
        return true
    }

    @discardableResult
    public mutating func equipSuperBeam() -> Bool {
        guard status == .ready, superBeamAvailable, equippedBooster != .superBeam else { return false }
        equippedBooster = .superBeam
        return true
    }

    @discardableResult
    public mutating func equipTrayBooster(_ kind: TrayBoosterKind) -> Bool {
        guard status == .ready else { return false }
        let target = kind.boosterKind
        guard equippedBooster != target else { return false }
        equippedBooster = target
        return true
    }

    @discardableResult
    public mutating func cancelBooster() -> Bool {
        guard status == .ready, equippedBooster != nil else { return false }
        equippedBooster = nil
        return true
    }

    /// Compatibility alias forwarding to `equipBeam()`.
    @discardableResult
    public mutating func activateFireball() -> Bool {
        equipBeam()
    }

    @discardableResult
    public mutating func fire() -> Bool {
        guard status == .ready else { return false }
        lastFiredTrayBooster = nil
        lastFiredBoosterWasFree = false
        if let booster = equippedBooster {
            equippedBooster = nil
            switch booster {
            case .beam:
                if freeBeamReady {
                    freeBeamReady = false
                    popStreakCharge = 0
                    lastFiredBoosterWasFree = true
                } else if comboCharge >= beamChargeThreshold {
                    comboCharge = 0
                    lastFiredBoosterWasFree = true
                } else {
                    lastFiredTrayBooster = .beam
                    lastFiredBoosterWasFree = false
                }
                activeBeamShot = ActiveBeamShot(kind: .beam, angleRadians: aimAngleRadians)
                activeProjectile = nil
            case .superBeam:
                superBeamAvailable = false
                lastFiredBoosterWasFree = true
                activeBeamShot = ActiveBeamShot(kind: .superBeam, angleRadians: aimAngleRadians)
                activeProjectile = nil
            case .bomb:
                if freeBombReady {
                    freeBombReady = false
                    dropBombCharge = 0
                    lastFiredBoosterWasFree = true
                } else {
                    lastFiredTrayBooster = .bomb
                }
                activeProjectile = ActiveProjectile(
                    position: worldLauncherOrigin,
                    velocity: Ballistics.velocity(forAngleRadians: aimAngleRadians),
                    kind: .bomb
                )
            case .rainbow:
                lastFiredTrayBooster = .rainbow
                activeProjectile = ActiveProjectile(
                    position: worldLauncherOrigin,
                    velocity: Ballistics.velocity(forAngleRadians: aimAngleRadians),
                    kind: .rainbow
                )
            case .rowLightning:
                lastFiredTrayBooster = .rowLightning
                activeProjectile = ActiveProjectile(
                    position: worldLauncherOrigin,
                    velocity: Ballistics.velocity(forAngleRadians: aimAngleRadians),
                    kind: .lightning
                )
            }
            status = .firing
            shotsFired += 1
            switch mode {
            case .puzzle, .daily:
                remainingShots = max(0, remainingShots - 1)
            case .endless:
                break
            }
            return true
        }
        let velocity = Ballistics.velocity(forAngleRadians: aimAngleRadians)
        activeProjectile = ActiveProjectile(
            position: worldLauncherOrigin,
            velocity: velocity,
            kind: currentBubble
        )
        status = .firing
        shotsFired += 1
        switch mode {
        case .puzzle, .daily:
            remainingShots = max(0, remainingShots - 1)
        case .endless:
            break
        }
        return true
    }

    /// Advances the active shot by `dt` seconds. Returns a `ShotResolution` on the frame
    /// the projectile settles (or Beam/Fireball finishes), or `nil` while still in flight / idle.
    @discardableResult
    public mutating func step(dt: Double) -> ShotResolution? {
        guard status == .firing else { return nil }

        if let beamShot = activeBeamShot {
            activeBeamShot = nil
            let resolution = settleBeam(kind: beamShot.kind, angleRadians: beamShot.angleRadians)
            lastResolution = resolution
            return resolution
        }

        guard var projectile = activeProjectile else { return nil }

        if projectile.kind == .fireball {
            let (hitCoords, reachedCeiling) = Ballistics.stepFireball(
                &projectile,
                grid: grid,
                dt: dt,
                cameraTopRow: cameraTopRow
            )
            var newlyPierced: [BubblePlacement] = []
            for coord in hitCoords {
                if let kind = grid.remove(at: coord) {
                    let placement = BubblePlacement(coord: coord, kind: kind, position: grid.center(for: coord))
                    projectile.piercedPlacements.append(placement)
                    newlyPierced.append(placement)
                }
            }
            projectile.newlyPiercedThisStep = newlyPierced
            if !reachedCeiling {
                activeProjectile = projectile
                return nil
            }
            activeProjectile = nil
            let resolution = settleFireball(projectile: projectile)
            lastResolution = resolution
            return resolution
        }

        let collided = Ballistics.stepProjectile(
            &projectile,
            grid: grid,
            dt: dt,
            cameraTopRow: cameraTopRow
        )
        if !collided {
            activeProjectile = projectile
            return nil
        }

        activeProjectile = nil
        let resolution = settle(projectile: projectile)
        lastResolution = resolution
        return resolution
    }

    private mutating func settleBeam(kind booster: BoosterKind, angleRadians: Double) -> ShotResolution {
        let hitRadius = (booster == .superBeam) ? Ballistics.superBeamHitRadius : Ballistics.beamHitRadius
        let origin = worldLauncherOrigin
        let trace = Ballistics.computeBeamTrace(
            grid: grid,
            origin: origin,
            angleRadians: angleRadians,
            hitRadius: hitRadius,
            cameraTopRow: cameraTopRow
        )

        var poppedPlacements: [BubblePlacement] = []
        var initialHitCoords = Set<HexCoord>()
        for coord in trace.hitCoords {
            if let kind = grid.remove(at: coord) {
                poppedPlacements.append(BubblePlacement(coord: coord, kind: kind, position: grid.center(for: coord)))
                initialHitCoords.insert(coord)
            }
        }

        var lightningRows = Set<Int>()
        var lightningQueue: [HexCoord] = poppedPlacements.filter { $0.kind == .lightning }.map(\.coord)
        var visitedLightning = Set(lightningQueue)
        var bombQueue: [HexCoord] = poppedPlacements.filter { $0.kind == .bomb }.map(\.coord)
        var visitedBombs = Set(bombQueue)
        var paintTriggers: [(HexCoord, BubbleColor)] = poppedPlacements.compactMap {
            if case let .paint(c) = $0.kind { return ($0.coord, c) }
            return nil
        }
        var destroyedWood: [BubblePlacement] = poppedPlacements.compactMap {
            if case .wood = $0.kind { return $0 }
            return nil
        }
        var dissipatedClouds: [BubblePlacement] = poppedPlacements.filter { $0.kind == .cloud }
        for adj in grid.adjacentLightningCoords(around: initialHitCoords) {
            if visitedLightning.insert(adj).inserted {
                lightningQueue.append(adj)
            }
        }
        for adj in grid.adjacentBombCoords(around: initialHitCoords) {
            if visitedBombs.insert(adj).inserted {
                bombQueue.append(adj)
            }
        }
        while !lightningQueue.isEmpty || !bombQueue.isEmpty {
            while !bombQueue.isEmpty {
                let bCoord = bombQueue.removeFirst()
                var blastedThisBomb = Set<HexCoord>()
                for blastCoord in grid.bombBlastCoords(around: bCoord, radius: 2).sorted() {
                    if let kind = grid.remove(at: blastCoord) {
                        let p = BubblePlacement(coord: blastCoord, kind: kind, position: grid.center(for: blastCoord))
                        poppedPlacements.append(p)
                        blastedThisBomb.insert(blastCoord)
                        if kind == .lightning && visitedLightning.insert(blastCoord).inserted {
                            lightningQueue.append(blastCoord)
                        } else if kind == .bomb && visitedBombs.insert(blastCoord).inserted {
                            bombQueue.append(blastCoord)
                        } else if case let .paint(c) = kind {
                            paintTriggers.append((blastCoord, c))
                        } else if case .wood = kind {
                            destroyedWood.append(p)
                        } else if kind == .cloud {
                            dissipatedClouds.append(p)
                        }
                    }
                }
                for adj in grid.adjacentLightningCoords(around: blastedThisBomb) where visitedLightning.insert(adj).inserted {
                    lightningQueue.append(adj)
                }
                for adj in grid.adjacentBombCoords(around: blastedThisBomb) where visitedBombs.insert(adj).inserted {
                    bombQueue.append(adj)
                }
            }
            while !lightningQueue.isEmpty {
                let coord = lightningQueue.removeFirst()
                lightningRows.insert(coord.row)
                var clearedThisRow = Set<HexCoord>()
                for rowCoord in grid.lightningRowCoords(for: coord).sorted() {
                    if let kind = grid.remove(at: rowCoord) {
                        let p = BubblePlacement(coord: rowCoord, kind: kind, position: grid.center(for: rowCoord))
                        poppedPlacements.append(p)
                        clearedThisRow.insert(rowCoord)
                        if kind == .bomb && visitedBombs.insert(rowCoord).inserted {
                            bombQueue.append(rowCoord)
                        } else if case let .paint(c) = kind {
                            paintTriggers.append((rowCoord, c))
                        } else if case .wood = kind {
                            destroyedWood.append(p)
                        } else if kind == .cloud {
                            dissipatedClouds.append(p)
                        }
                    }
                }
                for adj in grid.adjacentLightningCoords(around: clearedThisRow) where visitedLightning.insert(adj).inserted {
                    lightningQueue.append(adj)
                }
                for adj in grid.adjacentBombCoords(around: clearedThisRow) where visitedBombs.insert(adj).inserted {
                    bombQueue.append(adj)
                }
            }
        }

        let poppedCoordSet = Set(poppedPlacements.map(\.coord))
        var paintSplashed: [BubblePlacement] = []
        for (pCoord, pColor) in paintTriggers {
            paintSplashed.append(contentsOf: grid.applyPaintSplash(from: pCoord, color: pColor))
        }
        let crackedCoords = grid.crackAdjacentIce(around: poppedCoordSet)
        let crackedPlacements = crackedCoords.compactMap { coord -> BubblePlacement? in
            guard let kind = grid.bubble(at: coord) else { return nil }
            return BubblePlacement(coord: coord, kind: kind, position: grid.center(for: coord))
        }

        let snapRow = minVisibleSnapRow
        let snapCol = min(grid.columnCount(forRow: snapRow) - 1, max(0, Int(trace.endpoint.x / HexGrid.bubbleDiameter)))
        return finalizeResolution(
            snapCoord: HexCoord(row: snapRow, col: snapCol),
            didSnap: false,
            snapKind: .fireball,
            snapPosition: trace.endpoint,
            bombDetonated: !visitedBombs.isEmpty,
            fireballPierced: false,
            beamKindFired: booster,
            beamOrigin: origin,
            beamEndpoint: trace.endpoint,
            bouncedDuringFlight: false,
            poppedPlacements: poppedPlacements,
            crackedPlacements: crackedPlacements,
            crackedWood: [],
            destroyedWood: destroyedWood,
            dissipatedClouds: dissipatedClouds,
            blackHoleSwallowed: false,
            blackHoleCoord: nil,
            paintSplashed: paintSplashed,
            shedDuo: [],
            lightningRows: lightningRows.sorted(),
            countTowardCharge: false
        )
    }

    private mutating func settleFireball(projectile: ActiveProjectile) -> ShotResolution {
        var poppedPlacements = projectile.piercedPlacements
        var lightningRows = Set<Int>()

        // Any Lightning bubbles pierced by or adjacent to Fireball also discharge their rows.
        var lightningQueue: [HexCoord] = poppedPlacements.filter { $0.kind == .lightning }.map(\.coord)
        var visitedLightning = Set(lightningQueue)
        let initialPiercedCoords = Set(poppedPlacements.map(\.coord))
        for adj in grid.adjacentLightningCoords(around: initialPiercedCoords) {
            if visitedLightning.insert(adj).inserted {
                lightningQueue.append(adj)
            }
        }
        while !lightningQueue.isEmpty {
            let coord = lightningQueue.removeFirst()
            lightningRows.insert(coord.row)
            var clearedThisRow = Set<HexCoord>()
            for rowCoord in grid.lightningRowCoords(for: coord).sorted() {
                if let kind = grid.remove(at: rowCoord) {
                    poppedPlacements.append(BubblePlacement(coord: rowCoord, kind: kind, position: grid.center(for: rowCoord)))
                    clearedThisRow.insert(rowCoord)
                }
            }
            for adj in grid.adjacentLightningCoords(around: clearedThisRow) {
                if visitedLightning.insert(adj).inserted {
                    lightningQueue.append(adj)
                }
            }
        }

        let poppedCoordSet = Set(poppedPlacements.map(\.coord))
        let crackedCoords = grid.crackAdjacentIce(around: poppedCoordSet)
        let crackedPlacements = crackedCoords.compactMap { coord -> BubblePlacement? in
            guard let kind = grid.bubble(at: coord) else { return nil }
            return BubblePlacement(coord: coord, kind: kind, position: grid.center(for: coord))
        }

        let snapRow = minVisibleSnapRow
        let snapCol = min(grid.columnCount(forRow: snapRow) - 1, max(0, Int(projectile.position.x / HexGrid.bubbleDiameter)))
        return finalizeResolution(
            snapCoord: HexCoord(row: snapRow, col: snapCol),
            didSnap: false,
            snapKind: .fireball,
            snapPosition: projectile.position,
            bombDetonated: false,
            fireballPierced: true,
            beamKindFired: nil,
            beamOrigin: nil,
            beamEndpoint: nil,
            bouncedDuringFlight: projectile.bouncedDuringFlight,
            poppedPlacements: poppedPlacements,
            crackedPlacements: crackedPlacements,
            crackedWood: [],
            destroyedWood: poppedPlacements.compactMap { if case .wood = $0.kind { return $0 }; return nil },
            dissipatedClouds: poppedPlacements.filter { $0.kind == .cloud },
            blackHoleSwallowed: false,
            blackHoleCoord: nil,
            paintSplashed: [],
            shedDuo: [],
            lightningRows: lightningRows.sorted(),
            countTowardCharge: false
        )
    }

    private mutating func settle(projectile: ActiveProjectile) -> ShotResolution {
        guard let snapCoord = grid.nearestEmptyCoord(to: projectile.position, minRow: 0) else {
            let fallbackCoord = HexCoord(
                row: 0,
                col: min(grid.columnCount(forRow: 0) - 1, max(0, Int(projectile.position.x / HexGrid.bubbleDiameter)))
            )
            return finalizeResolution(
                snapCoord: fallbackCoord,
                didSnap: false,
                snapKind: projectile.kind,
                snapPosition: projectile.position,
                bombDetonated: false,
                fireballPierced: false,
                beamKindFired: nil,
                beamOrigin: nil,
                beamEndpoint: nil,
                bouncedDuringFlight: projectile.bouncedDuringFlight,
                poppedPlacements: [],
                crackedPlacements: [],
                crackedWood: [],
                destroyedWood: [],
                dissipatedClouds: [],
                blackHoleSwallowed: false,
                blackHoleCoord: nil,
                paintSplashed: [],
                shedDuo: [],
                lightningRows: [],
                countTowardCharge: true
            )
        }
        let snapPosition = grid.center(for: snapCoord)
        let directNeighbors = grid.neighbors(of: snapCoord)
        grid.set(projectile.kind, at: snapCoord)

        var poppedPlacements: [BubblePlacement] = []
        var poppedCoords = Set<HexCoord>()
        var shedDuo: [BubblePlacement] = []
        var paintTriggers: [(HexCoord, BubbleColor)] = []
        var bombDetonated = false
        var lightningRows = Set<Int>()
        var lightningQueue: [HexCoord] = []
        var visitedLightning = Set<HexCoord>()
        var bombQueue: [HexCoord] = []
        var visitedBombs = Set<HexCoord>()
        var crackedWood: [BubblePlacement] = []
        var destroyedWood: [BubblePlacement] = []
        var dissipatedClouds: [BubblePlacement] = []

        if projectile.kind == .bomb {
            bombDetonated = true
            visitedBombs.insert(snapCoord)
            bombQueue.append(snapCoord)
        } else if projectile.kind == .lightning {
            let targetRow = grid.lightningTargetRow(forSnap: snapCoord)
            if targetRow != snapCoord.row {
                grid.remove(at: snapCoord)
            }
            let targetAnchor = HexCoord(row: targetRow, col: 0)
            visitedLightning.insert(targetAnchor)
            lightningQueue.append(targetAnchor)
        } else {
            let matched = grid.matchingCluster(from: snapCoord).sorted()
            if !matched.isEmpty {
                for coord in matched {
                    if let kind = grid.remove(at: coord) {
                        let pos = grid.center(for: coord)
                        let placement = BubblePlacement(coord: coord, kind: kind, position: pos)
                        poppedPlacements.append(placement)
                        poppedCoords.insert(coord)
                        if case let .duo(_, inner) = kind {
                            // Matched duo sheds its outer shell into the inner color in place!
                            grid.set(.color(inner), at: coord)
                            shedDuo.append(BubblePlacement(coord: coord, kind: .color(inner), position: pos))
                        } else if case let .paint(c) = kind {
                            paintTriggers.append((coord, c))
                        }
                    }
                }
            } else {
                // Step 1: Active Black Hole swallows unmatched regular shots snapping adjacent to it.
                let activeHole = directNeighbors.sorted().first { neighbor in
                    if case let .blackHole(active, _) = grid.bubble(at: neighbor), active {
                        return true
                    }
                    return false
                }
                if let holeCoord = activeHole {
                    grid.remove(at: snapCoord)
                    return finalizeResolution(
                        snapCoord: snapCoord,
                        didSnap: false,
                        snapKind: projectile.kind,
                        snapPosition: snapPosition,
                        bombDetonated: false,
                        fireballPierced: false,
                        beamKindFired: nil,
                        beamOrigin: nil,
                        beamEndpoint: nil,
                        bouncedDuringFlight: projectile.bouncedDuringFlight,
                        poppedPlacements: [],
                        crackedPlacements: [],
                        crackedWood: [],
                        destroyedWood: [],
                        dissipatedClouds: [],
                        blackHoleSwallowed: true,
                        blackHoleCoord: holeCoord,
                        paintSplashed: [],
                        shedDuo: [],
                        lightningRows: [],
                        countTowardCharge: true
                    )
                }
            }
        }

        // Step 3a: Seed Board Bomb & Lightning queues from direct contact OR adjacent pops.
        let triggerSeeds: Set<HexCoord> = poppedCoords.isEmpty ? [snapCoord] : poppedCoords.union([snapCoord])
        for coord in grid.adjacentLightningCoords(around: triggerSeeds) {
            if visitedLightning.insert(coord).inserted {
                lightningQueue.append(coord)
            }
        }
        for coord in grid.adjacentBombCoords(around: triggerSeeds) {
            if visitedBombs.insert(coord).inserted {
                bombQueue.append(coord)
            }
        }

        // Drain alternating Bomb (2-ring) & Lightning (full row) chain queues.
        while !bombQueue.isEmpty || !lightningQueue.isEmpty {
            while !bombQueue.isEmpty {
                let bCoord = bombQueue.removeFirst()
                bombDetonated = true
                var blastedThisBomb = Set<HexCoord>()
                for blastCoord in grid.bombBlastCoords(around: bCoord, radius: 2).sorted() {
                    if let kind = grid.remove(at: blastCoord) {
                        let placement = BubblePlacement(coord: blastCoord, kind: kind, position: grid.center(for: blastCoord))
                        poppedPlacements.append(placement)
                        poppedCoords.insert(blastCoord)
                        blastedThisBomb.insert(blastCoord)
                        if kind == .lightning && visitedLightning.insert(blastCoord).inserted {
                            lightningQueue.append(blastCoord)
                        } else if kind == .bomb && visitedBombs.insert(blastCoord).inserted {
                            bombQueue.append(blastCoord)
                        } else if case let .paint(c) = kind {
                            paintTriggers.append((blastCoord, c))
                        } else if case .wood = kind {
                            destroyedWood.append(placement)
                        } else if kind == .cloud {
                            dissipatedClouds.append(placement)
                        }
                    }
                }
                for adj in grid.adjacentLightningCoords(around: blastedThisBomb) where visitedLightning.insert(adj).inserted {
                    lightningQueue.append(adj)
                }
                for adj in grid.adjacentBombCoords(around: blastedThisBomb) where visitedBombs.insert(adj).inserted {
                    bombQueue.append(adj)
                }
            }

            while !lightningQueue.isEmpty {
                let lCoord = lightningQueue.removeFirst()
                lightningRows.insert(lCoord.row)
                var clearedThisRow = Set<HexCoord>()
                for rowCoord in grid.lightningRowCoords(for: lCoord).sorted() {
                    if let kind = grid.remove(at: rowCoord) {
                        let placement = BubblePlacement(coord: rowCoord, kind: kind, position: grid.center(for: rowCoord))
                        poppedPlacements.append(placement)
                        poppedCoords.insert(rowCoord)
                        clearedThisRow.insert(rowCoord)
                        if kind == .bomb && visitedBombs.insert(rowCoord).inserted {
                            bombQueue.append(rowCoord)
                        } else if case let .paint(c) = kind {
                            paintTriggers.append((rowCoord, c))
                        } else if case .wood = kind {
                            destroyedWood.append(placement)
                        } else if kind == .cloud {
                            dissipatedClouds.append(placement)
                        }
                    }
                }
                for adj in grid.adjacentLightningCoords(around: clearedThisRow) where visitedLightning.insert(adj).inserted {
                    lightningQueue.append(adj)
                }
                for adj in grid.adjacentBombCoords(around: clearedThisRow) where visitedBombs.insert(adj).inserted {
                    bombQueue.append(adj)
                }
            }
        }

        // Step 3b: Dissipate .cloud anchors touched directly or adjacent to pops.
        for cCoord in grid.adjacentCloudCoords(around: triggerSeeds) {
            if let kind = grid.remove(at: cCoord) {
                dissipatedClouds.append(BubblePlacement(coord: cCoord, kind: kind, position: grid.center(for: cCoord)))
            }
        }

        // Step 3c: Damage .wood touched directly by the shot OR adjacent to popped cells (once per wood block per shot).
        var woodTargets = Set<HexCoord>()
        for n in directNeighbors {
            if case .wood = grid.bubble(at: n) { woodTargets.insert(n) }
        }
        if !poppedCoords.isEmpty {
            for coord in grid.adjacentCoords(around: poppedCoords, matching: { if case .wood = $0 { return true }; return false }) {
                woodTargets.insert(coord)
            }
        }
        if !woodTargets.isEmpty {
            let woodResult = grid.damageWood(at: woodTargets)
            crackedWood.append(contentsOf: woodResult.cracked)
            destroyedWood.append(contentsOf: woodResult.destroyed)
        }

        // Step 3d: Apply Paint splashes from popped Paint bubbles (preserving freshly shed Duo inner colors).
        let shedDuoCoords = Set(shedDuo.map(\.coord))
        var paintSplashed: [BubblePlacement] = []
        for (pCoord, pColor) in paintTriggers {
            for placement in grid.applyPaintSplash(from: pCoord, color: pColor) {
                if shedDuoCoords.contains(placement.coord) {
                    if let orig = shedDuo.first(where: { $0.coord == placement.coord }) {
                        grid.set(orig.kind, at: orig.coord)
                    }
                } else {
                    paintSplashed.append(placement)
                }
            }
        }

        // Step 3e: Crack adjacent Ice bubbles when anything popped.
        var crackedPlacements: [BubblePlacement] = []
        if !poppedCoords.isEmpty {
            let crackedCoords = grid.crackAdjacentIce(around: poppedCoords)
            crackedPlacements = crackedCoords.compactMap { coord in
                guard let kind = grid.bubble(at: coord) else { return nil }
                return BubblePlacement(coord: coord, kind: kind, position: grid.center(for: coord))
            }
        }

        return finalizeResolution(
            snapCoord: snapCoord,
            didSnap: true,
            snapKind: projectile.kind,
            snapPosition: snapPosition,
            bombDetonated: bombDetonated,
            fireballPierced: false,
            beamKindFired: nil,
            beamOrigin: nil,
            beamEndpoint: nil,
            bouncedDuringFlight: projectile.bouncedDuringFlight,
            poppedPlacements: poppedPlacements,
            crackedPlacements: crackedPlacements,
            crackedWood: crackedWood,
            destroyedWood: destroyedWood,
            dissipatedClouds: dissipatedClouds,
            blackHoleSwallowed: false,
            blackHoleCoord: nil,
            paintSplashed: paintSplashed,
            shedDuo: shedDuo,
            lightningRows: lightningRows.sorted(),
            countTowardCharge: true
        )
    }

    private mutating func finalizeResolution(
        snapCoord: HexCoord,
        didSnap: Bool,
        snapKind: BubbleKind,
        snapPosition: Point2D,
        bombDetonated: Bool,
        fireballPierced: Bool,
        beamKindFired: BoosterKind?,
        beamOrigin: Point2D?,
        beamEndpoint: Point2D?,
        bouncedDuringFlight: Bool,
        poppedPlacements: [BubblePlacement],
        crackedPlacements: [BubblePlacement],
        crackedWood: [BubblePlacement],
        destroyedWood: [BubblePlacement],
        dissipatedClouds: [BubblePlacement],
        blackHoleSwallowed: Bool,
        blackHoleCoord: HexCoord?,
        paintSplashed: [BubblePlacement],
        shedDuo: [BubblePlacement],
        lightningRows: [Int],
        countTowardCharge: Bool
    ) -> ShotResolution {
        var droppedPlacements: [BubblePlacement] = []
        var bucketHits: [Int] = []
        var bucketBonus = 0

        if !poppedPlacements.isEmpty || !dissipatedClouds.isEmpty || !destroyedWood.isEmpty {
            let floating = grid.floatingCoords().sorted()
            for coord in floating {
                if let kind = grid.remove(at: coord) {
                    let pos = grid.center(for: coord)
                    droppedPlacements.append(BubblePlacement(coord: coord, kind: kind, position: pos))
                    let bIndex = HexGrid.bucketIndex(forX: pos.x)
                    bucketHits.append(bIndex)
                    let baseBucket = HexGrid.bucketValues[bIndex]
                    if bIndex == 2 && companionTrait == .wideCenterBucket {
                        bucketBonus += Int((Double(baseBucket) * 1.25).rounded())
                    } else {
                        bucketBonus += baseBucket
                    }
                }
            }
        }

        let didPop = !poppedPlacements.isEmpty
        if didPop {
            comboCount += 1
        } else {
            comboCount = 0
        }
        if countTowardCharge {
            let clearedBubbles = poppedPlacements.count + droppedPlacements.count
            if clearedBubbles > 0 {
                comboCharge = min(beamChargeThreshold, comboCharge + clearedBubbles)
            }
            if !droppedPlacements.isEmpty {
                dropBombCharge = min(dropBombThreshold, dropBombCharge + droppedPlacements.count)
                if dropBombCharge >= dropBombThreshold {
                    freeBombReady = true
                }
            }
            if didPop {
                popStreakCharge = min(beamStreakThreshold, popStreakCharge + 1)
                if popStreakCharge >= beamStreakThreshold {
                    freeBeamReady = true
                }
            } else if !freeBeamReady {
                popStreakCharge = 0
            }
        }

        let multiplier = Self.comboMultiplier(forCombo: max(1, comboCount))
        let basePopScore = Int((Double(poppedPlacements.count * 10) * multiplier).rounded())
        let bankShotMatch = bouncedDuringFlight && didPop
        let bankRate = (companionTrait == .bankShotMastery) ? 0.75 : 0.50
        let bankShotBonus = bankShotMatch ? Int((Double(basePopScore) * bankRate).rounded()) : 0
        if bankShotMatch {
            bankShotCount += 1
        }
        let rawDropBonus = Self.dropBonus(forDroppedCount: droppedPlacements.count)
        let dropBonus = (companionTrait == .avalancheBonus && rawDropBonus > 0)
            ? Int((Double(rawDropBonus) * 1.15).rounded())
            : rawDropBonus
        let scoreAwarded = basePopScore + bankShotBonus + dropBonus + bucketBonus

        score += scoreAwarded
        poppedCount += poppedPlacements.count
        droppedCount += droppedPlacements.count

        // Record pre-ceiling-drop visual Y for each zapped lightning row so beam aligns with pops.
        let preDropCeilingOffset = grid.ceilingDropOffset
        let lightningVisualYs = lightningRows.map {
            Double($0 + preDropCeilingOffset) * HexGrid.rowHeight + HexGrid.bubbleRadius
        }

        // Permanently mark any popped or dropped lantern targets as freed (never resurrected by later snaps).
        if !remainingLanternCoords.isEmpty {
            for placement in poppedPlacements {
                remainingLanternCoords.remove(placement.coord)
            }
            for placement in droppedPlacements {
                remainingLanternCoords.remove(placement.coord)
            }
        }

        // Step 4: Apply +N / -N move modifiers (popped +/- applies; dropped + applies; dropped - is SAFE).
        var movesDelta = 0
        for p in poppedPlacements {
            if case let .plusMoves(_, n) = p.kind {
                movesDelta += n
            } else if case let .minusMoves(_, n) = p.kind {
                movesDelta -= n
            }
        }
        for d in droppedPlacements {
            if case let .plusMoves(_, n) = d.kind {
                movesDelta += n
            }
        }
        if movesDelta != 0 {
            switch mode {
            case .puzzle, .daily:
                remainingShots = max(0, remainingShots + movesDelta)
            case .endless:
                break
            }
        }

        // Step 6: Advance all turn-end toggles (Chameleon colors, Ghost phase, Switching Black Holes).
        grid.advanceTurnToggles()

        var ceilingDropped = false
        var endlessRowPushed = false
        var remainingShotBonus = 0
        var finaleShotCount = 0
        var finaleBucketHits: [Int] = []

        let objectiveCleared: Bool
        switch mode {
        case .puzzle, .daily:
            switch stageObjective {
            case .rescueLanterns:
                objectiveCleared = remainingLanternCoords.isEmpty || grid.cells.isEmpty
            case .clearTopRow:
                objectiveCleared = !grid.cells.keys.contains(where: { $0.row == 0 }) || grid.cells.isEmpty
            case .clearAll, .shotLimit:
                objectiveCleared = grid.cells.isEmpty
            }
        case .endless:
            objectiveCleared = grid.cells.isEmpty
        }

        if objectiveCleared {
            switch mode {
            case .puzzle, .daily:
                finaleShotCount = max(0, remainingShots)
                var finaleBasketSum = 0
                for _ in 0..<finaleShotCount {
                    let bIdx = rng.nextInt(upperBound: HexGrid.bucketCount)
                    finaleBucketHits.append(bIdx)
                    let baseBucket = HexGrid.bucketValues[bIdx]
                    if bIdx == 2 && companionTrait == .wideCenterBucket {
                        finaleBasketSum += Int((Double(baseBucket) * 1.25).rounded())
                    } else {
                        finaleBasketSum += baseBucket
                    }
                }
                remainingShotBonus = finaleShotCount * 500 + finaleBasketSum
                score += remainingShotBonus
                remainingShots = 0
                updateCameraAfterShot()
                status = .won
            case .endless:
                score += 1000
                for _ in 0..<3 {
                    grid.pushTopRow(generateEndlessRow())
                    endlessRowsPushed += 1
                }
                endlessRowPushed = true
                missesUntilRowPush = Self.endlessMissesPerRowPush
                updateCameraAfterShot()
                status = .ready
            }
        } else {
            var outOfShots = false
            switch mode {
            case .puzzle, .daily:
                if remainingShots <= 0 {
                    outOfShots = true
                }
                if let interval = stageDefinition?.ceilingDropInterval {
                    shotsUntilCeilingDrop -= 1
                    if shotsUntilCeilingDrop <= 0 {
                        grid.ceilingDropOffset += 1
                        ceilingDropped = true
                        shotsUntilCeilingDrop = interval
                    }
                }
            case .endless:
                if !didPop {
                    missesUntilRowPush -= 1
                    if missesUntilRowPush <= 0 {
                        grid.pushTopRow(generateEndlessRow())
                        endlessRowsPushed += 1
                        endlessRowPushed = true
                        missesUntilRowPush = Self.endlessMissesPerRowPush
                    }
                } else {
                    missesUntilRowPush = Self.endlessMissesPerRowPush
                }
            }

            updateCameraAfterShot()

            let snapOverflow = !didSnap && !fireballPierced && beamKindFired == nil && !blackHoleSwallowed
            if outOfShots || snapOverflow || hasReachedDangerLine {
                status = .lost
            } else {
                status = .ready
            }
        }

        if status == .ready {
            if beamKindFired != nil || lastFiredTrayBooster != nil || lastFiredBoosterWasFree {
                validateQueueColors()
            } else {
                advanceQueue()
            }
        }

        return ShotResolution(
            snappedCoord: snapCoord,
            didSnap: didSnap,
            snappedKind: snapKind,
            snappedPosition: snapPosition,
            bombDetonated: bombDetonated,
            fireballPierced: fireballPierced,
            beamKindFired: beamKindFired,
            beamOrigin: beamOrigin,
            beamEndpoint: beamEndpoint,
            popped: poppedPlacements,
            dropped: droppedPlacements,
            crackedIce: crackedPlacements,
            crackedWood: crackedWood,
            destroyedWood: destroyedWood,
            dissipatedClouds: dissipatedClouds,
            blackHoleSwallowed: blackHoleSwallowed,
            blackHoleCoord: blackHoleCoord,
            paintSplashed: paintSplashed,
            shedDuo: shedDuo,
            movesDelta: movesDelta,
            lightningRows: lightningRows,
            lightningVisualYs: lightningVisualYs,
            bucketHits: bucketHits,
            scoreAwarded: scoreAwarded,
            dropBonus: dropBonus,
            bucketBonus: bucketBonus,
            bankShotMatch: bankShotMatch,
            bankShotBonus: bankShotBonus,
            comboCount: comboCount,
            ceilingDropped: ceilingDropped,
            endlessRowPushed: endlessRowPushed,
            remainingShotBonus: remainingShotBonus,
            finaleShotCount: finaleShotCount,
            finaleBucketHits: finaleBucketHits,
            statusAfterShot: status
        )
    }

    private mutating func updateCameraAfterShot() {
        guard let lowest = grid.lowestVisualRow() else {
            cameraTopRow = 0.0
            return
        }
        let desiredTop = Double(max(0, lowest - HexGrid.targetBottomVisibleRow))
        if desiredTop < cameraTopRow {
            cameraTopRow = desiredTop
        }
    }

    private mutating func validateQueueColors() {
        let pool = activeColorPool()
        if case let .color(color) = currentBubble, !pool.isEmpty, !pool.contains(color) {
            currentBubble = .color(pool[rng.nextInt(upperBound: pool.count)])
        }
        if case let .color(color) = nextBubble, !pool.isEmpty, !pool.contains(color) {
            nextBubble = .color(pool[rng.nextInt(upperBound: pool.count)])
        }
        if case let .color(color)? = upcomingBubble, !pool.isEmpty, !pool.contains(color) {
            upcomingBubble = .color(pool[rng.nextInt(upperBound: pool.count)])
        }
    }

    private mutating func advanceQueue() {
        let pool = activeColorPool()
        currentBubble = nextBubble
        if case let .color(color) = currentBubble, !pool.isEmpty, !pool.contains(color) {
            currentBubble = .color(pool[rng.nextInt(upperBound: pool.count)])
        }

        let specialsAllowed: Bool
        switch mode {
        case .puzzle, .daily:
            specialsAllowed = stageDefinition?.allowSpecials ?? false
        case .endless:
            specialsAllowed = true
        }
        if let queued = upcomingBubble {
            nextBubble = queued
            if case let .color(color) = nextBubble, !pool.isEmpty, !pool.contains(color) {
                nextBubble = .color(pool[rng.nextInt(upperBound: pool.count)])
            }
        } else {
            nextBubble = drawNextBubble(allowSpecial: specialsAllowed)
        }
        upcomingBubble = drawNextBubble(allowSpecial: specialsAllowed)
    }

    private mutating func drawNextBubble(allowSpecial: Bool) -> BubbleKind {
        let prob: Double
        switch mode {
        case .puzzle, .daily:
            prob = allowSpecial ? (stageDefinition?.specialProbability ?? 0.0) : 0.0
        case .endless:
            prob = allowSpecial ? Self.endlessSpecialProbability : 0.0
        }

        if prob > 0 {
            let roll = Double(rng.nextInt(upperBound: 10_000)) / 10_000.0
            if roll < prob {
                return rng.nextInt(upperBound: 2) == 0 ? .rainbow : .bomb
            }
        }

        let candidates = activeColorPool()
        let color = candidates[rng.nextInt(upperBound: candidates.count)]
        return .color(color)
    }

    private func activeColorPool() -> [BubbleColor] {
        let visible = grid.visibleColors(cameraTopRow: cameraTopRow)
        if !visible.isEmpty {
            return visible
        }
        let remaining = grid.remainingColors()
        if !remaining.isEmpty {
            return remaining
        }
        if let palette = stageDefinition?.palette, !palette.isEmpty {
            return palette
        }
        return BubbleColor.allCases
    }

    private mutating func generateEndlessRow() -> [BubbleKind] {
        let activePalette: [BubbleColor] = endlessRowsPushed >= 4
            ? BubbleColor.allCases
            : [.red, .blue, .green, .yellow, .purple]
        let nextParity = grid.parityOffset ^ 1
        let colCount = (nextParity == 1) ? HexGrid.oddRowColumns : HexGrid.evenRowColumns
        var row: [BubbleKind] = []
        row.reserveCapacity(colCount)
        var previous: BubbleColor?

        for _ in 0..<colCount {
            let color: BubbleColor
            if let prev = previous, rng.nextInt(upperBound: 100) < 32 {
                color = prev
            } else {
                color = activePalette[rng.nextInt(upperBound: activePalette.count)]
            }
            row.append(.color(color))
            previous = color
        }
        return row
    }

    /// Projected score-based star rating for the live HUD liquid star bar.
    public func projectedStarsForPuzzle() -> Int {
        guard let stage = stageDefinition, stage.starThresholds.count == 3 else { return 0 }
        if score >= stage.starThresholds[2] {
            return 3
        } else if score >= stage.starThresholds[1] {
            return 2
        } else if score >= stage.starThresholds[0] {
            return 1
        }
        return 0
    }

    public func starsForCurrentPuzzle() -> Int {
        guard status == .won else { return 0 }
        return max(1, projectedStarsForPuzzle())
    }

    public static func dropBonus(forDroppedCount count: Int) -> Int {
        guard count > 0 else { return 0 }
        let shift = min(count - 1, 10)
        return 20 * (1 << shift)
    }

    public static func comboMultiplier(forCombo combo: Int) -> Double {
        let clamped = max(1, combo)
        return 1.0 + Double(min(clamped - 1, 5)) * 0.5
    }
}
