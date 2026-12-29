import Foundation

/// Deterministic infinite Sanctuary Chapter generator (`Stage 31…∞`).
/// Produces 10-stage chapters cycling the 3 worlds with 8 sculpted silhouettes,
/// progressive obstacle variety, and `LevelValidator` verification.
public enum InfiniteLevelGenerator {
    public static func chapterNumber(for stageId: Int) -> Int {
        ((max(1, stageId) - 1) / 10) + 1
    }

    public static func world(for stageId: Int) -> WorldTheme {
        let chapterIndex = (chapterNumber(for: stageId) - 1) % WorldTheme.allCases.count
        return WorldTheme(rawValue: chapterIndex) ?? .redPandaGrove
    }

    public static func stage(id: Int) -> StageDefinition {
        let safeId = max(31, id)
        let chapter = chapterNumber(for: safeId)
        let stageInWorld = ((safeId - 1) % 10) + 1
        let theme = world(for: safeId)
        var rng = DeterministicRNG(seed: 0x1AF1_17E0_0000_0000 ^ UInt64(safeId) &* 0x9E37_79B9_7F4A_7C15)

        let silhouettes = [
            "Bamboo Arch", "Twin Pillars", "Diamond Lattice", "Canopy Waves",
            "Lantern Chandelier", "Cloud Islands", "Moss Vault", "Chevron Cascade",
        ]
        let shapeIdx = (safeId - 31) % silhouettes.count
        let name = "Ch. \(chapter) · \(silhouettes[shapeIdx])"
        let rowCount = 19 + (safeId % 5) // 19...23 rows (maxRow 18...22)
        let colorCount = min(6, 4 + (chapter - 1) / 2)
        let palette = Array(BubbleColor.allCases.prefix(colorCount))

        var grid = HexGrid(parityOffset: 0)
        for row in 0..<rowCount {
            let cols = grid.columnCount(forRow: row)
            var rowColors = Array(repeating: palette[0], count: cols)
            for col in 0...((cols - 1) / 2) {
                let c: BubbleColor
                if col > 0 && rng.nextInt(upperBound: 100) < 40 {
                    c = rowColors[col - 1]
                } else {
                    c = palette[rng.nextInt(upperBound: palette.count)]
                }
                rowColors[col] = c
                rowColors[cols - 1 - col] = c
            }

            for col in 0..<cols {
                let include = shouldPopulate(shape: shapeIdx, row: row, col: col, cols: cols, rowCount: rowCount)
                guard include else { continue }
                let kind = pickTile(
                    row: row,
                    col: col,
                    cols: cols,
                    baseColor: rowColors[col],
                    palette: palette,
                    stageId: safeId,
                    rng: &rng
                )
                grid.set(kind, at: HexCoord(row: row, col: col))
            }
        }

        // Guarantee row 0 anchor across at least middle & edges and prune any floating pieces.
        for anchorCol in [1, 3, 5, 7, 9] where grid.bubble(at: HexCoord(row: 0, col: anchorCol)) == nil {
            grid.set(.color(palette[anchorCol % palette.count]), at: HexCoord(row: 0, col: anchorCol))
        }
        // Guarantee no unbreakable row-0 blockers on Clear-All / Clear-Top-Row stages.
        for col in 0..<grid.columnCount(forRow: 0) {
            let coord = HexCoord(row: 0, col: col)
            if let k = grid.bubble(at: coord) {
                switch k {
                case .stone, .blackHole:
                    grid.set(.color(palette[col % palette.count]), at: coord)
                default:
                    break
                }
            }
        }
        for f in grid.floatingCoords() {
            grid.remove(at: f)
        }

        // Rotate objectives: clearAll, rescueLanterns, clearTopRow
        let objective: StageObjective
        switch stageInWorld {
        case 3, 7:
            let targets = [HexCoord(row: 0, col: 1), HexCoord(row: 0, col: 5), HexCoord(row: 0, col: 9)].filter {
                if let k = grid.bubble(at: $0), k != .stone { return true }
                return false
            }
            objective = targets.isEmpty ? .clearAll : .rescueLanterns(coords: Set(targets))
        case 5:
            objective = .clearTopRow
        default:
            objective = .clearAll
        }

        let shotBudget = 32 + min(14, (grid.cells.count / 24))
        let ceilingMixIn: Int? = (stageInWorld == 10) ? 8 : nil
        let cellCount = max(20, grid.cells.count)
        let s1 = ((max(1500, cellCount * 12) + 99) / 100) * 100
        let s2 = max(s1 + 1500, ((max(4000, cellCount * 32) + 99) / 100) * 100)
        let s3 = max(s2 + 2000, ((max(7000, cellCount * 55) + 99) / 100) * 100)

        let candidate = StageDefinition(
            id: safeId,
            world: theme,
            stageInWorld: stageInWorld,
            name: name,
            shotsPerCeilingDrop: ceilingMixIn ?? 9,
            allowSpecials: true,
            specialProbability: min(0.16, 0.10 + Double(chapter) * 0.005),
            parShots: max(22, shotBudget - 6),
            initialParity: 0,
            layout: grid.cells,
            palette: palette,
            objective: objective,
            shotBudget: shotBudget,
            ceilingDropInterval: ceilingMixIn,
            starThresholds: [s1, s2, s3]
        )
        if LevelValidator.validate(candidate).isEmpty {
            return candidate
        }
        // Safe anchored fallback
        var fallback: [HexCoord: BubbleKind] = [:]
        for r in 0..<18 {
            let maxC = (r % 2 == 1) ? HexGrid.oddRowColumns : HexGrid.evenRowColumns
            for c in 0..<maxC {
                fallback[HexCoord(row: r, col: c)] = .color(palette[(r + c) % palette.count])
            }
        }
        return StageDefinition(
            id: safeId,
            world: theme,
            stageInWorld: stageInWorld,
            name: name,
            shotsPerCeilingDrop: 9,
            allowSpecials: true,
            specialProbability: 0.12,
            parShots: 30,
            layout: fallback,
            palette: palette,
            objective: .clearAll,
            shotBudget: 36,
            ceilingDropInterval: nil,
            starThresholds: [2200, 5800, 9800]
        )
    }

