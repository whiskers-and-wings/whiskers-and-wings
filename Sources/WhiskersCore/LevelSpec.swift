import Foundation

public enum LevelObjectiveKind: String, Codable, Hashable, Sendable {
    case clearAll
    case rescueLanterns
    case shotLimit
    case clearTopRow
}

public enum LevelSpecError: Error, Equatable, Sendable {
    case invalidRowWidth(stageId: Int, row: Int, actual: Int, expected: Int)
    case unknownToken(stageId: Int, row: Int, col: Int, token: String)
    case invalidWorld(Int)
    case invalidField(stageId: Int, message: String)
}

public struct LevelSpec: Equatable, Codable, Sendable {
    public let id: Int
    public let world: WorldTheme
    public let name: String
    public let shotBudget: Int
    public let ceilingDropInterval: Int?
    public let objectiveKind: LevelObjectiveKind
    public let lanternCoords: [HexCoord]
    public let starThresholds: [Int]
    public let allowSpecials: Bool
    public let specialProbability: Double
    public let parShots: Int
    public let initialParity: Int
    public let rows: [String]

    public init(
        id: Int,
        world: WorldTheme,
        name: String,
        shotBudget: Int,
        ceilingDropInterval: Int? = nil,
        objectiveKind: LevelObjectiveKind = .clearAll,
        lanternCoords: [HexCoord] = [],
        starThresholds: [Int],
        allowSpecials: Bool,
        specialProbability: Double,
        parShots: Int,
        initialParity: Int = 0,
        rows: [String]
    ) {
        self.id = id
        self.world = world
        self.name = name
        self.shotBudget = shotBudget
        self.ceilingDropInterval = ceilingDropInterval
        self.objectiveKind = objectiveKind
        self.lanternCoords = lanternCoords
        self.starThresholds = starThresholds
        self.allowSpecials = allowSpecials
        self.specialProbability = specialProbability
        self.parShots = parShots
        self.initialParity = initialParity & 1
        self.rows = rows
    }

    public func toStageDefinition() throws -> StageDefinition {
        guard id >= 1 && id <= SaveBounds.maxStageId else {
            throw LevelSpecError.invalidField(stageId: id, message: "id must be in 1...\(SaveBounds.maxStageId)")
        }
        guard initialParity == 0 || initialParity == 1 else {
            throw LevelSpecError.invalidField(stageId: id, message: "initialParity must be 0 or 1")
        }
        guard shotBudget >= 1 && shotBudget <= SaveBounds.maxShotCount else {
            throw LevelSpecError.invalidField(stageId: id, message: "shotBudget must be in 1...\(SaveBounds.maxShotCount)")
        }
        guard parShots >= 1 && parShots <= SaveBounds.maxShotCount else {
            throw LevelSpecError.invalidField(stageId: id, message: "parShots must be in 1...\(SaveBounds.maxShotCount)")
        }
        if let interval = ceilingDropInterval, !(1...SaveBounds.maxShotCount).contains(interval) {
            throw LevelSpecError.invalidField(stageId: id, message: "ceilingDropInterval must be in 1...\(SaveBounds.maxShotCount)")
        }
        guard starThresholds.count == 3,
              starThresholds.allSatisfy({ $0 >= 1 && $0 <= SaveBounds.maxScore }),
              starThresholds[0] < starThresholds[1] && starThresholds[1] < starThresholds[2]
        else {
            throw LevelSpecError.invalidField(stageId: id, message: "starThresholds must be 3 strictly ascending ints in 1...\(SaveBounds.maxScore)")
        }
        guard specialProbability.isFinite && specialProbability >= 0.0 && specialProbability <= 1.0 else {
            throw LevelSpecError.invalidField(stageId: id, message: "specialProbability must be in 0.0...1.0")
        }
        guard !rows.isEmpty && rows.count <= 24 else {
            throw LevelSpecError.invalidField(stageId: id, message: "rows must contain 1...24 rows")
        }

        var layout: [HexCoord: BubbleKind] = [:]
        var usedColors = Set<BubbleColor>()

        for (rowIndex, rawRow) in rows.enumerated() {
            let tokens = Array(rawRow.filter { !$0.isWhitespace })
            let isShort = ((rowIndex + initialParity) & 1) == 1
            let expectedCols = isShort ? HexGrid.oddRowColumns : HexGrid.evenRowColumns
            guard tokens.count == expectedCols else {
                throw LevelSpecError.invalidRowWidth(stageId: id, row: rowIndex, actual: tokens.count, expected: expectedCols)
            }
            for (colIndex, ch) in tokens.enumerated() {
                if ch == "." { continue }
                guard let kind = Self.decodeToken(ch) else {
                    throw LevelSpecError.unknownToken(stageId: id, row: rowIndex, col: colIndex, token: String(ch))
                }
                layout[HexCoord(row: rowIndex, col: colIndex)] = kind
                Self.insertColors(from: kind, into: &usedColors)
            }
        }

        let palette = BubbleColor.allCases.filter { usedColors.contains($0) }
        let objective: StageObjective
        switch objectiveKind {
        case .clearAll:
            objective = .clearAll
        case .rescueLanterns:
            objective = .rescueLanterns(coords: Set(lanternCoords))
        case .shotLimit:
            objective = .shotLimit(maxShots: shotBudget)
        case .clearTopRow:
            objective = .clearTopRow
        }

        let stageInWorld = ((max(1, id) - 1) % 10) + 1
        return StageDefinition(
            id: id,
            world: world,
            stageInWorld: stageInWorld,
            name: name,
            shotsPerCeilingDrop: ceilingDropInterval ?? 9,
            allowSpecials: allowSpecials,
            specialProbability: specialProbability,
            parShots: parShots,
            initialParity: initialParity,
            layout: layout,
            palette: palette.isEmpty ? [.red, .blue, .green] : palette,
            objective: objective,
            shotBudget: shotBudget,
            ceilingDropInterval: ceilingDropInterval,
            starThresholds: starThresholds
        )
    }

