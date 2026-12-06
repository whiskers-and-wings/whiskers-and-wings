import Foundation

/// 30 handcrafted, ceiling-anchored Puzzle stages across 3 themed worlds.
/// Layout legend:
///   R = Red, B = Blue, G = Green, Y = Yellow, P = Purple, O = Orange, # = Iron/Stone, . = Empty
/// Even rows take up to 8 symbols; odd rows take up to 7 symbols.
public enum StageCatalog {
    public static let stages: [StageDefinition] = buildAllStages()

    public static func stage(id: Int) -> StageDefinition? {
        guard id >= 1 && id <= stages.count else { return nil }
        return stages[id - 1]
    }

    public static func stages(in world: WorldTheme) -> [StageDefinition] {
        stages.filter { $0.world == world }
    }

    private static func makeStage(
        id: Int,
        world: WorldTheme,
        name: String,
        shotsPerCeilingDrop: Int,
        allowSpecials: Bool,
        specialProbability: Double,
        parShots: Int,
        rows: [String]
    ) -> StageDefinition {
        var layout: [HexCoord: BubbleKind] = [:]
        var usedColors = Set<BubbleColor>()

        for (rowIndex, rawRow) in rows.enumerated() {
            let tokens = rawRow.filter { !$0.isWhitespace }
            let maxCols = (rowIndex % 2 == 1) ? HexGrid.oddRowColumns : HexGrid.evenRowColumns
            precondition(tokens.count <= maxCols, "Stage \(id) row \(rowIndex) has \(tokens.count) tokens; max is \(maxCols)")
            for (colIndex, ch) in tokens.enumerated() {
                let kind: BubbleKind?
                switch ch {
                case "R": kind = .color(.red)
                case "B": kind = .color(.blue)
                case "G": kind = .color(.green)
                case "Y": kind = .color(.yellow)
                case "P": kind = .color(.purple)
                case "O": kind = .color(.orange)
                case "#": kind = .stone
                default: kind = nil
                }
                if let kind {
                    layout[HexCoord(row: rowIndex, col: colIndex)] = kind
                    if case let .color(color) = kind {
                        usedColors.insert(color)
                    }
                }
            }
        }

        let palette = BubbleColor.allCases.filter { usedColors.contains($0) }
        let stageInWorld = ((id - 1) % 10) + 1
        return StageDefinition(
            id: id,
            world: world,
            stageInWorld: stageInWorld,
            name: name,
            shotsPerCeilingDrop: shotsPerCeilingDrop,
            allowSpecials: allowSpecials,
            specialProbability: specialProbability,
            parShots: parShots,
            initialParity: 0,
            layout: layout,
            palette: palette
        )
    }

