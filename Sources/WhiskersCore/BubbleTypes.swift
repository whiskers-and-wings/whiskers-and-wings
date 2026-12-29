import Foundation

public enum BubbleColor: Int, CaseIterable, Codable, Hashable, Sendable {
    case red = 0
    case blue = 1
    case green = 2
    case yellow = 3
    case purple = 4
    case orange = 5

    public var displayName: String {
        switch self {
        case .red: return "Ruby"
        case .blue: return "Sapphire"
        case .green: return "Emerald"
        case .yellow: return "Amber"
        case .purple: return "Amethyst"
        case .orange: return "Coral"
        }
    }
}

public enum BoosterKind: String, CaseIterable, Codable, Hashable, Sendable {
    case bomb
    case rainbow
    case rowLightning
    case beam
    case superBeam

    public var displayName: String {
        switch self {
        case .bomb: return "Bomb"
        case .rainbow: return "Rainbow"
        case .rowLightning: return "Row Lightning"
        case .beam: return "Beam"
        case .superBeam: return "Super Beam"
        }
    }
}

public enum TrayBoosterKind: String, CaseIterable, Codable, Hashable, Sendable {
    case bomb
    case rainbow
    case rowLightning
    case beam

    public var displayName: String {
        switch self {
        case .bomb: return "Bomb"
        case .rainbow: return "Rainbow"
        case .rowLightning: return "Lightning"
        case .beam: return "Beam"
        }
    }

    public var boosterKind: BoosterKind {
        switch self {
        case .bomb: return .bomb
        case .rainbow: return .rainbow
        case .rowLightning: return .rowLightning
        case .beam: return .beam
        }
    }
}

public struct BoosterInventory: Equatable, Codable, Sendable {
    public var bomb: Int
    public var rainbow: Int
    public var rowLightning: Int
    public var beam: Int

    public init(bomb: Int = 3, rainbow: Int = 3, rowLightning: Int = 3, beam: Int = 3) {
        self.bomb = max(0, bomb)
        self.rainbow = max(0, rainbow)
        self.rowLightning = max(0, rowLightning)
        self.beam = max(0, beam)
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.bomb = max(0, (try? c.decodeIfPresent(Int.self, forKey: .bomb)) ?? 3)
        self.rainbow = max(0, (try? c.decodeIfPresent(Int.self, forKey: .rainbow)) ?? 3)
        self.rowLightning = max(0, (try? c.decodeIfPresent(Int.self, forKey: .rowLightning)) ?? 3)
        self.beam = max(0, (try? c.decodeIfPresent(Int.self, forKey: .beam)) ?? 3)
    }

    public func count(for kind: TrayBoosterKind) -> Int {
        switch kind {
        case .bomb: return bomb
        case .rainbow: return rainbow
        case .rowLightning: return rowLightning
        case .beam: return beam
        }
    }

    public mutating func add(_ count: Int, for kind: TrayBoosterKind) {
        guard count > 0 else { return }
        switch kind {
        case .bomb: bomb += count
        case .rainbow: rainbow += count
        case .rowLightning: rowLightning += count
        case .beam: beam += count
        }
    }

    public mutating func consume(_ kind: TrayBoosterKind) -> Bool {
        switch kind {
        case .bomb:
            guard bomb > 0 else { return false }
            bomb -= 1
            return true
        case .rainbow:
            guard rainbow > 0 else { return false }
            rainbow -= 1
            return true
        case .rowLightning:
            guard rowLightning > 0 else { return false }
            rowLightning -= 1
            return true
        case .beam:
            guard beam > 0 else { return false }
            beam -= 1
            return true
        }
    }
}

public enum BoosterGrantReason: String, Codable, Hashable, Sendable {
    case threeStarClear
    case dailyClear
    case companionDiversity
    case chapterMilestone
    case retryAssist
    case miniGameReward
}

public struct BoosterGrantEvent: Equatable, Hashable, Codable, Sendable {
    public let kind: TrayBoosterKind
    public let count: Int
    public let reason: BoosterGrantReason

    public init(kind: TrayBoosterKind, count: Int = 1, reason: BoosterGrantReason) {
        self.kind = kind
        self.count = max(1, count)
        self.reason = reason
    }
}

public struct RetryAssistOffer: Equatable, Hashable, Sendable {
    public let stageId: Int
    public let bonusShots: Int
    public let freeBooster: TrayBoosterKind?

    public init(stageId: Int, bonusShots: Int, freeBooster: TrayBoosterKind?) {
        self.stageId = stageId
        self.bonusShots = max(0, bonusShots)
        self.freeBooster = freeBooster
    }
}

public enum BubbleKind: Equatable, Hashable, Codable, Sendable {
    case color(BubbleColor)
    case stone
    case rainbow
    case bomb
    case ice(BubbleColor)
    case lightning
    case chameleon(BubbleColor, BubbleColor)
    case fireball
    case wood(hits: Int)
    case cloud
    case blackHole(active: Bool, switches: Bool)
    case ghost(color: BubbleColor, solid: Bool)
    case duo(outer: BubbleColor, inner: BubbleColor)
    case paint(BubbleColor)
    case plusMoves(BubbleColor, Int)
    case minusMoves(BubbleColor, Int)

    /// Active matchable color for regular, chameleon, solid ghost, duo outer shell, paint, and move-modifier bubbles.
    /// Frozen `.ice`, faded `.ghost`, `.stone`, `.wood`, `.cloud`, and `.blackHole` return `nil`.
    public var bubbleColor: BubbleColor? {
        switch self {
        case let .color(c): return c
        case let .chameleon(active, _): return active
        case let .ghost(c, solid): return solid ? c : nil
        case let .duo(outer, _): return outer
        case let .paint(c): return c
        case let .plusMoves(c, _): return c
        case let .minusMoves(c, _): return c
        case .stone, .rainbow, .bomb, .ice, .lightning, .fireball, .wood, .cloud, .blackHole:
            return nil
        }
    }

    public var accessibilityName: String {
        switch self {
        case let .color(c): return c.displayName
        case .stone: return "Stone"
        case .rainbow: return "Rainbow"
        case .bomb: return "Bomb"
        case let .ice(c): return "Frosted \(c.displayName)"
        case .lightning: return "Lightning"
        case let .chameleon(a, b): return "Chameleon \(a.displayName) and \(b.displayName)"
        case .fireball: return "Fireball"
        case let .wood(hits): return hits >= 2 ? "Wood block, 2 hits left" : "Cracked wood block, 1 hit left"
        case .cloud: return "Cloud anchor"
        case let .blackHole(active, switches):
            if switches {
                return active ? "Switching black hole, active" : "Switching black hole, dormant"
            }
            return active ? "Black hole" : "Dormant black hole"
        case let .ghost(c, solid):
            return solid ? "Ghost \(c.displayName), solid" : "Ghost \(c.displayName), faded"
        case let .duo(outer, inner):
            return "Duo \(outer.displayName) over \(inner.displayName)"
        case let .paint(c):
            return "Paint \(c.displayName)"
        case let .plusMoves(c, n):
            return "Plus \(n) shots \(c.displayName)"
        case let .minusMoves(c, n):
            return "Minus \(n) shots \(c.displayName)"
        }
    }
}

public struct HexCoord: Hashable, Codable, Sendable, Comparable {
    public var row: Int
    public var col: Int

    public init(row: Int, col: Int) {
        self.row = row
        self.col = col
    }

    public static func < (lhs: HexCoord, rhs: HexCoord) -> Bool {
        if lhs.row != rhs.row { return lhs.row < rhs.row }
        return lhs.col < rhs.col
    }
}