    public static func from(stage: StageDefinition) -> LevelSpec {
        let maxRow = stage.layout.keys.map(\.row).max() ?? 0
        var rows: [String] = []
        rows.reserveCapacity(maxRow + 1)
        for row in 0...maxRow {
            let isShort = ((row + stage.initialParity) & 1) == 1
            let cols = isShort ? HexGrid.oddRowColumns : HexGrid.evenRowColumns
            var line = ""
            line.reserveCapacity(cols)
            for col in 0..<cols {
                if let kind = stage.layout[HexCoord(row: row, col: col)] {
                    line.append(encodeToken(kind))
                } else {
                    line.append(".")
                }
            }
            rows.append(line)
        }
        let objectiveKind: LevelObjectiveKind
        let lanterns: [HexCoord]
        switch stage.objective {
        case .clearAll:
            objectiveKind = .clearAll
            lanterns = []
        case let .rescueLanterns(coords):
            objectiveKind = .rescueLanterns
            lanterns = coords.sorted()
        case .shotLimit:
            objectiveKind = .shotLimit
            lanterns = []
        case .clearTopRow:
            objectiveKind = .clearTopRow
            lanterns = []
        }
        return LevelSpec(
            id: stage.id,
            world: stage.world,
            name: stage.name,
            shotBudget: stage.shotBudget,
            ceilingDropInterval: stage.ceilingDropInterval,
            objectiveKind: objectiveKind,
            lanternCoords: lanterns,
            starThresholds: stage.starThresholds,
            allowSpecials: stage.allowSpecials,
            specialProbability: stage.specialProbability,
            parShots: stage.parShots,
            initialParity: stage.initialParity,
            rows: rows
        )
    }

    public static func decodeToken(_ ch: Character) -> BubbleKind? {
        switch ch {
        case "R": return .color(.red)
        case "B": return .color(.blue)
        case "G": return .color(.green)
        case "Y": return .color(.yellow)
        case "P": return .color(.purple)
        case "O": return .color(.orange)
        case "r": return .ice(.red)
        case "b": return .ice(.blue)
        case "g": return .ice(.green)
        case "y": return .ice(.yellow)
        case "p": return .ice(.purple)
        case "o": return .ice(.orange)
        case "#": return .stone
        case "*": return .lightning
        case "X": return .bomb
        case "W": return .wood(hits: 2)
        case "w": return .wood(hits: 1)
        case "~": return .cloud
        case "@": return .blackHole(active: true, switches: false)
        case "&": return .blackHole(active: true, switches: true)
        case "C": return .chameleon(.red, .blue)
        case "M": return .chameleon(.green, .yellow)
        case "V": return .chameleon(.purple, .orange)
        case "1": return .ghost(color: .red, solid: true)
        case "2": return .ghost(color: .blue, solid: true)
        case "3": return .ghost(color: .green, solid: true)
        case "4": return .ghost(color: .yellow, solid: true)
        case "5": return .ghost(color: .purple, solid: true)
        case "6": return .ghost(color: .orange, solid: true)
        case "D": return .duo(outer: .red, inner: .blue)
        case "E": return .duo(outer: .green, inner: .yellow)
        case "F": return .duo(outer: .purple, inner: .orange)
        case "a": return .paint(.red)
        case "s": return .paint(.blue)
        case "d": return .paint(.green)
        case "f": return .paint(.yellow)
        case "j": return .paint(.purple)
        case "h": return .paint(.orange)
        case "+": return .plusMoves(.green, 2)
        case "-": return .minusMoves(.red, 2)
        default: return nil
        }
    }

