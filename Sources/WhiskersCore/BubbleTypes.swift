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

public enum BubbleKind: Equatable, Hashable, Codable, Sendable {
    case color(BubbleColor)
    case stone
    case rainbow
    case bomb
    case ice(BubbleColor)
    case lightning
    case chameleon(BubbleColor, BubbleColor)
    case fireball

    /// Active matchable color for regular and chameleon bubbles.
    /// Frozen `.ice` bubbles return `nil` until cracked.
    public var bubbleColor: BubbleColor? {
        switch self {
        case let .color(c): return c
        case let .chameleon(active, _): return active
        case .stone, .rainbow, .bomb, .ice, .lightning, .fireball:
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
        palette: [BubbleColor]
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
    }
}

public struct AimGuide: Equatable, Sendable {
    public let points: [Point2D]
    public let bounced: Bool

    public init(points: [Point2D], bounced: Bool) {
        self.points = points
        self.bounced = bounced
    }
}

public struct ActiveProjectile: Equatable, Sendable {
    public var position: Point2D
    public var velocity: Vector2D
    public var kind: BubbleKind
    public var bouncedOnLastStep: Bool
    public var piercedPlacements: [BubblePlacement]
    public var newlyPiercedThisStep: [BubblePlacement]

    public init(
        position: Point2D,
        velocity: Vector2D,
        kind: BubbleKind,
        bouncedOnLastStep: Bool = false,
        piercedPlacements: [BubblePlacement] = [],
        newlyPiercedThisStep: [BubblePlacement] = []
    ) {
        self.position = position
        self.velocity = velocity
        self.kind = kind
        self.bouncedOnLastStep = bouncedOnLastStep
        self.piercedPlacements = piercedPlacements
        self.newlyPiercedThisStep = newlyPiercedThisStep
    }
}

public struct ShotResolution: Equatable, Sendable {
    public let snappedCoord: HexCoord
    public let snappedKind: BubbleKind
    public let snappedPosition: Point2D
    public let bombDetonated: Bool
    public let fireballPierced: Bool
    public let popped: [BubblePlacement]
    public let dropped: [BubblePlacement]
    public let crackedIce: [BubblePlacement]
    public let lightningRows: [Int]
    public let lightningVisualYs: [Double]
    public let bucketHits: [Int]
    public let scoreAwarded: Int
    public let dropBonus: Int
    public let bucketBonus: Int
    public let comboCount: Int
    public let ceilingDropped: Bool
    public let endlessRowPushed: Bool
    public let statusAfterShot: GameStatus