public struct Point2D: Equatable, Hashable, Codable, Sendable {
    public var x: Double
    public var y: Double

    public init(x: Double, y: Double) {
        self.x = x
        self.y = y
    }

    public func distanceSquared(to other: Point2D) -> Double {
        let dx = x - other.x
        let dy = y - other.y
        return dx * dx + dy * dy
    }
}

public struct Vector2D: Equatable, Hashable, Codable, Sendable {
    public var dx: Double
    public var dy: Double

    public init(dx: Double, dy: Double) {
        self.dx = dx
        self.dy = dy
    }
}

public struct BubblePlacement: Equatable, Hashable, Codable, Sendable {
    public let coord: HexCoord
    public let kind: BubbleKind
    public let position: Point2D

    public init(coord: HexCoord, kind: BubbleKind, position: Point2D) {
        self.coord = coord
        self.kind = kind
        self.position = position
    }
}

public enum GameMode: Equatable, Hashable, Codable, Sendable {
    case puzzle(stageId: Int)
    case endless(seed: UInt64)
    case daily(dateKey: String, seed: UInt64)
}

public enum GameStatus: Equatable, Hashable, Codable, Sendable {
    case ready
    case firing
    case won
    case lost
}

public enum WorldTheme: Int, CaseIterable, Codable, Hashable, Sendable {
    case redPandaGrove = 0
    case sunlitCatLoft = 1
    case songbirdCanopy = 2

    public var title: String {
        switch self {
        case .redPandaGrove: return "Red Panda Grove"
        case .sunlitCatLoft: return "Sunlit Cat Loft"
        case .songbirdCanopy: return "Songbird Canopy"
        }
    }

    public var subtitle: String {
        switch self {
        case .redPandaGrove: return "Misty bamboo arcs, bank shots & cozy drops with Rusty"
        case .sunlitCatLoft: return "Sunbeams, frost, lightning & playful pounces with Mochi"
        case .songbirdCanopy: return "Blossom corridors, chameleon shifts & song with Pip"
        }
    }

    public var animalGroupName: String {
        switch self {
        case .redPandaGrove: return "Red Pandas"
        case .sunlitCatLoft: return "Cats"
        case .songbirdCanopy: return "Birds"
        }
    }

    public var animalSingularName: String {
        switch self {
        case .redPandaGrove: return "Red Panda"
        case .sunlitCatLoft: return "Cat"
        case .songbirdCanopy: return "Bird"
        }
    }

    public var companionName: String {
        switch self {
        case .redPandaGrove: return "Rusty"
        case .sunlitCatLoft: return "Mochi"
        case .songbirdCanopy: return "Pip"
        }
    }

    public var companionSpecies: String {
        switch self {
        case .redPandaGrove: return "Red Panda"
        case .sunlitCatLoft: return "House Cat"
        case .songbirdCanopy: return "Songbird"
        }
    }

    public var companionAssetName: String {
        switch self {
        case .redPandaGrove: return "companion-rusty"
        case .sunlitCatLoft: return "companion-mochi"
        case .songbirdCanopy: return "companion-pip"
        }
    }

    public var backdropAssetName: String {
        switch self {
        case .redPandaGrove: return "backdrop-red-panda-grove"
        case .sunlitCatLoft: return "backdrop-sunlit-cat-loft"
        case .songbirdCanopy: return "backdrop-songbird-canopy"
        }
    }

    public var stageRange: ClosedRange<Int> {
        let start = rawValue * 10 + 1
        return start...(start + 9)
    }
}

public enum CompanionMood: Equatable, Hashable, Sendable {
    case idle
    case aiming
    case swap
    case celebrate
    case danger
    case victory
}

public enum StageObjective: Equatable, Hashable, Codable, Sendable {
    case clearAll
    case rescueLanterns(coords: Set<HexCoord>)
    case shotLimit(maxShots: Int)
    case clearTopRow

    public var badgeTitle: String {
        switch self {
        case .clearAll: return "Clear Board"
        case let .rescueLanterns(coords): return "Free \(coords.count) Lantern\(coords.count == 1 ? "" : "s")"
        case let .shotLimit(maxShots): return "Zen · \(maxShots) Shots"
        case .clearTopRow: return "Clear Top Row"
        }
    }
}

public enum PackMilestoneChoice: String, CaseIterable, Codable, Hashable, Sendable {
    case unasked
    case alwaysAskOnPackEnd
    case neverAsk
}

public enum MechanicTip: String, CaseIterable, Codable, Hashable, Sendable {
    case basics
    case stone
    case rescueLanterns
    case shotLimit
    case ice
    case lightning
    case chameleon
    case fireball
    case wood
    case cloud
    case blackHole
    case ghost
    case duo
    case paint
    case moveModifiers
    case boardBomb

    public var title: String {
        switch self {
        case .basics: return "Aim, Bounce & Swap"
        case .stone: return "Iron Stone Blockers"
        case .rescueLanterns: return "Firefly Lantern Rescue"
        case .shotLimit: return "Calm Zen Shot Budget"
        case .ice: return "Frosted Ice Bubbles"
        case .lightning: return "Lightning Row Zap"
        case .chameleon: return "Chameleon Color Shifters"
        case .fireball: return "Column Beam Ready"
        case .wood: return "Cedar Wood Blocks"
        case .cloud: return "Sky Cloud Anchors"
        case .blackHole: return "Shadow Black Holes"
        case .ghost: return "Phase-Shifting Ghosts"
        case .duo: return "Nested Duo Pods"
        case .paint: return "Pollen Paint Blooms"
        case .moveModifiers: return "Plus & Minus Shot Bubbles"
        case .boardBomb: return "On-Board Bomb"
        }
    }

    public var body: String {
        switch self {
        case .basics:
            return "Drag to preview bank shots, tap the launcher ring to swap, and pull below the launcher to cancel."
        case .stone:
            return "Stone tiles never color-match. Pop the bubbles holding them up to drop them—or blast through with Bombs, Lightning, or Column Beam!"
        case .rescueLanterns:
            return "Pop or drop every glowing golden lantern bubble to clear this stage immediately!"
        case .shotLimit:
            return "The ceiling stays put here—take your time and clear the board within the shot budget."
        case .ice:
            return "Frosted bubbles can't match yet. Pop an adjacent cluster to thaw their frost!"
        case .lightning:
            return "Hit or pop beside a Lightning bubble to zap its entire horizontal row—even Stone!"
        case .chameleon:
            return "Chameleon bubbles swap to their rim pip color after every shot. Plan one move ahead!"
        case .fireball:
            return "Tap Beam (or press F) to equip a piercing laser column, aim straight through the stack, or tap Cancel anytime."
        case .wood:
            return "Hit or pop next to Cedar Wood to crack and break it open."
        case .cloud:
            return "Cloud anchors hold up bubbles around them even off the ceiling. Clear the cloud to drop the island!"
        case .blackHole:
            return "Active Black Holes swallow unmatched shots nearby. Switching holes turn dormant every other shot."
        case .ghost:
            return "Ghost bubbles alternate between solid and faded each shot. Match them when solid!"
        case .duo:
            return "Duo bubbles reveal a second color inside when matched once."
        case .paint:
            return "Popping a Paint bubble splashes adjacent regular bubbles with its color!"
        case .moveModifiers:
            return "Match +2 bubbles for extra shots! Avoid popping -2 bubbles—drop them from above to stay safe."
        case .boardBomb:
            return "Hit or pop beside an on-board Bomb to trigger a wide 2-ring blast!"
        }
    }
}