    private static func buildAllStages() -> [StageDefinition] {
        [
            // =========================================================================
            // WORLD 1: COASTAL GLASS (Stages 1–10) — 3 to 4 colors, clean drops & banks
            // =========================================================================
            makeStage(
                id: 1, world: .coastalGlass, name: "First Ripple",
                shotsPerCeilingDrop: 10, allowSpecials: false, specialProbability: 0.0, parShots: 9,
                rows: [
                    "RRBBGGRR",
                    "RBBGGRR",
                    "..BGGB..",
                    "..BGG..",
                ]
            ),
            makeStage(
                id: 2, world: .coastalGlass, name: "Twin Anchors",
                shotsPerCeilingDrop: 10, allowSpecials: false, specialProbability: 0.0, parShots: 11,
                rows: [
                    "RR....BB",
                    "RR...BB",
                    ".GG..GG.",
                    ".YG..GY",
                    "..Y..Y..",
                ]
            ),
            makeStage(
                id: 3, world: .coastalGlass, name: "Glass Curtain",
                shotsPerCeilingDrop: 9, allowSpecials: false, specialProbability: 0.0, parShots: 12,
                rows: [
                    "GGRRBBRR",
                    "GRRBBGG",
                    "BBRRGGBB",
                    ".YYRRYY",
                ]
            ),
            makeStage(
                id: 4, world: .coastalGlass, name: "Sea Arch",
                shotsPerCeilingDrop: 9, allowSpecials: false, specialProbability: 0.0, parShots: 13,
                rows: [
                    "BBYYYYBB",
                    "BYY..YY",
                    "RR....RR",
                    "RG...GR",
                    "GG....GG",
                ]
            ),
            makeStage(
                id: 5, world: .coastalGlass, name: "Chandelier",
                shotsPerCeilingDrop: 9, allowSpecials: true, specialProbability: 0.06, parShots: 12,
                rows: [
                    "..RRRR..",
                    "..BBBB.",
                    ".GGYYGG.",
                    ".GYRRYG",
                    "..RYYR..",
                ]
            ),
            makeStage(
                id: 6, world: .coastalGlass, name: "Tide Pools",
                shotsPerCeilingDrop: 8, allowSpecials: true, specialProbability: 0.07, parShots: 14,
                rows: [
                    "RRGGBBYY",
                    "RGGBBYY",
                    "GGBBYYRR",
                    "GBBYYRR",
                    ".BBYYRR.",
                ]
            ),
            makeStage(
                id: 7, world: .coastalGlass, name: "Bank Corridor",
                shotsPerCeilingDrop: 8, allowSpecials: true, specialProbability: 0.07, parShots: 13,
                rows: [
                    "YYYYBBBB",
                    "YYY.BBB",
                    "RR....GG",
                    "RG...GR",
                    "GG....RR",
                    ".B....Y",
                ]
            ),
            makeStage(
                id: 8, world: .coastalGlass, name: "Coral Crown",
                shotsPerCeilingDrop: 8, allowSpecials: true, specialProbability: 0.08, parShots: 15,
                rows: [
                    "R.B.G.Y.",
                    "RRBBGGY",
                    "GGRRYYBB",
                    "GRRYYBB",
                    ".YBGGRY.",
                ]
            ),
            makeStage(
                id: 9, world: .coastalGlass, name: "Driftwood",
                shotsPerCeilingDrop: 8, allowSpecials: true, specialProbability: 0.08, parShots: 15,
                rows: [
                    "BBGGRRBB",
                    "BGGRRBB",
                    ".YYBBYY.",
                    "..GGRR.",
                    ".RRYYGG.",
                    "..BYYB.",
                ]
            ),
            makeStage(
                id: 10, world: .coastalGlass, name: "Lighthouse",
                shotsPerCeilingDrop: 7, allowSpecials: true, specialProbability: 0.09, parShots: 16,
                rows: [
                    "RRYYYYRR",
                    "RYYYYRR",
                    "GGBBBBGG",
                    "GB.BB.G",
                    ".R.GG.R.",
                    "..YBBY.",
                ]
            ),

            // =========================================================================
            // WORLD 2: PRISM CAVERN (Stages 11–20) — 5 to 6 colors, Stone blockers
            // =========================================================================
            makeStage(
                id: 11, world: .prismCavern, name: "First Iron",
                shotsPerCeilingDrop: 8, allowSpecials: true, specialProbability: 0.10, parShots: 14,
                rows: [
                    "RRP##PRR",
                    "RPP..PP",
                    "BBG##GBB",
                    ".BGGGB.",
                    "..YYYY..",
                ]
            ),
            makeStage(
                id: 12, world: .prismCavern, name: "Hanging Stones",
                shotsPerCeilingDrop: 8, allowSpecials: true, specialProbability: 0.10, parShots: 13,
                rows: [
                    "GG.BB.PP",
                    "G..BB.P",
                    "##.##.##",
                    "RR.Y.RR",
                    ".R.YY.R",
                ]
            ),
            makeStage(
                id: 13, world: .prismCavern, name: "Crystal Ribs",
                shotsPerCeilingDrop: 8, allowSpecials: true, specialProbability: 0.10, parShots: 16,
                rows: [
                    "PPBBRRGG",
                    "PB#RR#G",
                    "YYPBBGYY",
                    "Y#PBB#Y",
                    ".OORROO.",
                ]
            ),
            makeStage(
                id: 14, world: .prismCavern, name: "Keystone",
                shotsPerCeilingDrop: 7, allowSpecials: true, specialProbability: 0.11, parShots: 15,
                rows: [
                    "OOYYYYOO",
                    "O#YYYY#",
                    "PPB##BPP",
                    "PBB..BB",
                    ".GGRRGG.",
                    "..GRRG.",
                ]
            ),
            makeStage(
                id: 15, world: .prismCavern, name: "Prism Bridge",
                shotsPerCeilingDrop: 7, allowSpecials: true, specialProbability: 0.11, parShots: 16,
                rows: [
                    "RRBBBBGG",
                    "RBBBBGG",
                    "##PPPP##",
                    ".YYOOYY",
                    ".GGRRGG.",
                    "..PB.BP",
                ]
            ),
            makeStage(
                id: 16, world: .prismCavern, name: "Stalactites",
                shotsPerCeilingDrop: 7, allowSpecials: true, specialProbability: 0.11, parShots: 17,
                rows: [
                    "R.B.G.Y.",
                    "R.B.G.Y",
                    "P.O.R.B.",
                    "#.O.#.B",
                    "G.P.Y.O.",
                    "G.P.Y.O",
                ]
            ),
            makeStage(
                id: 17, world: .prismCavern, name: "Iron Gate",
                shotsPerCeilingDrop: 7, allowSpecials: true, specialProbability: 0.12, parShots: 16,
                rows: [
                    "PPGGGGPP",
                    "P#GGGG#",
                    "RR#OO#RR",
                    "RB.OO.B",
                    ".BBYYBB.",
                    "..Y##Y.",
                ]
            ),
            makeStage(
                id: 18, world: .prismCavern, name: "Geode Core",
                shotsPerCeilingDrop: 7, allowSpecials: true, specialProbability: 0.12, parShots: 18,
                rows: [
                    "BBOOOOBB",
                    "BO#PP#O",
                    "GGP##PGG",
                    "G#RYYR#",
                    ".RRYYRR.",
                    "..GBBG.",
                ]
            ),
            makeStage(
                id: 19, world: .prismCavern, name: "Quartz Zigzag",
                shotsPerCeilingDrop: 6, allowSpecials: true, specialProbability: 0.12, parShots: 17,
                rows: [
                    "RRYYBBGG",
                    "#YYBBG#",
                    "PPOORRYP",
                    "P#OORR#",
                    ".GGBBPP.",
                    "..OYYO.",
                ]
            ),
            makeStage(
                id: 20, world: .prismCavern, name: "Cavern Crown",
                shotsPerCeilingDrop: 6, allowSpecials: true, specialProbability: 0.13, parShots: 18,
                rows: [
                    "OO####OO",
                    "OPRRRRP",
                    "BBP##PBB",
                    "BGGYYGG",
                    ".RR##RR.",
                    "..BPPB.",
                ]
            ),

            // =========================================================================
            // WORLD 3: DEEP COSMOS (Stages 21–30) — 6 colors, Stone vaults, tight banks
            // =========================================================================
            makeStage(
                id: 21, world: .deepCosmos, name: "Orbit Ring",
                shotsPerCeilingDrop: 6, allowSpecials: true, specialProbability: 0.12, parShots: 18,
                rows: [
                    "PPBBOOPP",
                    "PB#OO#P",
                    "GG####GG",
                    "GRRYYRR",
                    ".OYBBYO.",
                    "..GPPG.",
                ]
            ),
            makeStage(
                id: 22, world: .deepCosmos, name: "Twin Nebulae",
                shotsPerCeilingDrop: 6, allowSpecials: true, specialProbability: 0.12, parShots: 19,
                rows: [
                    "RRR..BBB",
                    "R#R..B#",
                    "GGP..PYY",
                    "G#P..P#",
                    "OOB..BRO",
                    ".OY..YR",
                ]
            ),
            makeStage(
                id: 23, world: .deepCosmos, name: "Gravity Well",
                shotsPerCeilingDrop: 6, allowSpecials: true, specialProbability: 0.13, parShots: 18,
                rows: [
                    "YYGGRRYY",
                    "Y#GGRR#",
                    "BB#PP#BB",
                    "B#O##O#",
                    ".OORRPP.",
                    "..GYYG.",
                ]
            ),
            makeStage(
                id: 24, world: .deepCosmos, name: "Asteroid Belt",
                shotsPerCeilingDrop: 6, allowSpecials: true, specialProbability: 0.13, parShots: 20,
                rows: [
                    "R#B#G#Y#",
                    "PRBGYOP",
                    "O#P#R#B#",
                    "GYOPRBG",
                    ".#Y#O#P.",
                    "..BBRR.",
                ]
            ),
            makeStage(
                id: 25, world: .deepCosmos, name: "Eclipse Vault",
                shotsPerCeilingDrop: 5, allowSpecials: true, specialProbability: 0.14, parShots: 19,
                rows: [
                    "OO####OO",
                    "O#PPPP#",
                    "RR#BB#RR",
                    "RGGYYGG",
                    ".#R##R#.",
                    "..OYYO.",
                ]
            ),
            makeStage(
                id: 26, world: .deepCosmos, name: "Comet Tail",
                shotsPerCeilingDrop: 5, allowSpecials: true, specialProbability: 0.13, parShots: 18,
                rows: [
                    "BBBBGGGG",
                    "B#RYYR#",
                    ".PP##PP.",
                    "..OOOO.",
                    ".R#GG#R.",
                    "..BBYY.",
                ]
            ),
            makeStage(
                id: 27, world: .deepCosmos, name: "Prism Lattice",
                shotsPerCeilingDrop: 5, allowSpecials: true, specialProbability: 0.14, parShots: 20,
                rows: [
                    "RRPPBBGG",
                    "#P#B#G#",
                    "YYOORRPP",
                    "#O#R#P#",
                    "BBGGYYOO",
                    ".G#Y#O.",
                ]
            ),
            makeStage(
                id: 28, world: .deepCosmos, name: "Binary Star",
                shotsPerCeilingDrop: 5, allowSpecials: true, specialProbability: 0.14, parShots: 20,
                rows: [
                    "YYYYOOOO",
                    "Y#R##B#",
                    "RPPGGPPB",
                    "R#G##G#",
                    "BBOOOOBB",
                    ".R#YY#R",
                ]
            ),
            makeStage(
                id: 29, world: .deepCosmos, name: "Event Horizon",
                shotsPerCeilingDrop: 5, allowSpecials: true, specialProbability: 0.15, parShots: 21,
                rows: [
                    "PP####PP",
                    "P#OYYO#",
                    "RR#GG#RR",
                    "B#R##R#",
                    "BBGYYGBB",
                    ".O#PP#O",
                ]
            ),
            makeStage(
                id: 30, world: .deepCosmos, name: "Grand Finale",
                shotsPerCeilingDrop: 5, allowSpecials: true, specialProbability: 0.16, parShots: 22,
                rows: [
                    "R#B##G#Y",
                    "RPBOOGY",
                    "O#P##R#B",
                    "GYYPPBB",
                    ".R####Y.",
                    "..OGGO.",
                ]
            ),
        ]
    }
}