    public static func encodeToken(_ kind: BubbleKind) -> Character {
        switch kind {
        case .color(.red): return "R"
        case .color(.blue): return "B"
        case .color(.green): return "G"
        case .color(.yellow): return "Y"
        case .color(.purple): return "P"
        case .color(.orange): return "O"
        case .ice(.red): return "r"
        case .ice(.blue): return "b"
        case .ice(.green): return "g"
        case .ice(.yellow): return "y"
        case .ice(.purple): return "p"
        case .ice(.orange): return "o"
        case .stone: return "#"
        case .lightning: return "*"
        case .bomb: return "X"
        case let .wood(hits): return hits >= 2 ? "W" : "w"
        case .cloud: return "~"
        case let .blackHole(_, switches): return switches ? "&" : "@"
        case .chameleon(.red, _): return "C"
        case .chameleon(.green, _): return "M"
        case .chameleon(.purple, _): return "V"
        case .chameleon: return "C"
        case .ghost(.red, _): return "1"
        case .ghost(.blue, _): return "2"
        case .ghost(.green, _): return "3"
        case .ghost(.yellow, _): return "4"
        case .ghost(.purple, _): return "5"
        case .ghost(.orange, _): return "6"
        case .duo(.red, _): return "D"
        case .duo(.green, _): return "E"
        case .duo(.purple, _): return "F"
        case .duo: return "D"
        case .paint(.red): return "a"
        case .paint(.blue): return "s"
        case .paint(.green): return "d"
        case .paint(.yellow): return "f"
        case .paint(.purple): return "j"
        case .paint(.orange): return "h"
        case .plusMoves: return "+"
        case .minusMoves: return "-"
        case .rainbow, .fireball: return "R"
        }
    }

    private static func insertColors(from kind: BubbleKind, into colors: inout Set<BubbleColor>) {
        switch kind {
        case let .color(c), let .ice(c), let .ghost(c, _), let .paint(c), let .plusMoves(c, _), let .minusMoves(c, _):
            colors.insert(c)
        case let .chameleon(a, b), let .duo(a, b):
            colors.insert(a)
            colors.insert(b)
        case .stone, .rainbow, .bomb, .lightning, .fireball, .wood, .cloud, .blackHole:
            break
        }
    }
}

public struct LevelPack: Equatable, Codable, Sendable {
    public let schemaVersion: Int
    public let packId: String
    public let levels: [LevelSpec]

    public init(schemaVersion: Int = 1, packId: String, levels: [LevelSpec]) {
        self.schemaVersion = schemaVersion
        self.packId = packId
        self.levels = levels
    }
}

public enum LevelSpecLoader {
    public static let curatedPackFilename = "curated_campaign"
    private static let swiftPMBundleName = "WhiskersAndWings_WhiskersCore.bundle"

    private final class BundleToken {}

    public static func loadBundledCuratedPack() -> LevelPack? {
        var mainCandidates: [URL] = []
        if let u = Bundle.main.url(forResource: curatedPackFilename, withExtension: "json") {
            mainCandidates.append(u)
        }
        if let u = Bundle.main.url(forResource: curatedPackFilename, withExtension: "json", subdirectory: "Levels") {
            mainCandidates.append(u)
        }
        mainCandidates.append(Bundle.main.bundleURL.appendingPathComponent("\(curatedPackFilename).json"))
        for url in mainCandidates {
            if let pack = decodePack(at: url) {
                return pack
            }
        }

        // Non-trapping SwiftPM resource bundle lookup (never calls Bundle.module, which fatalErrors if absent).
        if let resourceBundle = findSwiftPMResourceBundle() {
            var moduleCandidates: [URL] = []
            if let u = resourceBundle.url(forResource: curatedPackFilename, withExtension: "json") {
                moduleCandidates.append(u)
            }
            if let u = resourceBundle.url(forResource: curatedPackFilename, withExtension: "json", subdirectory: "Resources") {
                moduleCandidates.append(u)
            }
            for url in moduleCandidates {
                if let pack = decodePack(at: url) {
                    return pack
                }
            }
        }
        return nil
    }

    private static func findSwiftPMResourceBundle() -> Bundle? {
        let searchRoots: [URL] = [
            Bundle.main.resourceURL,
            Bundle.main.bundleURL,
            Bundle(for: BundleToken.self).bundleURL.deletingLastPathComponent(),
            Bundle(for: BundleToken.self).bundleURL,
        ].compactMap { $0 }

        for root in searchRoots {
            let candidate = root.appendingPathComponent(swiftPMBundleName)
            if let bundle = Bundle(url: candidate) {
                return bundle
            }
        }
        return Bundle.allBundles.first { $0.bundleURL.lastPathComponent == swiftPMBundleName }
    }

    private static func decodePack(at url: URL) -> LevelPack? {
        guard let data = try? Data(contentsOf: url),
              let pack = try? JSONDecoder().decode(LevelPack.self, from: data),
              pack.schemaVersion == 1 else {
            return nil
        }
        return pack
    }
}