/// Deterministic mid-run snapshot persisted across app suspension so interrupted runs resume cleanly.
public struct SavedRunSnapshot: Equatable, Codable, Sendable {
    public static let storageKey = "whiskers.activeRun.v1"

    public let mode: GameMode
    public let endlessWorld: WorldTheme
    public let companionTrait: CompanionTrait?
    public let grid: HexGrid
    public let rng: DeterministicRNG
    public let currentBubble: BubbleKind
    public let nextBubble: BubbleKind
    public let upcomingBubble: BubbleKind?
    public let aimAngleRadians: Double
    public let score: Int
    public let comboCount: Int
    public let comboCharge: Int
    public let shotsFired: Int
    public let shotsUntilCeilingDrop: Int
    public let missesUntilRowPush: Int
    public let poppedCount: Int
    public let droppedCount: Int
    public let bankShotCount: Int
    public let endlessRowsPushed: Int
    public let remainingLanternCoords: [HexCoord]
    public let superBeamAvailable: Bool
    public let equippedBooster: BoosterKind?
    public let cameraTopRow: Double
    public let shotsRemaining: Int?
    public let bonusShotsAwarded: Int
    public let dropBombCharge: Int
    public let popStreakCharge: Int
    public let freeBombReady: Bool
    public let freeBeamReady: Bool

    public init(
        mode: GameMode,
        endlessWorld: WorldTheme,
        companionTrait: CompanionTrait?,
        grid: HexGrid,
        rng: DeterministicRNG,
        currentBubble: BubbleKind,
        nextBubble: BubbleKind,
        upcomingBubble: BubbleKind?,
        aimAngleRadians: Double,
        score: Int,
        comboCount: Int,
        comboCharge: Int,
        shotsFired: Int,
        shotsUntilCeilingDrop: Int,
        missesUntilRowPush: Int,
        poppedCount: Int,
        droppedCount: Int,
        bankShotCount: Int,
        endlessRowsPushed: Int,
        remainingLanternCoords: [HexCoord],
        superBeamAvailable: Bool = false,
        equippedBooster: BoosterKind? = nil,
        cameraTopRow: Double = 0.0,
        shotsRemaining: Int? = nil,
        bonusShotsAwarded: Int = 0,
        dropBombCharge: Int = 0,
        popStreakCharge: Int = 0,
        freeBombReady: Bool = false,
        freeBeamReady: Bool = false
    ) {
        self.mode = mode
        self.endlessWorld = endlessWorld
        self.companionTrait = companionTrait
        self.grid = grid
        self.rng = rng
        self.currentBubble = currentBubble
        self.nextBubble = nextBubble
        self.upcomingBubble = upcomingBubble
        self.aimAngleRadians = aimAngleRadians
        self.score = max(0, score)
        self.comboCount = max(0, comboCount)
        self.comboCharge = max(0, comboCharge)
        self.shotsFired = max(0, shotsFired)
        self.shotsUntilCeilingDrop = max(0, shotsUntilCeilingDrop)
        self.missesUntilRowPush = max(0, missesUntilRowPush)
        self.poppedCount = max(0, poppedCount)
        self.droppedCount = max(0, droppedCount)
        self.bankShotCount = max(0, bankShotCount)
        self.endlessRowsPushed = max(0, endlessRowsPushed)
        self.remainingLanternCoords = remainingLanternCoords
        self.superBeamAvailable = superBeamAvailable
        self.equippedBooster = equippedBooster
        self.cameraTopRow = (cameraTopRow.isFinite && cameraTopRow >= 0.0) ? cameraTopRow : 0.0
        self.shotsRemaining = shotsRemaining.map { max(0, $0) }
        self.bonusShotsAwarded = max(0, bonusShotsAwarded)
        self.dropBombCharge = max(0, dropBombCharge)
        self.popStreakCharge = max(0, popStreakCharge)
        self.freeBombReady = freeBombReady
        self.freeBeamReady = freeBeamReady
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.mode = try c.decode(GameMode.self, forKey: .mode)
        self.endlessWorld = try c.decode(WorldTheme.self, forKey: .endlessWorld)
        self.companionTrait = try c.decodeIfPresent(CompanionTrait.self, forKey: .companionTrait)
        self.grid = try c.decode(HexGrid.self, forKey: .grid)
        self.rng = try c.decode(DeterministicRNG.self, forKey: .rng)
        self.currentBubble = try c.decode(BubbleKind.self, forKey: .currentBubble)
        self.nextBubble = try c.decode(BubbleKind.self, forKey: .nextBubble)
        self.upcomingBubble = try c.decodeIfPresent(BubbleKind.self, forKey: .upcomingBubble)
        self.aimAngleRadians = try c.decode(Double.self, forKey: .aimAngleRadians)
        self.score = try c.decode(Int.self, forKey: .score)
        self.comboCount = try c.decode(Int.self, forKey: .comboCount)
        self.comboCharge = try c.decode(Int.self, forKey: .comboCharge)
        self.shotsFired = try c.decode(Int.self, forKey: .shotsFired)
        self.shotsUntilCeilingDrop = try c.decode(Int.self, forKey: .shotsUntilCeilingDrop)
        self.missesUntilRowPush = try c.decode(Int.self, forKey: .missesUntilRowPush)
        self.poppedCount = try c.decode(Int.self, forKey: .poppedCount)
        self.droppedCount = try c.decode(Int.self, forKey: .droppedCount)
        self.bankShotCount = try c.decode(Int.self, forKey: .bankShotCount)
        self.endlessRowsPushed = try c.decode(Int.self, forKey: .endlessRowsPushed)
        self.remainingLanternCoords = try c.decode([HexCoord].self, forKey: .remainingLanternCoords)
        self.superBeamAvailable = (try? c.decodeIfPresent(Bool.self, forKey: .superBeamAvailable)) ?? false
        self.equippedBooster = try? c.decodeIfPresent(BoosterKind.self, forKey: .equippedBooster)
        self.cameraTopRow = (try? c.decodeIfPresent(Double.self, forKey: .cameraTopRow)) ?? 0.0
        self.dropBombCharge = max(0, (try? c.decodeIfPresent(Int.self, forKey: .dropBombCharge)) ?? 0)
        self.popStreakCharge = max(0, (try? c.decodeIfPresent(Int.self, forKey: .popStreakCharge)) ?? 0)
        self.freeBombReady = (try? c.decodeIfPresent(Bool.self, forKey: .freeBombReady)) ?? false
        self.freeBeamReady = (try? c.decodeIfPresent(Bool.self, forKey: .freeBeamReady)) ?? false
        let decodedBonus = max(0, (try? c.decodeIfPresent(Int.self, forKey: .bonusShotsAwarded)) ?? 0)
        self.bonusShotsAwarded = decodedBonus
        if let explicitRemaining = try? c.decodeIfPresent(Int.self, forKey: .shotsRemaining) {
            self.shotsRemaining = max(0, explicitRemaining)
        } else {
            switch self.mode {
            case let .puzzle(stageId):
                let budget = StageCatalog.stage(id: stageId)?.shotBudget ?? 0
                let traitBonus = (self.companionTrait == .extraCeilingShot) ? 2 : 0
                self.shotsRemaining = max(0, budget + traitBonus + decodedBonus - self.shotsFired)
            case let .daily(dateKey, _):
                let budget = DailyChallenge.stage(forDateKey: dateKey).shotBudget
                let traitBonus = (self.companionTrait == .extraCeilingShot) ? 2 : 0
                self.shotsRemaining = max(0, budget + traitBonus + decodedBonus - self.shotsFired)
            case .endless:
                self.shotsRemaining = nil
            }
        }
    }

