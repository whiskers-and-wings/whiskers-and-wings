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

    public var bubbleColor: BubbleColor? {
        if case let .color(c) = self { return c }
        return nil
    }

    public var accessibilityName: String {
        switch self {
        case let .color(c): return c.displayName
        case .stone: return "Stone"
        case .rainbow: return "Rainbow"
        case .bomb: return "Bomb"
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
}

public enum GameStatus: Equatable, Hashable, Codable, Sendable {
    case ready
    case firing
    case won
    case lost
}

public enum WorldTheme: Int, CaseIterable, Codable, Hashable, Sendable {
    case coastalGlass = 0
    case prismCavern = 1
    case deepCosmos = 2

    public var title: String {
        switch self {
        case .coastalGlass: return "Coastal Glass"
        case .prismCavern: return "Prism Cavern"
        case .deepCosmos: return "Deep Cosmos"
        }
    }

    public var subtitle: String {
        switch self {
        case .coastalGlass: return "Sunlit arcs, bank shots, and clean drops"
        case .prismCavern: return "Stone blockers, bombs, and prism wildcards"
        case .deepCosmos: return "Precision corridors and rapid ceilings"
        }
    }

    public var stageRange: ClosedRange<Int> {
        let start = rawValue * 10 + 1
        return start...(start + 9)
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

    public init(position: Point2D, velocity: Vector2D, kind: BubbleKind, bouncedOnLastStep: Bool = false) {
        self.position = position
        self.velocity = velocity
        self.kind = kind
        self.bouncedOnLastStep = bouncedOnLastStep
    }
}

public struct ShotResolution: Equatable, Sendable {
    public let snappedCoord: HexCoord
    public let snappedKind: BubbleKind
    public let snappedPosition: Point2D
    public let bombDetonated: Bool
    public let popped: [BubblePlacement]
    public let dropped: [BubblePlacement]
    public let scoreAwarded: Int
    public let dropBonus: Int
    public let comboCount: Int
    public let ceilingDropped: Bool
    public let endlessRowPushed: Bool
    public let statusAfterShot: GameStatus

    public init(
        snappedCoord: HexCoord,
        snappedKind: BubbleKind,
        snappedPosition: Point2D,
        bombDetonated: Bool,
        popped: [BubblePlacement],
        dropped: [BubblePlacement],
        scoreAwarded: Int,
        dropBonus: Int,
        comboCount: Int,
        ceilingDropped: Bool,
        endlessRowPushed: Bool,
        statusAfterShot: GameStatus
    ) {
        self.snappedCoord = snappedCoord
        self.snappedKind = snappedKind
        self.snappedPosition = snappedPosition
        self.bombDetonated = bombDetonated
        self.popped = popped
        self.dropped = dropped
        self.scoreAwarded = scoreAwarded
        self.dropBonus = dropBonus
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
    public static let storageKey = "bubblepop.settings.v1"

    public var soundEnabled: Bool
    public var hapticsEnabled: Bool
    public var colorblindMode: ColorblindSymbolMode
    public var unlockAllStages: Bool

    public init(
        soundEnabled: Bool = true,
        hapticsEnabled: Bool = true,
        colorblindMode: ColorblindSymbolMode = .subtle,
        unlockAllStages: Bool = false
    ) {
        self.soundEnabled = soundEnabled
        self.hapticsEnabled = hapticsEnabled
        self.colorblindMode = colorblindMode
        self.unlockAllStages = unlockAllStages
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
    public static let storageKey = "bubblepop.progress.v1"
    public static let defaultEndlessSeed: UInt64 = 0xB0BB_1E50_0001

    public var highestUnlockedStage: Int
    public var stageRecords: [Int: StageRecord]
    public var endlessHighScore: Int
    public var lastEndlessSeed: UInt64

    public init(
        highestUnlockedStage: Int = 1,
        stageRecords: [Int: StageRecord] = [:],
        endlessHighScore: Int = 0,
        lastEndlessSeed: UInt64 = PlayerProgress.defaultEndlessSeed
    ) {
        self.highestUnlockedStage = max(1, min(30, highestUnlockedStage))
        self.stageRecords = stageRecords
        self.endlessHighScore = max(0, endlessHighScore)
        self.lastEndlessSeed = lastEndlessSeed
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
        return PlayerProgress(
            highestUnlockedStage: decoded.highestUnlockedStage,
            stageRecords: decoded.stageRecords,
            endlessHighScore: decoded.endlessHighScore,
            lastEndlessSeed: decoded.lastEndlessSeed
        )
    }
}