    public init(
        snappedCoord: HexCoord,
        snappedKind: BubbleKind,
        snappedPosition: Point2D,
        bombDetonated: Bool,
        fireballPierced: Bool = false,
        popped: [BubblePlacement],
        dropped: [BubblePlacement],
        crackedIce: [BubblePlacement] = [],
        lightningRows: [Int] = [],
        lightningVisualYs: [Double] = [],
        bucketHits: [Int] = [],
        scoreAwarded: Int,
        dropBonus: Int,
        bucketBonus: Int = 0,
        comboCount: Int,
        ceilingDropped: Bool,
        endlessRowPushed: Bool,
        statusAfterShot: GameStatus
    ) {
        self.snappedCoord = snappedCoord
        self.snappedKind = snappedKind
        self.snappedPosition = snappedPosition
        self.bombDetonated = bombDetonated
        self.fireballPierced = fireballPierced
        self.popped = popped
        self.dropped = dropped
        self.crackedIce = crackedIce
        self.lightningRows = lightningRows
        self.lightningVisualYs = lightningVisualYs
        self.bucketHits = bucketHits
        self.scoreAwarded = scoreAwarded
        self.dropBonus = dropBonus
        self.bucketBonus = bucketBonus
        self.comboCount = comboCount
        self.ceilingDropped = ceilingDropped
        self.endlessRowPushed = endlessRowPushed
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

    public init(
        soundEnabled: Bool = true,
        ambientEnabled: Bool = false,
        hapticsEnabled: Bool = true,
        colorblindMode: ColorblindSymbolMode = .subtle,
        unlockAllStages: Bool = false
    ) {
        self.soundEnabled = soundEnabled
        self.ambientEnabled = ambientEnabled
        self.hapticsEnabled = hapticsEnabled
        self.colorblindMode = colorblindMode
        self.unlockAllStages = unlockAllStages
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.soundEnabled = try c.decodeIfPresent(Bool.self, forKey: .soundEnabled) ?? true
        self.ambientEnabled = try c.decodeIfPresent(Bool.self, forKey: .ambientEnabled) ?? false
        self.hapticsEnabled = try c.decodeIfPresent(Bool.self, forKey: .hapticsEnabled) ?? true
        self.colorblindMode = try c.decodeIfPresent(ColorblindSymbolMode.self, forKey: .colorblindMode) ?? .subtle
        self.unlockAllStages = try c.decodeIfPresent(Bool.self, forKey: .unlockAllStages) ?? false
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

    public init(
        highestUnlockedStage: Int = 1,
        stageRecords: [Int: StageRecord] = [:],
        endlessHighScore: Int = 0,
        lastEndlessSeed: UInt64 = PlayerProgress.defaultEndlessSeed,
        dailyBestScores: [String: Int] = [:],
        dailyStreak: Int = 0,
        lastCompletedDailyKey: String? = nil,
        unlockedDailyFactIds: Set<Int> = []
    ) {
        self.highestUnlockedStage = max(1, min(30, highestUnlockedStage))
        self.stageRecords = stageRecords
        self.endlessHighScore = max(0, endlessHighScore)
        self.lastEndlessSeed = lastEndlessSeed
        self.dailyBestScores = dailyBestScores
        self.dailyStreak = max(0, dailyStreak)
        self.lastCompletedDailyKey = lastCompletedDailyKey
        self.unlockedDailyFactIds = Set(unlockedDailyFactIds.filter { $0 >= 1 && $0 <= 30 })
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let rawStage = try c.decodeIfPresent(Int.self, forKey: .highestUnlockedStage) ?? 1
        self.highestUnlockedStage = max(1, min(30, rawStage))
        self.stageRecords = try c.decodeIfPresent([Int: StageRecord].self, forKey: .stageRecords) ?? [:]
        self.endlessHighScore = max(0, try c.decodeIfPresent(Int.self, forKey: .endlessHighScore) ?? 0)
        self.lastEndlessSeed = try c.decodeIfPresent(UInt64.self, forKey: .lastEndlessSeed) ?? Self.defaultEndlessSeed
        self.dailyBestScores = try c.decodeIfPresent([String: Int].self, forKey: .dailyBestScores) ?? [:]
        self.dailyStreak = max(0, try c.decodeIfPresent(Int.self, forKey: .dailyStreak) ?? 0)
        self.lastCompletedDailyKey = try c.decodeIfPresent(String.self, forKey: .lastCompletedDailyKey)
        let rawDailyFacts = try c.decodeIfPresent(Set<Int>.self, forKey: .unlockedDailyFactIds) ?? []
        self.unlockedDailyFactIds = Set(rawDailyFacts.filter { $0 >= 1 && $0 <= 30 })
    }

    public func isStageUnlocked(_ stageId: Int, unlockAll: Bool) -> Bool {
        if stageId < 1 || stageId > 30 { return false }
        if unlockAll { return true }
        return stageId <= highestUnlockedStage
    }

    public mutating func recordStageWin(stageId: Int, score: Int, stars: Int) {
        guard stageId >= 1 && stageId <= 30 else { return }
        let clampedStars = min(3, max(1, stars))
        let existing = stageRecords[stageId]
        let bestScore = max(existing?.bestScore ?? 0, max(0, score))
        let bestStars = max(existing?.stars ?? 0, clampedStars)
        stageRecords[stageId] = StageRecord(bestScore: bestScore, stars: bestStars)
        if stageId >= highestUnlockedStage && stageId < 30 {
            highestUnlockedStage = stageId + 1
        }
    }

    public mutating func recordEndlessScore(_ score: Int, seed: UInt64) {
        lastEndlessSeed = seed
        if score > endlessHighScore {
            endlessHighScore = score
        }
    }

    public mutating func recordDailyWin(dateKey: String, score: Int) {
        let clamped = max(0, score)
        dailyBestScores[dateKey] = max(dailyBestScores[dateKey] ?? 0, clamped)
        unlockedDailyFactIds.insert(AnimalFactCatalog.dailyFact(forDateKey: dateKey).stageId)
        if let last = lastCompletedDailyKey {
            // Protect streak against duplicate completions or out-of-order / clock-rolled-back dates.
            if last >= dateKey {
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