    public var resumeLabel: String {
        switch mode {
        case let .puzzle(stageId):
            return "Resume Stage \(stageId)"
        case .daily:
            return "Resume Daily Challenge"
        case .endless:
            return "Resume Endless Arcade"
        }
    }

    public var resumeSubtitle: String {
        switch mode {
        case let .puzzle(stageId):
            let stage = StageCatalog.stage(id: stageId)
            let name = stage.map { "\($0.world.title) · \($0.name)" } ?? "Puzzle"
            return "\(name) · Score \(score)"
        case let .daily(dateKey, _):
            return "Daily \(dateKey) · Score \(score)"
        case .endless:
            return "\(endlessWorld.title) · Score \(score)"
        }
    }

    public func isResumable(todayDateKey: String) -> Bool {
        if case let .daily(dateKey, _) = mode, dateKey != todayDateKey {
            return false
        }
        return true
    }

    public func abandonsWinStreak(todayDateKey: String) -> Bool {
        guard shotsFired >= 1, isResumable(todayDateKey: todayDateKey) else {
            return false
        }
        switch mode {
        case .puzzle, .daily:
            return true
        case .endless:
            return false
        }
    }

    public func encode() -> Data {
        (try? JSONEncoder().encode(self)) ?? Data()
    }

    public static func decode(from data: Data?, todayDateKey: String? = nil) -> SavedRunSnapshot? {
        guard let data, let decoded = try? JSONDecoder().decode(SavedRunSnapshot.self, from: data) else {
            return nil
        }
        let chargeThreshold = (decoded.companionTrait == .fasterFireball)
            ? GameEngine.fasterBeamChargeThreshold
            : GameEngine.beamChargeThreshold
        let maxCameraTop = Double(max(0, decoded.grid.lowestVisualRow() ?? 0))
        guard decoded.shotsFired >= 1,
              decoded.score >= 0,
              decoded.comboCount >= 0,
              decoded.comboCharge >= 0,
              decoded.comboCharge <= chargeThreshold,
              decoded.shotsUntilCeilingDrop >= 0,
              decoded.missesUntilRowPush >= 0,
              decoded.poppedCount >= 0,
              decoded.droppedCount >= 0,
              decoded.bankShotCount >= 0,
              decoded.endlessRowsPushed >= 0,
              decoded.aimAngleRadians.isFinite,
              decoded.cameraTopRow.isFinite,
              decoded.cameraTopRow >= 0,
              decoded.cameraTopRow <= maxCameraTop,
              decoded.cameraTopRow == floor(decoded.cameraTopRow),
              !decoded.grid.cells.isEmpty,
              !decoded.grid.hasReachedDangerLine(cameraTopRow: decoded.cameraTopRow)
        else {
            return nil
        }
        switch decoded.equippedBooster {
        case .beam:
            guard decoded.comboCharge >= chargeThreshold || decoded.freeBeamReady else { return nil }
        case .superBeam:
            guard decoded.superBeamAvailable else { return nil }
        case .bomb, .rainbow, .rowLightning, nil:
            break
        }
        switch decoded.mode {
        case let .puzzle(stageId):
            guard let stage = StageCatalog.stage(id: stageId) else { return nil }
            switch stage.objective {
            case let .shotLimit(maxShots):
                let budget = decoded.shotsRemaining ?? max(0, maxShots - decoded.shotsFired)
                guard decoded.shotsFired < maxShots || budget > 0 else { return nil }
            case .rescueLanterns:
                guard !decoded.remainingLanternCoords.isEmpty,
                      decoded.remainingLanternCoords.allSatisfy({ decoded.grid.cells[$0] != nil })
                else { return nil }
            case .clearTopRow:
                guard decoded.grid.cells.keys.contains(where: { $0.row == 0 }) else { return nil }
            case .clearAll:
                break
            }
            if let remaining = decoded.shotsRemaining, remaining <= 0 {
                return nil
            }
        case let .daily(dateKey, _):
            if let todayDateKey, dateKey != todayDateKey {
                return nil
            }
            if let remaining = decoded.shotsRemaining, remaining <= 0 {
                return nil
            }
        case .endless:
            break
        }
        return decoded
    }
}

public struct StageDefinition: Equatable, Sendable, Identifiable {
    public let id: Int
    public let world: WorldTheme
    public let stageInWorld: Int
    public let name: String
    public let shotsPerCeilingDrop: Int
    public let allowSpecials: Bool
    public let specialProbability: Double
    public let parShots: Int
    public let initialParity: Int
    public let layout: [HexCoord: BubbleKind]
    public let palette: [BubbleColor]
    public let objective: StageObjective
    public let shotBudget: Int
    public let ceilingDropInterval: Int?
    public let starThresholds: [Int]

    public init(
        id: Int,
        world: WorldTheme,
        stageInWorld: Int,
        name: String,
        shotsPerCeilingDrop: Int,
        allowSpecials: Bool,
        specialProbability: Double,
        parShots: Int,
        initialParity: Int = 0,
        layout: [HexCoord: BubbleKind],
        palette: [BubbleColor],
        objective: StageObjective = .clearAll,
        shotBudget: Int? = nil,
        ceilingDropInterval: Int? = nil,
        starThresholds: [Int]? = nil
    ) {
        self.id = id
        self.world = world
        self.stageInWorld = stageInWorld
        self.name = name
        self.shotsPerCeilingDrop = shotsPerCeilingDrop
        self.allowSpecials = allowSpecials
        self.specialProbability = specialProbability
        self.parShots = parShots
        self.initialParity = initialParity
        self.layout = layout
        self.palette = palette
        self.objective = objective
        if let explicitBudget = shotBudget {
            self.shotBudget = max(1, explicitBudget)
        } else if case let .shotLimit(maxShots) = objective {
            self.shotBudget = max(1, maxShots)
        } else {
            self.shotBudget = max(16, parShots + 8)
        }
        self.ceilingDropInterval = ceilingDropInterval.map { max(1, $0) }
        if let explicitStars = starThresholds, explicitStars.count == 3 {
            self.starThresholds = explicitStars
        } else {
            let count = max(10, layout.count)
            let s1 = ((max(1000, count * 12) + 99) / 100) * 100
            let s2 = max(s1 + 1000, ((max(2800, count * 32) + 99) / 100) * 100)
            let s3 = max(s2 + 1200, ((max(5000, count * 55) + 99) / 100) * 100)
            self.starThresholds = [s1, s2, s3]
        }
    }
}

public struct AimGuide: Equatable, Sendable {
    public let points: [Point2D]
    public let bounced: Bool
    public let predictedSnapCoord: HexCoord?
    public let predictedMatchCoords: Set<HexCoord>
    public let predictedBeamCoords: Set<HexCoord>
    public let predictedBlastCoords: Set<HexCoord>
    public let predictedRowCoords: Set<HexCoord>
    public let beamEndpoint: Point2D?

    public init(
        points: [Point2D],
        bounced: Bool,
        predictedSnapCoord: HexCoord? = nil,
        predictedMatchCoords: Set<HexCoord> = [],
        predictedBeamCoords: Set<HexCoord> = [],
        predictedBlastCoords: Set<HexCoord> = [],
        predictedRowCoords: Set<HexCoord> = [],
        beamEndpoint: Point2D? = nil
    ) {
        self.points = points
        self.bounced = bounced
        self.predictedSnapCoord = predictedSnapCoord
        self.predictedMatchCoords = predictedMatchCoords
        self.predictedBeamCoords = predictedBeamCoords
        self.predictedBlastCoords = predictedBlastCoords
        self.predictedRowCoords = predictedRowCoords
        self.beamEndpoint = beamEndpoint
    }
}