    private static func shouldPopulate(shape: Int, row: Int, col: Int, cols: Int, rowCount: Int) -> Bool {
        if row == 0 { return true }
        let distCenter = abs(Double(col) - Double(cols - 1) * 0.5)
        switch shape {
        case 0: // Arch
            return !(row >= 3 && row <= 8 && distCenter < 1.8)
        case 1: // Twin Pillars
            return !(row >= 2 && row < rowCount - 3 && distCenter < 1.1)
        case 2: // Diamond Lattice
            return (row + col) % 7 != 0 || row < 2
        case 3: // Canopy Waves
            return row < rowCount - 2 || distCenter < 3.6
        case 4: // Chandelier
            return row < 3 || distCenter <= Double(rowCount - row) * 0.55 + 1.5
        case 5: // Cloud Islands
            return row < 4 || ((row - 4) % 5 != 0) || distCenter < 2.5
        case 6: // Moss Vault
            return !(row >= 4 && row <= 9 && col >= 2 && col <= cols - 3 && (col % 4 == 0))
        default: // Chevron Cascade
            return row < rowCount - 1 || distCenter < 3.0
        }
    }

    private static func pickTile(
        row: Int,
        col: Int,
        cols: Int,
        baseColor: BubbleColor,
        palette: [BubbleColor],
        stageId: Int,
        rng: inout DeterministicRNG
    ) -> BubbleKind {
        if row == 0 {
            return (col == 5 && stageId % 4 == 0) ? .plusMoves(baseColor, 2) : .color(baseColor)
        }
        let roll = rng.nextInt(upperBound: 100)
        if roll < 3 { return .bomb }
        if roll < 6 { return .lightning }
        if roll < 9 { return .wood(hits: (stageId % 2 == 0) ? 2 : 1) }
        if roll < 12 && row >= 3 && row <= 12 { return .cloud }
        if roll < 14 && row >= 3 && row <= 13 && col > 1 && col < cols - 2 {
            return .blackHole(active: true, switches: stageId % 2 == 0)
        }
        if roll < 17 { return .ghost(color: baseColor, solid: true) }
        if roll < 20 {
            let inner = palette[(palette.firstIndex(of: baseColor).map { $0 + 1 } ?? 1) % palette.count]
            return .duo(outer: baseColor, inner: inner)
        }
        if roll < 23 { return .paint(baseColor) }
        if roll < 26 { return .plusMoves(baseColor, 2) }
        if roll < 28 && row >= 4 { return .minusMoves(baseColor, 2) }
        if roll < 31 { return .ice(baseColor) }
        if roll < 34 {
            let alt = palette[(palette.firstIndex(of: baseColor).map { $0 + 1 } ?? 1) % palette.count]
            return .chameleon(baseColor, alt)
        }
        if roll < 37 && row >= 2 && col > 0 && col < cols - 1 { return .stone }
        return .color(baseColor)
    }
}
