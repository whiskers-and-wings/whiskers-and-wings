import Foundation

/// 30 handcrafted, ceiling-anchored Puzzle stages designed for the 11×12 alternating hex grid
/// across 3 themed worlds.
/// Layout legend:
///   R = Red, B = Blue, G = Green, Y = Yellow, P = Purple, O = Orange, # = Iron/Stone, . = Empty
/// Even rows MUST have exactly 11 symbols; odd rows MUST have exactly 10 symbols.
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
            precondition(
                tokens.count == maxCols,
                "Stage \(id) row \(rowIndex) has \(tokens.count) tokens; expected exact \(maxCols)"
            )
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
            // WORLD 1: COASTAL GLASS (Stages 1–10) — 3 to 4 colors, wide drops & banks
            // Even rows: 11 chars | Odd rows: 10 chars
            // =========================================================================
            makeStage(
                id: 1, world: .coastalGlass, name: "First Ripple",
                shotsPerCeilingDrop: 10, allowSpecials: false, specialProbability: 0.0, parShots: 11,
                rows: [
                    "RRBBGGGBBRR",
                    "RBBGGGGBBR",
                    "..BBRRRBB..",
                    "...BGGB...",
                    "....GGG....",
                ]
            ),
            makeStage(
                id: 2, world: .coastalGlass, name: "Twin Anchors",
                shotsPerCeilingDrop: 10, allowSpecials: false, specialProbability: 0.0, parShots: 13,
                rows: [
                    "RRR.....BBB",
                    "RRR....BBB",
                    ".GG.....GG.",
                    ".GYY...YYG",
                    "..YYY.YYY..",
                    "...R...B..",
                ]
            ),
            makeStage(
                id: 3, world: .coastalGlass, name: "Glass Curtain",
                shotsPerCeilingDrop: 9, allowSpecials: false, specialProbability: 0.0, parShots: 15,
                rows: [
                    "RRBBGGYYRRB",
                    "RBBGGYYRBB",
                    "BBGGYYRRBBG",
                    ".GGYYRRBBG",
                    "..YYRRBBG..",
                ]
            ),
            makeStage(
                id: 4, world: .coastalGlass, name: "Sea Arch",
                shotsPerCeilingDrop: 9, allowSpecials: false, specialProbability: 0.0, parShots: 15,
                rows: [
                    "BBBYYYYYBBB",
                    "BBYYYYYYBB",
                    "RR.......RR",
                    "RGG....GGR",
                    "GG.......GG",
                    ".YY.....YY",
                ]
            ),
            makeStage(
                id: 5, world: .coastalGlass, name: "Chandelier",
                shotsPerCeilingDrop: 9, allowSpecials: true, specialProbability: 0.06, parShots: 14,
                rows: [
                    "R...RRR...R",
                    "R...BBB..R",
                    "G..GGYGG..G",
                    "G.GYYRYYG.",
                    "..YYRRRYY..",
                    "...BYYB...",
                ]
            ),
            makeStage(
                id: 6, world: .coastalGlass, name: "Tide Pools",
                shotsPerCeilingDrop: 9, allowSpecials: true, specialProbability: 0.07, parShots: 16,
                rows: [
                    "RRR.BBB.GGG",
                    "RR..BB..GG",
                    "YYY.RRR.BBB",
                    "YY..RR..BB",
                    ".GGGYYYRRR.",
                    "..GGYYRR..",
                ]
            ),
            makeStage(
                id: 7, world: .coastalGlass, name: "Bank Corridor",
                shotsPerCeilingDrop: 8, allowSpecials: true, specialProbability: 0.07, parShots: 16,
                rows: [
                    "YYYYBBBBGGG",
                    "YYY.BBB.GG",
                    "RR.......RR",
                    "RGG....GGR",
                    "GG.......GG",
                    "BB......BB",
                    ".YY.....YY.",
                ]
            ),
            makeStage(
                id: 8, world: .coastalGlass, name: "Coral Crown",
                shotsPerCeilingDrop: 8, allowSpecials: true, specialProbability: 0.08, parShots: 17,
                rows: [
                    "R.B.G.Y.R.B",
                    "RRBBGGYYRR",
                    "GGRRYYBBRRG",
                    "GRRYYBBRRG",
                    ".YBGGRYBBY.",
                    "..BGGYYBB.",
                ]
            ),
            makeStage(
                id: 9, world: .coastalGlass, name: "Driftwood",
                shotsPerCeilingDrop: 8, allowSpecials: true, specialProbability: 0.08, parShots: 18,
                rows: [
                    "BBGGRRYYBBG",
                    "BGGRRYYBBG",
                    ".YYBBGGRRY.",
                    "..BBGGRRY.",
                    ".RRYYBBGGR.",
                    "..YYBBGGR.",
                    "...BBRRG...",
                ]
            ),
            makeStage(
                id: 10, world: .coastalGlass, name: "Lighthouse",
                shotsPerCeilingDrop: 8, allowSpecials: true, specialProbability: 0.09, parShots: 19,
                rows: [
                    "RRYYYYYYYRR",
                    "RYYYYYYYYR",
                    "GGBBB.BBBGG",
                    "GB..B.B..G",
                    ".R..GGG..R.",
                    "...YBBBY..",
                    "....RRR....",
                ]
            ),

            // =========================================================================
            // WORLD 2: PRISM CAVERN (Stages 11–20) — 5 to 6 colors, Stone blockers
            // Even rows: 11 chars | Odd rows: 10 chars
            // =========================================================================
            makeStage(
                id: 11, world: .prismCavern, name: "First Iron",
                shotsPerCeilingDrop: 8, allowSpecials: true, specialProbability: 0.10, parShots: 16,
                rows: [
                    "RRPP###PPRR",
                    "RPP.....PP",
                    "BBGG###GGBB",
                    ".BGG...GGB",
                    "..YYYYYYY..",
                    "...BBRBB..",
                ]
            ),
            makeStage(
                id: 12, world: .prismCavern, name: "Hanging Stones",
                shotsPerCeilingDrop: 8, allowSpecials: true, specialProbability: 0.10, parShots: 16,
                rows: [
                    "GGG.BBB.PPP",
                    "GG..BB..PP",
                    "###.###.###",
                    "RR..YY..RR",
                    ".R..YY..R..",
                    "....GG....",
                ]
            ),
            makeStage(
                id: 13, world: .prismCavern, name: "Crystal Ribs",
                shotsPerCeilingDrop: 8, allowSpecials: true, specialProbability: 0.10, parShots: 18,
                rows: [
                    "PPBBRRRBBPP",
                    "PB#RRRR#BP",
                    "YYPBBGBBPYY",
                    "Y#PBBGBB#Y",
                    ".OORRRRRRO.",
                    "..GGOOGGG.",
                ]
            ),
            makeStage(
                id: 14, world: .prismCavern, name: "Keystone",
                shotsPerCeilingDrop: 7, allowSpecials: true, specialProbability: 0.11, parShots: 18,
                rows: [
                    "OOYYYYYYYOO",
                    "O#YYYYYY#O",
                    "PPBB###BBPP",
                    "PBB.....BB",
                    ".GGRRRRRGG.",
                    "..GRRYRRG.",
                    "...BBPBB...",
                ]
            ),
            makeStage(
                id: 15, world: .prismCavern, name: "Prism Bridge",
                shotsPerCeilingDrop: 7, allowSpecials: true, specialProbability: 0.11, parShots: 19,
                rows: [
                    "RRBBBBBBBRR",
                    "RBBBBBBBBR",
                    "###PPPPP###",
                    ".YYOOOOOYY",
                    ".GGRRRRRGG.",
                    "..PBB.BBP.",
                    "...YY.YY...",
                ]
            ),
            makeStage(
                id: 16, world: .prismCavern, name: "Stalactites",
                shotsPerCeilingDrop: 7, allowSpecials: true, specialProbability: 0.11, parShots: 19,
                rows: [
                    "R.B.G.Y.P.O",
                    "R.B.G.Y.PO",
                    "P.O.R.B.G.Y",
                    "#.O.#.B.#Y",
                    "G.P.Y.O.R.B",
                    "G.P.Y.O.RB",
                    ".R.B.G.Y.P.",
                ]
            ),
            makeStage(
                id: 17, world: .prismCavern, name: "Iron Gate",
                shotsPerCeilingDrop: 7, allowSpecials: true, specialProbability: 0.12, parShots: 19,
                rows: [
                    "PPGGGGGGGPP",
                    "P#GGGGGG#P",
                    "RR#OOOOO#RR",
                    "RB..OOO..B",
                    ".BBYYYYYBB.",
                    "..YY###YY.",
                    "...PPPPP...",
                ]
            ),
            makeStage(
                id: 18, world: .prismCavern, name: "Geode Core",
                shotsPerCeilingDrop: 7, allowSpecials: true, specialProbability: 0.12, parShots: 20,
                rows: [
                    "BBOOOOOOOBB",
                    "BO#PPPPP#O",
                    "GGPP###PPGG",
                    "G#RRYYYRR#",
                    ".RRYYYYYRR.",
                    "..GBBBBBG.",
                    "...OOPOO...",
                ]
            ),
            makeStage(
                id: 19, world: .prismCavern, name: "Quartz Zigzag",
                shotsPerCeilingDrop: 7, allowSpecials: true, specialProbability: 0.12, parShots: 20,
                rows: [
                    "RRYYBBGGRRY",
                    "#YYBBGGRR#",
                    "PPOORRYYPPO",
                    "P#OORRYYP#",
                    ".GGBBPPOOG.",
                    "..BBPPOO..",
                    "...YRRYY...",
                ]
            ),
            makeStage(
                id: 20, world: .prismCavern, name: "Cavern Crown",
                shotsPerCeilingDrop: 6, allowSpecials: true, specialProbability: 0.13, parShots: 21,
                rows: [
                    "OO#######OO",
                    "OPRRRRRRPO",
                    "BBPP###PPBB",
                    "BGGYYYYGGB",
                    ".RRR###RRR.",
                    "..BBPPPBB.",
                    "...GGOGG...",
                ]
            ),

            // =========================================================================
            // WORLD 3: DEEP COSMOS (Stages 21–30) — 6 colors, Stone vaults, tight banks
            // Even rows: 11 chars | Odd rows: 10 chars
            // =========================================================================
            makeStage(
                id: 21, world: .deepCosmos, name: "Orbit Ring",
                shotsPerCeilingDrop: 6, allowSpecials: true, specialProbability: 0.12, parShots: 21,
                rows: [
                    "PPBBOOOOBBP",
                    "PB#OOOO#BP",
                    "GG######GGG",
                    "GRRYYYYRRG",
                    ".OYYBBBYYO.",
                    "..GGPPPGG.",
                    "...RRRRR...",
                ]
            ),
            makeStage(
                id: 22, world: .deepCosmos, name: "Twin Nebulae",
                shotsPerCeilingDrop: 6, allowSpecials: true, specialProbability: 0.12, parShots: 21,
                rows: [
                    "RRRR...BBBB",
                    "R#RR...BB#",
                    "GGPP...PPYY",
                    "G#PP...PP#",
                    "OOBB...BRRO",
                    ".OYY...YYR",
                    "..GG...GG..",
                ]
            ),
            makeStage(
                id: 23, world: .deepCosmos, name: "Gravity Well",
                shotsPerCeilingDrop: 6, allowSpecials: true, specialProbability: 0.13, parShots: 21,
                rows: [
                    "YYGGRRRGGYY",
                    "Y#GGRRRGG#",
                    "BB#PPPPP#BB",
                    "B#OO###OO#",
                    ".OORRRRRPP.",
                    "..GGYYYGG.",
                    "...BBPBB...",
                ]
            ),
            makeStage(
                id: 24, world: .deepCosmos, name: "Asteroid Belt",
                shotsPerCeilingDrop: 6, allowSpecials: true, specialProbability: 0.13, parShots: 22,
                rows: [
                    "R#B#G#Y#P#O",
                    "PRBGYOPRBG",
                    "O#P#R#B#G#Y",
                    "GYOPRBGYOP",
                    ".#Y#O#P#R#.",
                    "..BBRRGG..",
                    "...PPYYP...",
                ]
            ),
            makeStage(
                id: 25, world: .deepCosmos, name: "Eclipse Vault",
                shotsPerCeilingDrop: 6, allowSpecials: true, specialProbability: 0.14, parShots: 22,
                rows: [
                    "OO#######OO",
                    "O#PPPPPP#O",
                    "RR#BBBBB#RR",
                    "RGGYYYYGGR",
                    ".#RR###RR#.",
                    "..OOYYYOO.",
                    "...GGPGG...",
                ]
            ),
            makeStage(
                id: 26, world: .deepCosmos, name: "Comet Tail",
                shotsPerCeilingDrop: 6, allowSpecials: true, specialProbability: 0.13, parShots: 21,
                rows: [
                    "BBBBGGGGGGG",
                    "B#RRYYYYR#",
                    ".PPP###PPP.",
                    "..OOOOOOO.",
                    ".RR#GGG#RR.",
                    "..BBYYYBB.",
                    "...PPOPP...",
                ]
            ),
            makeStage(
                id: 27, world: .deepCosmos, name: "Prism Lattice",
                shotsPerCeilingDrop: 5, allowSpecials: true, specialProbability: 0.14, parShots: 23,
                rows: [
                    "RRPPBBGGRRP",
                    "#P#B#G#R#P",
                    "YYOORRPPYYO",
                    "#O#R#P#Y#O",
                    "BBGGYYOOBBG",
                    ".G#Y#O#B#G",
                    "..RROOPPR..",
                ]
            ),
            makeStage(
                id: 28, world: .deepCosmos, name: "Binary Star",
                shotsPerCeilingDrop: 5, allowSpecials: true, specialProbability: 0.14, parShots: 23,
                rows: [
                    "YYYYYOOOOOO",
                    "Y#RR###BB#",
                    "RPPPGGGPPPB",
                    "R#GG###GG#",
                    "BBOOOOOOOBB",
                    ".RR#YYY#RR",
                    "..PPGGGPP..",
                ]
            ),
            makeStage(
                id: 29, world: .deepCosmos, name: "Event Horizon",
                shotsPerCeilingDrop: 5, allowSpecials: true, specialProbability: 0.15, parShots: 24,
                rows: [
                    "PP#######PP",
                    "P#OOYYYOO#",
                    "RR#GGGGG#RR",
                    "B#RR###RR#",
                    "BBGGYYYGGGB",
                    ".OO#PPP#OO",
                    "..RRBBBRR..",
                ]
            ),
            makeStage(
                id: 30, world: .deepCosmos, name: "Grand Finale",
                shotsPerCeilingDrop: 5, allowSpecials: true, specialProbability: 0.16, parShots: 25,
                rows: [
                    "R#B###G###Y",
                    "RPBOOGYRPB",
                    "O#P###R###B",
                    "GYYPPBBGYY",
                    ".RR#####YY.",
                    "..OOGGGGO.",
                    "...BBPPB...",
                ]
            ),
        ]
    }
}