public struct ActiveProjectile: Equatable, Sendable {
    public var position: Point2D
    public var velocity: Vector2D
    public var kind: BubbleKind
    public var bouncedOnLastStep: Bool
    public var bouncedDuringFlight: Bool
    public var piercedPlacements: [BubblePlacement]
    public var newlyPiercedThisStep: [BubblePlacement]
    internal var segmentOrigin: Point2D
    internal var segmentTraveled: Double

    public init(
        position: Point2D,
        velocity: Vector2D,
        kind: BubbleKind,
        bouncedOnLastStep: Bool = false,
        bouncedDuringFlight: Bool = false,
        piercedPlacements: [BubblePlacement] = [],
        newlyPiercedThisStep: [BubblePlacement] = []
    ) {
        self.position = position
        self.velocity = velocity
        self.kind = kind
        self.bouncedOnLastStep = bouncedOnLastStep
        self.bouncedDuringFlight = bouncedDuringFlight
        self.piercedPlacements = piercedPlacements
        self.newlyPiercedThisStep = newlyPiercedThisStep
        self.segmentOrigin = position
        self.segmentTraveled = 0.0
    }
}

public struct ShotResolution: Equatable, Sendable {
    public let snappedCoord: HexCoord
    public let didSnap: Bool
    public let snappedKind: BubbleKind
    public let snappedPosition: Point2D
    public let bombDetonated: Bool
    public let fireballPierced: Bool
    public let beamKindFired: BoosterKind?
    public let beamOrigin: Point2D?
    public let beamEndpoint: Point2D?
    public let popped: [BubblePlacement]
    public let dropped: [BubblePlacement]
    public let crackedIce: [BubblePlacement]
    public let crackedWood: [BubblePlacement]
    public let destroyedWood: [BubblePlacement]
    public let dissipatedClouds: [BubblePlacement]
    public let blackHoleSwallowed: Bool
    public let blackHoleCoord: HexCoord?
    public let paintSplashed: [BubblePlacement]
    public let shedDuo: [BubblePlacement]
    public let movesDelta: Int
    public let lightningRows: [Int]
    public let lightningVisualYs: [Double]
    public let bucketHits: [Int]
    public let scoreAwarded: Int
    public let dropBonus: Int
    public let bucketBonus: Int
    public let bankShotMatch: Bool
    public let bankShotBonus: Int
    public let comboCount: Int
    public let ceilingDropped: Bool
    public let endlessRowPushed: Bool
    public let remainingShotBonus: Int
    public let finaleShotCount: Int
    public let finaleBucketHits: [Int]
    public let statusAfterShot: GameStatus

    public init(
        snappedCoord: HexCoord,
        didSnap: Bool = true,
        snappedKind: BubbleKind,
        snappedPosition: Point2D,
        bombDetonated: Bool,
        fireballPierced: Bool = false,
        beamKindFired: BoosterKind? = nil,
        beamOrigin: Point2D? = nil,
        beamEndpoint: Point2D? = nil,
        popped: [BubblePlacement],
        dropped: [BubblePlacement],
        crackedIce: [BubblePlacement] = [],
        crackedWood: [BubblePlacement] = [],
        destroyedWood: [BubblePlacement] = [],
        dissipatedClouds: [BubblePlacement] = [],
        blackHoleSwallowed: Bool = false,
        blackHoleCoord: HexCoord? = nil,
        paintSplashed: [BubblePlacement] = [],
        shedDuo: [BubblePlacement] = [],
        movesDelta: Int = 0,
        lightningRows: [Int] = [],
        lightningVisualYs: [Double] = [],
        bucketHits: [Int] = [],
        scoreAwarded: Int,
        dropBonus: Int,
        bucketBonus: Int = 0,
        bankShotMatch: Bool = false,
        bankShotBonus: Int = 0,
        comboCount: Int,
        ceilingDropped: Bool,
        endlessRowPushed: Bool,
        remainingShotBonus: Int = 0,
        finaleShotCount: Int = 0,
        finaleBucketHits: [Int] = [],
        statusAfterShot: GameStatus
    ) {
        self.snappedCoord = snappedCoord
        self.didSnap = didSnap
        self.snappedKind = snappedKind
        self.snappedPosition = snappedPosition
        self.bombDetonated = bombDetonated
        self.fireballPierced = fireballPierced
        self.beamKindFired = beamKindFired
        self.beamOrigin = beamOrigin
        self.beamEndpoint = beamEndpoint
        self.popped = popped
        self.dropped = dropped
        self.crackedIce = crackedIce
        self.crackedWood = crackedWood
        self.destroyedWood = destroyedWood
        self.dissipatedClouds = dissipatedClouds
        self.blackHoleSwallowed = blackHoleSwallowed
        self.blackHoleCoord = blackHoleCoord
        self.paintSplashed = paintSplashed
        self.shedDuo = shedDuo
        self.movesDelta = movesDelta
        self.lightningRows = lightningRows
        self.lightningVisualYs = lightningVisualYs
        self.bucketHits = bucketHits
        self.scoreAwarded = scoreAwarded
        self.dropBonus = dropBonus
        self.bucketBonus = bucketBonus
        self.bankShotMatch = bankShotMatch
        self.bankShotBonus = bankShotBonus
        self.comboCount = comboCount
        self.ceilingDropped = ceilingDropped
        self.endlessRowPushed = endlessRowPushed
        self.remainingShotBonus = remainingShotBonus
        self.finaleShotCount = finaleShotCount
        self.finaleBucketHits = finaleBucketHits
        self.statusAfterShot = statusAfterShot
    }
}

public enum ColorblindSymbolMode: String, CaseIterable, Codable, Hashable, Sendable {
    case subtle
    case highContrast
    case off

    public var label: String {
        switch self {
        case .subtle: return "Subtle"
        case .highContrast: return "High Contrast"
        case .off: return "Off"
        }
    }
}

public struct GamePreferences: Equatable, Codable, Sendable {
    public static let storageKey = "whiskers.settings.v1"

    public var soundEnabled: Bool
    public var ambientEnabled: Bool
    public var hapticsEnabled: Bool
    public var colorblindMode: ColorblindSymbolMode
    public var unlockAllStages: Bool
    public var companionPerksEnabled: Bool
    public var adaptiveAssistsEnabled: Bool
    public var packMilestoneChoice: PackMilestoneChoice

