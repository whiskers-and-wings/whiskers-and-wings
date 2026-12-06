import Foundation

/// 30 handcrafted, ceiling-anchored Puzzle stages designed for the tall 11×19 alternating hex grid
/// (each stage starts 10–12 rows deep, leaving 7–9 empty rows of open firing/bouncing space below).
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
            // WORLD 1: COASTAL GLASS (Stages 1–10) — 10–11 rows deep, 3–4 colors
            // Even rows: 11 chars | Odd rows: 10 chars
            // =========================================================================
            makeStage(
                id: 1, world: .coastalGlass, name: "First Ripple",
                shotsPerCeilingDrop: 10, allowSpecials: false, specialProbability: 0.0, parShots: 16,
                rows: [
                    "RRBBGGGBBRR",
                    "RRBBGGBBRR",
                    "GGRRBBBRRGG",
                    "GGRRBBBRGG",
                    "BBGGRRRGGBB",
                    ".BGGRRRGGB",
                    "..GGBBBGG..",
                    "..GBBRRBG.",
                    "...BRRRB...",
                    "....GGG...",
                ]
            ),
            makeStage(
                id: 2, world: .coastalGlass, name: "Twin Anchors",
                shotsPerCeilingDrop: 10, allowSpecials: false, specialProbability: 0.0, parShots: 18,
                rows: [
                    "RRRR...BBBB",
                    "RRR....BBB",
                    "GGG.....GGG",
                    "GGY....YGG",
                    "YYYY...YYYY",
                    "RYY....YYR",
                    "RRR.....RRR",
                    ".BB....BB.",
                    ".GGG...GGG.",
                    "..YY...YY.",
                ]
            ),
            makeStage(
                id: 3, world: .coastalGlass, name: "Glass Curtain",
                shotsPerCeilingDrop: 10, allowSpecials: false, specialProbability: 0.0, parShots: 20,
                rows: [
                    "RRBBGGYYRRB",
                    "RBBGGYYRBB",
                    "BBGGYYRRBBG",
                    "BGGYYRRBBG",
                    "GGYYRRBBGGY",
                    "GYYRRBBGGY",
                    "YYRRBBGGYYR",
                    ".YRRBBGGYR",
                    "..RRBBGGY..",
                    "...RBBGG..",
                ]
            ),
            makeStage(
                id: 4, world: .coastalGlass, name: "Sea Arch",
                shotsPerCeilingDrop: 9, allowSpecials: false, specialProbability: 0.0, parShots: 20,
                rows: [
                    "BBBYYYYYBBB",
                    "BBYYYYYYBB",
                    "RRGGGGGGGRR",
                    "RGG....GGR",
                    "GG......GGG",
                    "BB......BB",
                    "BYY.....YYB",
                    "YY......YY",
                    "RRR.....RRR",
                    ".GG....GG.",
                ]
            ),
            makeStage(
                id: 5, world: .coastalGlass, name: "Chandelier",
                shotsPerCeilingDrop: 9, allowSpecials: true, specialProbability: 0.06, parShots: 19,
                rows: [
                    "RR..RRR..RR",
                    "R...BBB..R",
                    "GG..GGG..GG",
                    "G..YYYYY.G",
                    "B..YRRRY..B",
                    "..BBRRRBB.",
                    "..GGGGGGG..",
                    "..GYYYYYG.",
                    "...BBRBB...",
                    "....RRR...",
                    ".....G.....",
                ]
            ),
            makeStage(
                id: 6, world: .coastalGlass, name: "Tide Pools",
                shotsPerCeilingDrop: 9, allowSpecials: true, specialProbability: 0.07, parShots: 22,
                rows: [
                    "RRR.BBB.GGG",
                    "RR..BB..GG",
                    "YYY.RRR.BBB",
                    "YY..RR..BB",
                    "GGG.YYY.RRR",
                    "GG..YY..RR",
                    "BBBBGGGGYYY",
                    ".BBBGGGYY.",
                    "..RRYYYBB..",
                    "...RYYBB..",
                    "....GGG....",
                ]
            ),
            makeStage(
                id: 7, world: .coastalGlass, name: "Bank Corridor",
                shotsPerCeilingDrop: 9, allowSpecials: true, specialProbability: 0.07, parShots: 21,
                rows: [
                    "YYYYBBBBGGG",
                    "YYYBBBBGGG",
                    "RRR.....RRR",
                    "RGG....GGR",
                    "GG.......GG",
                    "BB......BB",
                    "BYY.....YYB",
                    "YY......YY",
                    "RR.......RR",
                    "GG......GG",
                    ".BB.....BB.",
                ]
            ),
            makeStage(
                id: 8, world: .coastalGlass, name: "Coral Crown",
                shotsPerCeilingDrop: 9, allowSpecials: true, specialProbability: 0.08, parShots: 22,
                rows: [
                    "R.B.G.Y.R.B",
                    "RRBBGGYYRR",
                    "GGRRYYBBRRG",
                    "GRRYYBBRRG",
                    "YYBBGGRRYYB",
                    "YBBGGRRYYB",
                    "BBRRGGYYBBR",
                    ".BRRGGYYBR",
                    "..GGRRYYB..",
                    "..GRRYYBG.",
                    "...BBRGG...",
                ]
            ),
            makeStage(
                id: 9, world: .coastalGlass, name: "Driftwood",
                shotsPerCeilingDrop: 8, allowSpecials: true, specialProbability: 0.08, parShots: 23,
                rows: [
                    "BBGGRRYYBBG",
                    "BGGRRYYBBG",
                    "YYBBGGRRYYB",
                    ".BBGGRRYYB",
                    "..RRYYBBGGR",
                    "..RYYBBGGR",
                    ".GGRRYYBBGG",
                    ".GRRYYBBG.",
                    "BBYYGGRRYY.",
                    ".BYYGGRRY.",
                    "..BBRRGG...",
                ]
            ),
            makeStage(
                id: 10, world: .coastalGlass, name: "Lighthouse",
                shotsPerCeilingDrop: 8, allowSpecials: true, specialProbability: 0.09, parShots: 24,
                rows: [
                    "RRYYYYYYYRR",
                    "RYYYYYYYYR",
                    "GGBBB.BBBGG",
                    "GBB.B.BBBG",
                    "RR..GGG..RR",
                    "R..GYYYG.R",
                    "B..BBRBB..B",
                    "...BBRBB..",
                    "...GGGGG...",
                    "...GYYYG..",
                    "....RRR....",
                ]
            ),

            // =========================================================================
            // WORLD 2: PRISM CAVERN (Stages 11–20) — 11–12 rows deep, 5–6 colors + Stone
            // Even rows: 11 chars | Odd rows: 10 chars
            // =========================================================================
            makeStage(
                id: 11, world: .prismCavern, name: "First Iron",
                shotsPerCeilingDrop: 9, allowSpecials: true, specialProbability: 0.10, parShots: 23,
                rows: [
                    "RRPP###PPRR",
                    "RPP.....PP",
                    "BBGG###GGBB",
                    "BGG.....GB",
                    "YYPPRRRPPYY",
                    "YPPRRRRRPY",
                    "GGPP###PPGG",
                    ".GGBBBBBGG",
                    "..YYYYYYY..",
                    "..BBRRRBB.",
                    "...GGGGG...",
                ]
            ),
            makeStage(
                id: 12, world: .prismCavern, name: "Hanging Stones",
                shotsPerCeilingDrop: 9, allowSpecials: true, specialProbability: 0.10, parShots: 22,
                rows: [
                    "GGG.BBB.PPP",
                    "GG..BB..PP",
                    "###.###.###",
                    "RR..YY..RR",
                    "RRR.YYY.RRR",
                    "BB..GG..BB",
                    "BBB.GGG.BBB",
                    "PP..RR..PP",
                    "###.###.###",
                    ".YY.GG.YY.",
                    "..Y.GG.Y...",
                ]
            ),
            makeStage(
                id: 13, world: .prismCavern, name: "Crystal Ribs",
                shotsPerCeilingDrop: 8, allowSpecials: true, specialProbability: 0.10, parShots: 25,
                rows: [
                    "PPBBRRRBBPP",
                    "PB#RRRR#BP",
                    "YYPBBGBBPYY",
                    "Y#PBBGBB#Y",
                    "OORRRRRRROO",
                    "O#GGGGGG#O",
                    "BBPPYYYYPBB",
                    "B#PYYYYP#B",
                    ".GGOORROOG.",
                    "..BBPPPBB.",
                    "...YYYYY...",
                ]
            ),
            makeStage(
                id: 14, world: .prismCavern, name: "Keystone",
                shotsPerCeilingDrop: 8, allowSpecials: true, specialProbability: 0.11, parShots: 25,
                rows: [
                    "OOYYYYYYYOO",
                    "O#YYYYYY#O",
                    "PPBB###BBPP",
                    "PBB.....BB",
                    "GGRRRRRRRGG",
                    "GRR.###.RG",
                    "BBPP...PPBB",
                    "BPPYYYYPPB",
                    ".OOYYYYYOO.",
                    "..GGRRRGG.",
                    "...BBPBB...",
                ]
            ),
            makeStage(
                id: 15, world: .prismCavern, name: "Prism Bridge",
                shotsPerCeilingDrop: 8, allowSpecials: true, specialProbability: 0.11, parShots: 26,
                rows: [
                    "RRBBBBBBBRR",
                    "RBBBBBBBBR",
                    "###PPPPP###",
                    "GYYOOOOOYY",
                    "GGGRRRRRGGG",
                    "GGPBB.BBPG",
                    "YY.YY.YY.YY",
                    ".O.BB.BB.O",
                    ".PP##.##PP.",
                    "..RR...RR.",
                    "...GGGGG...",
                ]
            ),
            makeStage(
                id: 16, world: .prismCavern, name: "Stalactites",
                shotsPerCeilingDrop: 8, allowSpecials: true, specialProbability: 0.11, parShots: 25,
                rows: [
                    "R.B.G.Y.P.O",
                    "R.B.G.Y.PO",
                    "P.O.R.B.G.Y",
                    "#.O.#.B.#Y",
                    "G.P.Y.O.R.B",
                    "G.P.Y.O.RB",
                    "R.B.G.Y.P.O",
                    "#.B.#.Y.#O",
                    "O.P.R.G.B.Y",
                    "O.P.R.G.BY",
                    ".R.B.G.Y.P.",
                    ".R.B.G.Y.P",
                ]
            ),
            makeStage(
                id: 17, world: .prismCavern, name: "Iron Gate",
                shotsPerCeilingDrop: 8, allowSpecials: true, specialProbability: 0.12, parShots: 26,
                rows: [
                    "PPGGGGGGGPP",
                    "P#GGGGGG#P",
                    "RR#OOOOO#RR",
                    "RB..OOO..B",
                    "BBYYYYYYYBB",
                    "B#YY###YY#",
                    "OOPPPPPPPPO",
                    "O#P.....P#",
                    ".GGRRRRRGG.",
                    "..BBBBBBB.",
                    "...YYOYY...",
                    "....PPP...",
                ]
            ),
            makeStage(
                id: 18, world: .prismCavern, name: "Geode Core",
                shotsPerCeilingDrop: 8, allowSpecials: true, specialProbability: 0.12, parShots: 27,
                rows: [
                    "BBOOOOOOOBB",
                    "BO#PPPPP#O",
                    "GGPP###PPGG",
                    "G#RRYYYRR#",
                    "RRRYYYYYRRR",
                    "R#GBBBBBG#",
                    "PPOOOOOOOPP",
                    "P#GG###GG#",
                    ".YYRRRRRYY.",
                    "..BBPPPBB.",
                    "...GGOGG...",
                    "....YYY...",
                ]
            ),
            makeStage(
                id: 19, world: .prismCavern, name: "Quartz Zigzag",
                shotsPerCeilingDrop: 7, allowSpecials: true, specialProbability: 0.12, parShots: 27,
                rows: [
                    "RRYYBBGGRRY",
                    "#YYBBGGRR#",
                    "PPOORRYYPPO",
                    "P#OORRYYP#",
                    "GGBBPPOOGGB",
                    "#BBPPOOGG#",
                    "YYRROOBBYYR",
                    "Y#RROOBBY#",
                    ".PPGGYYPPP.",
                    "..BBRROOB.",
                    "...GGYYG...",
                    "....RRR...",
                ]
            ),
            makeStage(
                id: 20, world: .prismCavern, name: "Cavern Crown",
                shotsPerCeilingDrop: 7, allowSpecials: true, specialProbability: 0.13, parShots: 28,
                rows: [
                    "OO#######OO",
                    "OPRRRRRRPO",
                    "BBPP###PPBB",
                    "BGGYYYYGGB",
                    "RRRR###RRRR",
                    "R#BBPPPBB#",
                    "GGGG###GGGG",
                    "G#OOYYYOO#",
                    ".PPRRRRRPP.",
                    "..BBBBBBB.",
                    "...GGOGG...",
                    "....PPP...",
                ]
            ),

            // =========================================================================
            // WORLD 3: DEEP COSMOS (Stages 21–30) — 11–12 rows deep, 6 colors + Stone
            // Even rows: 11 chars | Odd rows: 10 chars
            // =========================================================================
            makeStage(
                id: 21, world: .deepCosmos, name: "Orbit Ring",
                shotsPerCeilingDrop: 7, allowSpecials: true, specialProbability: 0.12, parShots: 28,
                rows: [
                    "PPBBOOOOBBP",
                    "PB#OOOO#BP",
                    "GG######GGG",
                    "GRRYYYYRRG",
                    "OYYBBBBBYYO",
                    "O#GGPPPGG#",
                    "RRRR###RRRR",
                    "R#BBYYYBB#",
                    ".OOPPPPPOO.",
                    "..GGRRRGG.",
                    "...BBOBB...",
                    "....YYY...",
                ]
            ),
            makeStage(
                id: 22, world: .deepCosmos, name: "Twin Nebulae",
                shotsPerCeilingDrop: 7, allowSpecials: true, specialProbability: 0.12, parShots: 27,
                rows: [
                    "RRRR...BBBB",
                    "R#RR...BB#",
                    "GGPP...PPYY",
                    "G#PP...PP#",
                    "OOBB...BRRO",
                    "O#YY...YY#",
                    "PPGG...GGRR",
                    "P#BB...BB#",
                    "YYOO...OOPP",
                    ".YRR...RRP",
                    "..GG...GG..",
                    "...B...B..",
                ]
            ),
            makeStage(
                id: 23, world: .deepCosmos, name: "Gravity Well",
                shotsPerCeilingDrop: 7, allowSpecials: true, specialProbability: 0.13, parShots: 28,
                rows: [
                    "YYGGRRRGGYY",
                    "Y#GGRRRGG#",
                    "BB#PPPPP#BB",
                    "B#OO###OO#",
                    "OORRRRRRROO",
                    "O#GGYYYGG#",
                    "PP#BBBBB#PP",
                    "P#RR###RR#",
                    ".GGOOOOOGG.",
                    "..YYPPPYY.",
                    "...BBRBB...",
                    "....GGG...",
                ]
            ),
            makeStage(
                id: 24, world: .deepCosmos, name: "Asteroid Belt",
                shotsPerCeilingDrop: 7, allowSpecials: true, specialProbability: 0.13, parShots: 29,
                rows: [
                    "R#B#G#Y#P#O",
                    "PRBGYOPRBG",
                    "O#P#R#B#G#Y",
                    "GYOPRBGYOP",
                    "B#G#Y#P#O#R",
                    "OPRBGYOPRB",
                    "Y#P#O#R#B#G",
                    "RBGYOPRBGY",
                    ".#O#R#B#G#.",
                    "..PPRRGG..",
                    "...YYOYY...",
                    "....BBB...",
                ]
            ),
            makeStage(
                id: 25, world: .deepCosmos, name: "Eclipse Vault",
                shotsPerCeilingDrop: 7, allowSpecials: true, specialProbability: 0.14, parShots: 29,
                rows: [
                    "OO#######OO",
                    "O#PPPPPP#O",
                    "RR#BBBBB#RR",
                    "RGGYYYYGGR",
                    "B#RR###RR#B",
                    "B#OOYYYOO#",
                    "GG#PPPPP#GG",
                    "G#BB###BB#",
                    ".YYRRRRRYY.",
                    "..OOPPPOO.",
                    "...GGRGG...",
                    "....BBB...",
                ]
            ),
            makeStage(
                id: 26, world: .deepCosmos, name: "Comet Tail",
                shotsPerCeilingDrop: 7, allowSpecials: true, specialProbability: 0.13, parShots: 28,
                rows: [
                    "BBBBGGGGGGG",
                    "B#RRYYYYR#",
                    "PPPP###PPPP",
                    ".OOOOOOOO.",
                    ".RR#GGG#RR.",
                    "..BBYYYBB.",
                    "..PP###PP..",
                    "..GGRRRGG.",
                    "...OOYOO...",
                    "...BBPBB..",
                    "....RRR....",
                    "....GGG...",
                ]
            ),
            makeStage(
                id: 27, world: .deepCosmos, name: "Prism Lattice",
                shotsPerCeilingDrop: 6, allowSpecials: true, specialProbability: 0.14, parShots: 30,
                rows: [
                    "RRPPBBGGRRP",
                    "#P#B#G#R#P",
                    "YYOORRPPYYO",
                    "#O#R#P#Y#O",
                    "BBGGYYOOBBG",
                    "#G#Y#O#B#G",
                    "RROOPPBBGGR",
                    "#O#P#B#G#R",
                    ".YYGGRRPPY.",
                    "..BBYYOOB.",
                    "...RRPPR...",
                    "....GGG...",
                ]
            ),
            makeStage(
                id: 28, world: .deepCosmos, name: "Binary Star",
                shotsPerCeilingDrop: 6, allowSpecials: true, specialProbability: 0.14, parShots: 30,
                rows: [
                    "YYYYYOOOOOO",
                    "Y#RR###BB#",
                    "RPPPGGGPPPB",
                    "R#GG###GG#",
                    "BBOOOOOOOBB",
                    "B#RR###RR#",
                    "PPGGGGGGGPP",
                    "P#YY###YY#",
                    ".OOBBBBBOO.",
                    "..RRPPPRR.",
                    "...GGYGG...",
                    "....OOO...",
                ]
            ),
            makeStage(
                id: 29, world: .deepCosmos, name: "Event Horizon",
                shotsPerCeilingDrop: 6, allowSpecials: true, specialProbability: 0.15, parShots: 31,
                rows: [
                    "PP#######PP",
                    "P#OOYYYOO#",
                    "RR#GGGGG#RR",
                    "B#RR###RR#",
                    "BBGGYYYGGGB",
                    "O#PP###PP#",
                    "OOYYRRRYYOO",
                    "G#BB###BB#",
                    ".GGRRRRRGG.",
                    "..PPYYOPP.",
                    "...BBGBB...",
                    "....RRR...",
                ]
            ),
            makeStage(
                id: 30, world: .deepCosmos, name: "Grand Finale",
                shotsPerCeilingDrop: 6, allowSpecials: true, specialProbability: 0.16, parShots: 32,
                rows: [
                    "R#B###G###Y",
                    "RPBOOGYRPB",
                    "O#P###R###B",
                    "GYYPPBBGYY",
                    "RRR#####YYY",
                    "R#OOGGGGO#",
                    "BBB#####PPP",
                    "B#YYRRRYY#",
                    ".GG#####OO.",
                    "..PPBBBPP.",
                    "...RROOR...",
                    "....GGG...",
                ]
            ),
        ]
    }
}