    public init(
        soundEnabled: Bool = true,
        ambientEnabled: Bool = false,
        hapticsEnabled: Bool = true,
        colorblindMode: ColorblindSymbolMode = .subtle,
        unlockAllStages: Bool = false,
        companionPerksEnabled: Bool = true,
        adaptiveAssistsEnabled: Bool = true,
        packMilestoneChoice: PackMilestoneChoice = .unasked
    ) {
        self.soundEnabled = soundEnabled
        self.ambientEnabled = ambientEnabled
        self.hapticsEnabled = hapticsEnabled
        self.colorblindMode = colorblindMode
        self.unlockAllStages = unlockAllStages
        self.companionPerksEnabled = companionPerksEnabled
        self.adaptiveAssistsEnabled = adaptiveAssistsEnabled
        self.packMilestoneChoice = packMilestoneChoice
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.soundEnabled = (try? c.decodeIfPresent(Bool.self, forKey: .soundEnabled)) ?? true
        self.ambientEnabled = (try? c.decodeIfPresent(Bool.self, forKey: .ambientEnabled)) ?? false
        self.hapticsEnabled = (try? c.decodeIfPresent(Bool.self, forKey: .hapticsEnabled)) ?? true
        self.colorblindMode = (try? c.decodeIfPresent(ColorblindSymbolMode.self, forKey: .colorblindMode)) ?? .subtle
        self.unlockAllStages = (try? c.decodeIfPresent(Bool.self, forKey: .unlockAllStages)) ?? false
        self.companionPerksEnabled = (try? c.decodeIfPresent(Bool.self, forKey: .companionPerksEnabled)) ?? true
        self.adaptiveAssistsEnabled = (try? c.decodeIfPresent(Bool.self, forKey: .adaptiveAssistsEnabled)) ?? true
        self.packMilestoneChoice = (try? c.decodeIfPresent(PackMilestoneChoice.self, forKey: .packMilestoneChoice)) ?? .unasked
    }

    public func encode() -> Data {
        (try? JSONEncoder().encode(self)) ?? Data()
    }

    public static func decode(from data: Data?) -> GamePreferences {
        guard let data, let decoded = try? JSONDecoder().decode(GamePreferences.self, from: data) else {
            return GamePreferences()
        }
        return decoded
    }
}

public struct StageRecord: Equatable, Codable, Sendable {
    public var bestScore: Int
    public var stars: Int

    public init(bestScore: Int, stars: Int) {
        self.bestScore = max(0, bestScore)
        self.stars = min(3, max(0, stars))
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let rawScore = (try? c.decodeIfPresent(Int.self, forKey: .bestScore)) ?? 0
        let rawStars = (try? c.decodeIfPresent(Int.self, forKey: .stars)) ?? 0
        self.bestScore = max(0, rawScore)
        self.stars = min(3, max(0, rawStars))
    }
}

public struct PlayerStats: Equatable, Codable, Sendable {
    public var totalPops: Int
    public var totalDrops: Int
    public var maxSingleDrop: Int
    public var totalBankShots: Int
    public var maxBankShotsInRun: Int
    public var totalIceCracked: Int
    public var totalLightningRowsCleared: Int
    public var maxLightningChain: Int
    public var centerBucketHits: Int
    public var totalFireballsUsed: Int
    public var maxComboEver: Int
    public var totalShotsFired: Int

    public init(
        totalPops: Int = 0,
        totalDrops: Int = 0,
        maxSingleDrop: Int = 0,
        totalBankShots: Int = 0,
        maxBankShotsInRun: Int = 0,
        totalIceCracked: Int = 0,
        totalLightningRowsCleared: Int = 0,
        maxLightningChain: Int = 0,
        centerBucketHits: Int = 0,
        totalFireballsUsed: Int = 0,
        maxComboEver: Int = 0,
        totalShotsFired: Int = 0
    ) {
        self.totalPops = max(0, totalPops)
        self.totalDrops = max(0, totalDrops)
        self.maxSingleDrop = max(0, maxSingleDrop)
        self.totalBankShots = max(0, totalBankShots)
        self.maxBankShotsInRun = max(0, maxBankShotsInRun)
        self.totalIceCracked = max(0, totalIceCracked)
        self.totalLightningRowsCleared = max(0, totalLightningRowsCleared)
        self.maxLightningChain = max(0, maxLightningChain)
        self.centerBucketHits = max(0, centerBucketHits)
        self.totalFireballsUsed = max(0, totalFireballsUsed)
        self.maxComboEver = max(0, maxComboEver)
        self.totalShotsFired = max(0, totalShotsFired)
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.totalPops = max(0, (try? c.decodeIfPresent(Int.self, forKey: .totalPops)) ?? 0)
        self.totalDrops = max(0, (try? c.decodeIfPresent(Int.self, forKey: .totalDrops)) ?? 0)
        self.maxSingleDrop = max(0, (try? c.decodeIfPresent(Int.self, forKey: .maxSingleDrop)) ?? 0)
        self.totalBankShots = max(0, (try? c.decodeIfPresent(Int.self, forKey: .totalBankShots)) ?? 0)
        self.maxBankShotsInRun = max(0, (try? c.decodeIfPresent(Int.self, forKey: .maxBankShotsInRun)) ?? 0)
        self.totalIceCracked = max(0, (try? c.decodeIfPresent(Int.self, forKey: .totalIceCracked)) ?? 0)
        self.totalLightningRowsCleared = max(0, (try? c.decodeIfPresent(Int.self, forKey: .totalLightningRowsCleared)) ?? 0)
        self.maxLightningChain = max(0, (try? c.decodeIfPresent(Int.self, forKey: .maxLightningChain)) ?? 0)
        self.centerBucketHits = max(0, (try? c.decodeIfPresent(Int.self, forKey: .centerBucketHits)) ?? 0)
        self.totalFireballsUsed = max(0, (try? c.decodeIfPresent(Int.self, forKey: .totalFireballsUsed)) ?? 0)
        self.maxComboEver = max(0, (try? c.decodeIfPresent(Int.self, forKey: .maxComboEver)) ?? 0)
        self.totalShotsFired = max(0, (try? c.decodeIfPresent(Int.self, forKey: .totalShotsFired)) ?? 0)
    }
}

public struct PlayerProgress: Equatable, Codable, Sendable {
    public static let storageKey = "whiskers.progress.v1"
    public static let defaultEndlessSeed: UInt64 = 0xB0BB_1E50_0001

    public var highestUnlockedStage: Int
    public var stageRecords: [Int: StageRecord]
    public var endlessHighScore: Int
    public var lastEndlessSeed: UInt64
    public var dailyBestScores: [String: Int]
    public var dailyStreak: Int
    public var lastCompletedDailyKey: String?
    public var unlockedDailyFactIds: Set<Int>
    public var stats: PlayerStats
    public var unlockedAnimalIds: Set<String>
    public var selectedCompanionId: String?
    public var seenMechanicTips: Set<MechanicTip>
    public var stageWinStreak: Int
    public var bestWinStreak: Int
    public var boosterInventory: BoosterInventory
    public var consecutiveFailuresByStage: [Int: Int]
    public var clearedCompanionIds: Set<String>

    public init(
        highestUnlockedStage: Int = 1,
        stageRecords: [Int: StageRecord] = [:],
        endlessHighScore: Int = 0,
        lastEndlessSeed: UInt64 = PlayerProgress.defaultEndlessSeed,
        dailyBestScores: [String: Int] = [:],
        dailyStreak: Int = 0,
        lastCompletedDailyKey: String? = nil,
        unlockedDailyFactIds: Set<Int> = [],
        stats: PlayerStats = PlayerStats(),
        unlockedAnimalIds: Set<String> = SanctuaryCatalog.starterIds,
        selectedCompanionId: String? = nil,
        seenMechanicTips: Set<MechanicTip> = [],
        stageWinStreak: Int = 0,
        bestWinStreak: Int = 0,
        boosterInventory: BoosterInventory = BoosterInventory(),
        consecutiveFailuresByStage: [Int: Int] = [:],
        clearedCompanionIds: Set<String> = []
    ) {
        self.highestUnlockedStage = max(1, highestUnlockedStage)
        self.stageRecords = stageRecords
        self.endlessHighScore = max(0, endlessHighScore)
        self.lastEndlessSeed = lastEndlessSeed
        self.dailyBestScores = dailyBestScores.mapValues { max(0, $0) }
        self.dailyStreak = max(0, dailyStreak)
        self.lastCompletedDailyKey = lastCompletedDailyKey
        self.unlockedDailyFactIds = Set(unlockedDailyFactIds.filter { $0 >= 1 && $0 <= 30 })
        self.stats = stats
        self.unlockedAnimalIds = unlockedAnimalIds.union(SanctuaryCatalog.starterIds)
        self.selectedCompanionId = selectedCompanionId
        self.seenMechanicTips = seenMechanicTips
        let clampedStreak = max(0, stageWinStreak)
        self.stageWinStreak = clampedStreak
        self.bestWinStreak = max(clampedStreak, max(0, bestWinStreak))
        self.boosterInventory = boosterInventory
        self.consecutiveFailuresByStage = consecutiveFailuresByStage.filter { $0.value > 0 }
        self.clearedCompanionIds = clearedCompanionIds
    }

    private struct DynamicCodingKey: CodingKey {
        var stringValue: String
        var intValue: Int?
        init?(stringValue: String) {
            self.stringValue = stringValue
            self.intValue = Int(stringValue)
        }
        init?(intValue: Int) {
            self.stringValue = String(intValue)
            self.intValue = intValue
        }
    }

    private struct SkipValue: Decodable {}

    private static func decodeLenientArray<T: Decodable, K: CodingKey>(
        _ type: T.Type,
        from container: KeyedDecodingContainer<K>,
        forKey key: K
    ) -> [T] {
        if let direct = try? container.decodeIfPresent([T].self, forKey: key) {
            return direct
        }
        guard var unkeyed = try? container.nestedUnkeyedContainer(forKey: key) else {
            return []
        }
        var results: [T] = []
        while !unkeyed.isAtEnd {
            if let value = try? unkeyed.decode(T.self) {
                results.append(value)
            } else {
                _ = try? unkeyed.decode(SkipValue.self)
            }
        }
        return results
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let rawStage = (try? c.decodeIfPresent(Int.self, forKey: .highestUnlockedStage)) ?? 1
        self.highestUnlockedStage = max(1, rawStage)

        if let recordsContainer = try? c.nestedContainer(keyedBy: DynamicCodingKey.self, forKey: .stageRecords) {
            var decodedRecords: [Int: StageRecord] = [:]
            for key in recordsContainer.allKeys {
                if let stageId = Int(key.stringValue),
                   stageId >= 1,
                   let record = try? recordsContainer.decode(StageRecord.self, forKey: key) {
                    decodedRecords[stageId] = record
                }
            }
            self.stageRecords = decodedRecords
        } else {
            let rawRecords = (try? c.decodeIfPresent([Int: StageRecord].self, forKey: .stageRecords)) ?? [:]
            self.stageRecords = rawRecords.filter { $0.key >= 1 }
        }

        self.endlessHighScore = max(0, (try? c.decodeIfPresent(Int.self, forKey: .endlessHighScore)) ?? 0)
        self.lastEndlessSeed = (try? c.decodeIfPresent(UInt64.self, forKey: .lastEndlessSeed)) ?? Self.defaultEndlessSeed

        if let dailyContainer = try? c.nestedContainer(keyedBy: DynamicCodingKey.self, forKey: .dailyBestScores) {
            var decodedDaily: [String: Int] = [:]
            for key in dailyContainer.allKeys {
                if let score = try? dailyContainer.decode(Int.self, forKey: key) {
                    decodedDaily[key.stringValue] = max(0, score)
                }
            }
            self.dailyBestScores = decodedDaily
        } else {
            let rawDaily = (try? c.decodeIfPresent([String: Int].self, forKey: .dailyBestScores)) ?? [:]
            self.dailyBestScores = rawDaily.mapValues { max(0, $0) }
        }

        self.dailyStreak = max(0, (try? c.decodeIfPresent(Int.self, forKey: .dailyStreak)) ?? 0)
        self.lastCompletedDailyKey = (try? c.decodeIfPresent(String.self, forKey: .lastCompletedDailyKey))

        let rawDailyFacts = Self.decodeLenientArray(Int.self, from: c, forKey: .unlockedDailyFactIds)
        self.unlockedDailyFactIds = Set(rawDailyFacts.filter { $0 >= 1 && $0 <= 30 })

        self.stats = (try? c.decodeIfPresent(PlayerStats.self, forKey: .stats)) ?? PlayerStats()

        let rawAnimals = Self.decodeLenientArray(String.self, from: c, forKey: .unlockedAnimalIds)
        self.unlockedAnimalIds = Set(rawAnimals).union(SanctuaryCatalog.starterIds)

        self.selectedCompanionId = (try? c.decodeIfPresent(String.self, forKey: .selectedCompanionId))

        let rawTipNames = Self.decodeLenientArray(String.self, from: c, forKey: .seenMechanicTips)
        self.seenMechanicTips = Set(rawTipNames.compactMap(MechanicTip.init(rawValue:)))

        let rawWinStreak = max(0, (try? c.decodeIfPresent(Int.self, forKey: .stageWinStreak)) ?? 0)
        self.stageWinStreak = rawWinStreak
        self.bestWinStreak = max(rawWinStreak, max(0, (try? c.decodeIfPresent(Int.self, forKey: .bestWinStreak)) ?? 0))
        self.boosterInventory = (try? c.decodeIfPresent(BoosterInventory.self, forKey: .boosterInventory)) ?? BoosterInventory()
        if let failContainer = try? c.nestedContainer(keyedBy: DynamicCodingKey.self, forKey: .consecutiveFailuresByStage) {
            var decodedFails: [Int: Int] = [:]
            for key in failContainer.allKeys {
                if let stageId = Int(key.stringValue),
                   let count = try? failContainer.decode(Int.self, forKey: key),
                   count > 0 {
                    decodedFails[stageId] = count
                }
            }
            self.consecutiveFailuresByStage = decodedFails
        } else {
            let rawFails = (try? c.decodeIfPresent([Int: Int].self, forKey: .consecutiveFailuresByStage)) ?? [:]
            self.consecutiveFailuresByStage = rawFails.filter { $0.value > 0 }
        }
        let rawClearedComps = Self.decodeLenientArray(String.self, from: c, forKey: .clearedCompanionIds)
        self.clearedCompanionIds = Set(rawClearedComps)
    }

    @discardableResult
    public mutating func consumeBooster(_ kind: TrayBoosterKind) -> Bool {
        boosterInventory.consume(kind)
    }

    public mutating func grantBooster(_ kind: TrayBoosterKind, count: Int = 1) {
        boosterInventory.add(count, for: kind)
    }

    public mutating func recordStageLoss(stageId: Int) {
        stageWinStreak = 0
        guard stageId >= 1 else { return }
        consecutiveFailuresByStage[stageId, default: 0] += 1
    }

    public func retryAssist(forStage stageId: Int) -> RetryAssistOffer? {
        guard stageId >= 1 else { return nil }
        let fails = consecutiveFailuresByStage[stageId] ?? 0
        if fails >= 4 {
            return RetryAssistOffer(stageId: stageId, bonusShots: 5, freeBooster: .beam)
        } else if fails >= 2 {
            let booster: TrayBoosterKind = (fails % 2 == 0) ? .bomb : .rainbow
            return RetryAssistOffer(stageId: stageId, bonusShots: 3, freeBooster: booster)
        }
        return nil
    }

    @discardableResult
    public mutating func grantDiversityWinIfNew(companionId: String) -> BoosterGrantEvent? {
        guard !clearedCompanionIds.contains(companionId) else { return nil }
        clearedCompanionIds.insert(companionId)
        let gift: TrayBoosterKind = (clearedCompanionIds.count % 2 == 1) ? .rainbow : .rowLightning
        boosterInventory.add(1, for: gift)
        return BoosterGrantEvent(kind: gift, count: 1, reason: .companionDiversity)
    }

    public mutating func markTipSeen(_ tip: MechanicTip) {
        seenMechanicTips.insert(tip)
    }

    public func isAnimalUnlocked(_ id: String, unlockAll: Bool) -> Bool {
        if unlockAll { return SanctuaryCatalog.animal(id: id) != nil }
        return unlockedAnimalIds.contains(id) || SanctuaryCatalog.starterIds.contains(id)
    }

    @discardableResult
    public mutating func evaluateSanctuaryUnlocks() -> [String] {
        unlockedAnimalIds.formUnion(SanctuaryCatalog.starterIds)
        var newlyUnlocked: [String] = []
        for animal in SanctuaryCatalog.animals {
            guard !unlockedAnimalIds.contains(animal.id) else { continue }
            if animal.unlockGoal.isSatisfied(by: self) {
                unlockedAnimalIds.insert(animal.id)
                newlyUnlocked.append(animal.id)
            }
        }
        return newlyUnlocked
    }

    public func activeCompanion(for world: WorldTheme, unlockAll: Bool) -> SanctuaryAnimal {
        if let selected = selectedCompanionId,
           isAnimalUnlocked(selected, unlockAll: unlockAll),
           let animal = SanctuaryCatalog.animal(id: selected) {
            return animal
        }
        return SanctuaryCatalog.starterAnimal(for: world)
    }

    public func hasActivePinnedCompanion(unlockAll: Bool) -> Bool {
        guard let selected = selectedCompanionId,
              SanctuaryCatalog.animal(id: selected) != nil
        else {
            return false
        }
        return isAnimalUnlocked(selected, unlockAll: unlockAll)
    }

    public func nextUnlockCandidate(unlockAll: Bool, asOf dateKey: String? = nil) -> SanctuaryAnimal? {
        let locked = SanctuaryCatalog.animals.filter { !isAnimalUnlocked($0.id, unlockAll: unlockAll) }
        guard !locked.isEmpty else { return nil }
        return locked.max { lhs, rhs in
            let lp = lhs.unlockGoal.progress(for: self, asOf: dateKey)
            let rp = rhs.unlockGoal.progress(for: self, asOf: dateKey)
            let lFrac = Double(lp.current) / Double(max(1, lp.target))
            let rFrac = Double(rp.current) / Double(max(1, rp.target))
            if lFrac != rFrac { return lFrac < rFrac }
            return lhs.voiceIndex > rhs.voiceIndex
        }
    }

    public mutating func recordShotResolution(_ resolution: ShotResolution, runBankShots: Int) {
        stats.totalShotsFired += 1
        stats.totalPops += resolution.popped.count
        stats.totalDrops += resolution.dropped.count
        stats.maxSingleDrop = max(stats.maxSingleDrop, resolution.dropped.count)
        if resolution.bankShotMatch {
            stats.totalBankShots += 1
        }
        stats.maxBankShotsInRun = max(stats.maxBankShotsInRun, runBankShots)
        stats.totalIceCracked += resolution.crackedIce.count
        stats.totalLightningRowsCleared += resolution.lightningRows.count
        stats.maxLightningChain = max(stats.maxLightningChain, resolution.lightningRows.count)
        stats.centerBucketHits += resolution.bucketHits.filter { $0 == 2 }.count
        if resolution.fireballPierced || resolution.beamKindFired != nil {
            stats.totalFireballsUsed += 1
        }
        stats.maxComboEver = max(stats.maxComboEver, resolution.comboCount)
    }

    public func isStageUnlocked(_ stageId: Int, unlockAll: Bool) -> Bool {
        if stageId < 1 { return false }
        if unlockAll { return true }
        return stageId <= highestUnlockedStage
    }

    public mutating func recordStageWin(stageId: Int, score: Int, stars: Int) {
        guard stageId >= 1 else { return }
        let clampedStars = min(3, max(1, stars))
        let existing = stageRecords[stageId]
        let bestScore = max(existing?.bestScore ?? 0, max(0, score))
        let bestStars = max(existing?.stars ?? 0, clampedStars)
        stageRecords[stageId] = StageRecord(bestScore: bestScore, stars: bestStars)
        if stageId >= highestUnlockedStage {
            highestUnlockedStage = stageId + 1
        }
        consecutiveFailuresByStage.removeValue(forKey: stageId)
        stageWinStreak += 1
        bestWinStreak = max(bestWinStreak, stageWinStreak)
    }

    public mutating func recordEndlessScore(_ score: Int, seed: UInt64) {
        lastEndlessSeed = seed
        if score > endlessHighScore {
            endlessHighScore = score
        }
    }

    public mutating func recordLevelLoss() {
        stageWinStreak = 0
    }

    public mutating func recordDailyWin(dateKey: String, score: Int) {
        let clamped = max(0, score)
        let isFirstCompletionForDate = (dailyBestScores[dateKey] == nil)
        dailyBestScores[dateKey] = max(dailyBestScores[dateKey] ?? 0, clamped)
        unlockedDailyFactIds.insert(AnimalFactCatalog.dailyFact(forDateKey: dateKey).stageId)
        if isFirstCompletionForDate {
            stageWinStreak += 1
            bestWinStreak = max(bestWinStreak, stageWinStreak)
        }
        if let last = lastCompletedDailyKey {
            if last == dateKey {
                // Same-day replay keeps existing streak intact without double-counting.
                return
            }
            if last > dateKey {
                // Future-dated completion / clock rollback: reset cleanly instead of freezing streak progress.
                dailyStreak = 1
                lastCompletedDailyKey = dateKey
                return
            }
            if let prev = DailyChallenge.previousDateKey(before: dateKey), last == prev {
                dailyStreak += 1
            } else {
                dailyStreak = 1
            }
        } else {
            dailyStreak = 1
        }
        lastCompletedDailyKey = dateKey
    }

    /// Returns the live active daily streak as of `dateKey` (0 if a day was missed).
    public func activeDailyStreak(asOf dateKey: String) -> Int {
        guard let last = lastCompletedDailyKey, dailyStreak > 0 else { return 0 }
        if last == dateKey { return dailyStreak }
        if let prev = DailyChallenge.previousDateKey(before: dateKey), last == prev {
            return dailyStreak
        }
        return 0
    }

    public func isFactUnlocked(stageId: Int, unlockAll: Bool) -> Bool {
        guard stageId >= 1 && stageId <= 30 else { return false }
        if unlockAll { return true }
        return stageRecords[stageId] != nil || unlockedDailyFactIds.contains(stageId)
    }

    public func discoveredFactIds(unlockAll: Bool) -> [Int] {
        if unlockAll { return Array(1...30) }
        var ids = Set(stageRecords.keys.filter { $0 >= 1 && $0 <= 30 })
        ids.formUnion(unlockedDailyFactIds.filter { $0 >= 1 && $0 <= 30 })
        return ids.sorted()
    }

    public var totalStars: Int {
        stageRecords.values.reduce(0) { $0 + $1.stars }
    }

    public func encode() -> Data {
        (try? JSONEncoder().encode(self)) ?? Data()
    }

    public static func decode(from data: Data?) -> PlayerProgress {
        guard let data, let decoded = try? JSONDecoder().decode(PlayerProgress.self, from: data) else {
            return PlayerProgress()
        }
        return decoded
    }
}
