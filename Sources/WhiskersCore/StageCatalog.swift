import Foundation

/// 30 handcrafted, ceiling-anchored Puzzle stages designed for the tall 11×23 alternating hex grid
/// (each stage starts 10–12 rows deep, leaving 11–13 empty rows of open firing/bouncing space below).
/// Layout legend:
///   R/B/G/Y/P/O = Classic colors | r/b/g/y/p/o = Frosted Ice (cracks on adjacent pop)
///   # = Iron/Stone | * = Lightning (clears entire row) | C/M/W = Chameleon (R↔B / G↔Y / P↔O) | . = Empty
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
        objective: StageObjective = .clearAll,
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
                case "r": kind = .ice(.red)
                case "b": kind = .ice(.blue)
                case "g": kind = .ice(.green)
                case "y": kind = .ice(.yellow)
                case "p": kind = .ice(.purple)
                case "o": kind = .ice(.orange)
                case "#": kind = .stone
                case "*": kind = .lightning
                case "C": kind = .chameleon(.red, .blue)
                case "M": kind = .chameleon(.green, .yellow)
                case "W": kind = .chameleon(.purple, .orange)
                default: kind = nil
                }
                if let kind {
                    layout[HexCoord(row: rowIndex, col: colIndex)] = kind
                    switch kind {
                    case let .color(color), let .ice(color):
                        usedColors.insert(color)
                    case let .chameleon(a, b):
                        usedColors.insert(a)
                        usedColors.insert(b)
                    default:
                        break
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
            palette: palette,
            objective: objective
        )
    }

    private static func buildAllStages() -> [StageDefinition] {
        [
            // =========================================================================
            // WORLD 1: RED PANDA GROVE (Stages 1–10) — 10–11 rows deep, 3–4 colors
            // Even rows: 11 chars | Odd rows: 10 chars
            // =========================================================================
            makeStage(
                id: 1, world: .redPandaGrove, name: "Bamboo Sprouts",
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
                id: 2, world: .redPandaGrove, name: "Mossy Fork",
                shotsPerCeilingDrop: 10, allowSpecials: false, specialProbability: 0.0, parShots: 18,
                objective: .rescueLanterns(coords: [HexCoord(row: 0, col: 1), HexCoord(row: 0, col: 9)]),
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
                id: 3, world: .redPandaGrove, name: "Cloud Mist",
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
                id: 4, world: .redPandaGrove, name: "Red Tail Arch",
                shotsPerCeilingDrop: 9, allowSpecials: false, specialProbability: 0.0, parShots: 20,
                objective: .shotLimit(maxShots: 28),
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
                id: 5, world: .redPandaGrove, name: "Berry Canopy",
                shotsPerCeilingDrop: 9, allowSpecials: true, specialProbability: 0.06, parShots: 19,
                objective: .rescueLanterns(coords: [HexCoord(row: 0, col: 0), HexCoord(row: 0, col: 5), HexCoord(row: 0, col: 10)]),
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
                id: 6, world: .redPandaGrove, name: "Dewdrop Terrace",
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
                id: 7, world: .redPandaGrove, name: "Pine Trail",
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
                id: 8, world: .redPandaGrove, name: "Dawn Clearing",
                shotsPerCeilingDrop: 9, allowSpecials: true, specialProbability: 0.08, parShots: 22,
                objective: .rescueLanterns(coords: [HexCoord(row: 0, col: 2), HexCoord(row: 0, col: 6), HexCoord(row: 0, col: 10)]),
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
                id: 9, world: .redPandaGrove, name: "Snow-Paw Ridge",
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
                id: 10, world: .redPandaGrove, name: "Golden Grove",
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
            // WORLD 2: SUNLIT CAT LOFT (Stages 11–20) — 11–12 rows deep, 5–6 colors + Stone
            // Even rows: 11 chars | Odd rows: 10 chars
            // =========================================================================
            makeStage(
                id: 11, world: .sunlitCatLoft, name: "Sunny Windowsill",
                shotsPerCeilingDrop: 9, allowSpecials: true, specialProbability: 0.10, parShots: 23,
                rows: [
                    "RRPPYYYPPRR",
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
                id: 12, world: .sunlitCatLoft, name: "Velvet Paws",
                shotsPerCeilingDrop: 9, allowSpecials: true, specialProbability: 0.10, parShots: 22,
                objective: .rescueLanterns(coords: [HexCoord(row: 0, col: 1), HexCoord(row: 0, col: 5), HexCoord(row: 0, col: 9)]),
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
                id: 13, world: .sunlitCatLoft, name: "Sunbeam Whiskers",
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
                id: 14, world: .sunlitCatLoft, name: "Biscuit Cushion",
                shotsPerCeilingDrop: 8, allowSpecials: true, specialProbability: 0.11, parShots: 25,
                objective: .shotLimit(maxShots: 34),
                rows: [
                    "OOYYYYYYYOO",
                    "O#YYYYYY#O",
                    "PPBB###BBPP",
                    "PBB.....BB",
                    "GGRRrrrRRGG",
                    "GRR.###.RG",
                    "BBPP...PPBB",
                    "BPPyyyyPPB",
                    ".OOYYYYYOO.",
                    "..GGRRRGG.",
                    "...BBPBB...",
                ]
            ),
            makeStage(
                id: 15, world: .sunlitCatLoft, name: "Curtain Climb",
                shotsPerCeilingDrop: 8, allowSpecials: true, specialProbability: 0.11, parShots: 26,
                objective: .rescueLanterns(coords: [HexCoord(row: 0, col: 1), HexCoord(row: 0, col: 5), HexCoord(row: 0, col: 9)]),
                rows: [
                    "RRBBBBBBBRR",
                    "RBBBBBBBBR",
                    "###ppppp###",
                    "GYYOOOOOYY",
                    "GGGRRRRRGGG",
                    "GGPBB.BBPG",
                    "YY.yy.yy.YY",
                    ".O.BB.BB.O",
                    ".PP##.##PP.",
                    "..RR...RR.",
                    "...GGGGG...",
                ]
            ),
            makeStage(
                id: 16, world: .sunlitCatLoft, name: "Ivy Trellis",
                shotsPerCeilingDrop: 8, allowSpecials: true, specialProbability: 0.11, parShots: 25,
                rows: [
                    "R.B.G.Y.P.O",
                    "R.B.G.Y.PO",
                    "P.O.R.B.G.Y",
                    "#.O.*.#.#Y",
                    "G.P.Y.O.R.B",
                    "g.p.y.o.rB",
                    "R.B.G.Y.P.O",
                    "#.B.#.Y.#O",
                    "O.P.R.G.B.Y",
                    "O.P.R.G.BY",
                    ".R.B.G.Y.P.",
                    ".R.B.G.Y.P",
                ]
            ),
            makeStage(
                id: 17, world: .sunlitCatLoft, name: "Catnap Alcove",
                shotsPerCeilingDrop: 8, allowSpecials: true, specialProbability: 0.12, parShots: 26,
                rows: [
                    "PPGGGGGGGPP",
                    "P#GGGGGG#P",
                    "RR#OO*OO#RR",
                    "RB..ooo..B",
                    "BBYYYYYYYBB",
                    "B#YY###YY#",
                    "OOPPPPPPPPO",
                    "O#p.....p#",
                    ".GGRRRRRGG.",
                    "..BBBBBBB.",
                    "...YYOYY...",
                    "....PPP...",
                ]
            ),
            makeStage(
                id: 18, world: .sunlitCatLoft, name: "Feather Toy",
                shotsPerCeilingDrop: 8, allowSpecials: true, specialProbability: 0.12, parShots: 27,
                rows: [
                    "BBOOOOOOOBB",
                    "BO#PPPPP#O",
                    "GGPP###PPGG",
                    "G#rr*yy*r#",
                    "RRRYYYYYRRR",
                    "R#GBBBBBG#",
                    "PPOOOOOOOPP",
                    "P#GG###GG#",
                    ".YYrrRrrYY.",
                    "..BBPPPBB.",
                    "...GGOGG...",
                    "....YYY...",
                ]
            ),
            makeStage(
                id: 19, world: .sunlitCatLoft, name: "Moonlit Sill",
                shotsPerCeilingDrop: 7, allowSpecials: true, specialProbability: 0.12, parShots: 27,
                objective: .rescueLanterns(coords: [HexCoord(row: 0, col: 0), HexCoord(row: 0, col: 5), HexCoord(row: 0, col: 10)]),
                rows: [
                    "RRYYBBGGRRY",
                    "#YYBBGGRR#",
                    "PPOOR*YYPPO",
                    "P#oorryyP#",
                    "GGBBPPOOGGB",
                    "#BBPPOOGG#",
                    "YYRRO*BBYYR",
                    "Y#rroobbY#",
                    ".PPGGYYPPP.",
                    "..BBRROOB.",
                    "...GGYYG...",
                    "....RRR...",
                ]
            ),
            makeStage(
                id: 20, world: .sunlitCatLoft, name: "Purr Palace",
                shotsPerCeilingDrop: 7, allowSpecials: true, specialProbability: 0.13, parShots: 28,
                rows: [
                    "OOBBYYYBBOO",
                    "OPRRRRRRPO",
                    "BBPP#*#PPBB",
                    "BGGy*yyGGB",
                    "RRRR###RRRR",
                    "R#BBPPPBB#",
                    "GGGG#*#GGGG",
                    "G#ooyyyoo#",
                    ".PPRRRRRPP.",
                    "..BBBBBBB.",
                    "...GGOGG...",
                    "....PPP...",
                ]
            ),

            // =========================================================================
            // WORLD 3: SONGBIRD CANOPY (Stages 21–30) — 11–12 rows deep, 6 colors + Stone
            // Even rows: 11 chars | Odd rows: 10 chars
            // =========================================================================
            makeStage(
                id: 21, world: .songbirdCanopy, name: "Morning Perch",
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
                id: 22, world: .songbirdCanopy, name: "Blossom Bough",
                shotsPerCeilingDrop: 7, allowSpecials: true, specialProbability: 0.12, parShots: 27,
                objective: .rescueLanterns(coords: [HexCoord(row: 0, col: 1), HexCoord(row: 0, col: 9)]),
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
                id: 23, world: .songbirdCanopy, name: "Twin Nests",
                shotsPerCeilingDrop: 7, allowSpecials: true, specialProbability: 0.13, parShots: 28,
                rows: [
                    "YYGGRRRGGYY",
                    "Y#GGRRRGG#",
                    "BB#PP*PP#BB",
                    "B#OO###OO#",
                    "OORRCCCROOO",
                    "O#ggyyygg#",
                    "PP#BBBBB#PP",
                    "P#RR###RR#",
                    ".GGMMMMMGG.",
                    "..YYPPPYY.",
                    "...BBRBB...",
                    "....GGG...",
                ]
            ),
            makeStage(
                id: 24, world: .songbirdCanopy, name: "Meadow Song",
                shotsPerCeilingDrop: 7, allowSpecials: true, specialProbability: 0.13, parShots: 29,
                rows: [
                    "RRBBGGYYPPO",
                    "PRBGYOPRBG",
                    "O#P#*#B#G#Y",
                    "GYOPRBGYOP",
                    "B#g#y#p#o#R",
                    "CCMMWWCCMM",
                    "Y#P#O#R#B#G",
                    "RBGYOPRBGY",
                    ".#O#R#B#G#.",
                    "..PPRRGG..",
                    "...YYOYY...",
                    "....BBB...",
                ]
            ),
            makeStage(
                id: 25, world: .songbirdCanopy, name: "Pebble Shore",
                shotsPerCeilingDrop: 7, allowSpecials: true, specialProbability: 0.14, parShots: 29,
                objective: .shotLimit(maxShots: 38),
                rows: [
                    "OOGGYYYGGOO",
                    "O#PPPPPP#O",
                    "RR#BB*BB#RR",
                    "RGGyyyyGGR",
                    "B#RR###RR#B",
                    "B#OOWWWOO#",
                    "GG#PPPPP#GG",
                    "G#BB###BB#",
                    ".YYCCRCCYY.",
                    "..OOPPPOO.",
                    "...GGRGG...",
                    "....BBB...",
                ]
            ),
            makeStage(
                id: 26, world: .songbirdCanopy, name: "Dew Feather",
                shotsPerCeilingDrop: 7, allowSpecials: true, specialProbability: 0.13, parShots: 28,
                objective: .rescueLanterns(coords: [HexCoord(row: 0, col: 1), HexCoord(row: 0, col: 5), HexCoord(row: 0, col: 9)]),
                rows: [
                    "BBBBGGGGGGG",
                    "B#RRYYYYR#",
                    "PPPP#*#PPPP",
                    ".oooooooo.",
                    ".RR#GGG#RR.",
                    "..BBMMMBB.",
                    "..PP###PP..",
                    "..GGRRRGG.",
                    "...OOYOO...",
                    "...BBPBB..",
                    "....CCC....",
                    "....GGG...",
                ]
            ),
            makeStage(
                id: 27, world: .songbirdCanopy, name: "Wind Chime",
                shotsPerCeilingDrop: 6, allowSpecials: true, specialProbability: 0.14, parShots: 30,
                rows: [
                    "RRPPBBGGRRP",
                    "#P#B#G#R#P",
                    "YYOOR*PPYYO",
                    "#O#R#P#Y#O",
                    "BBggyyooBBG",
                    "#G#C#M#W#G",
                    "RROOPPBBGGR",
                    "#O#P#B#G#R",
                    ".YYGGRRPPY.",
                    "..BBYYOOB.",
                    "...RRPPR...",
                    "....GGG...",
                ]
            ),
            makeStage(
                id: 28, world: .songbirdCanopy, name: "Starling Flock",
                shotsPerCeilingDrop: 6, allowSpecials: true, specialProbability: 0.14, parShots: 30,
                rows: [
                    "YYYYYOOOOOO",
                    "Y#RR#*#BB#",
                    "RPPPGGGPPPB",
                    "R#gg###gg#",
                    "BBWWWWWBBBB",
                    "B#RR###RR#",
                    "PPGGGGGGGPP",
                    "P#CC###MM#",
                    ".OOBBBBBOO.",
                    "..RRPPPRR.",
                    "...GGYGG...",
                    "....OOO...",
                ]
            ),
            makeStage(
                id: 29, world: .songbirdCanopy, name: "Twilight Wing",
                shotsPerCeilingDrop: 6, allowSpecials: true, specialProbability: 0.15, parShots: 31,
                objective: .rescueLanterns(coords: [HexCoord(row: 0, col: 0), HexCoord(row: 1, col: 4), HexCoord(row: 0, col: 10)]),
                rows: [
                    "PP#######PP",
                    "P#OOYYYOO#",
                    "RR#GG*GG#RR",
                    "B#rr###rr#",
                    "BBGGYYYGGGB",
                    "O#PP###PP#",
                    "OOYYCCCYYOO",
                    "G#bb#*#bb#",
                    ".GGRMMMMGG.",
                    "..PPYYOPP.",
                    "...BBGBB...",
                    "....RRR...",
                ]
            ),
            makeStage(
                id: 30, world: .songbirdCanopy, name: "Grand Aviary",
                shotsPerCeilingDrop: 6, allowSpecials: true, specialProbability: 0.16, parShots: 32,
                rows: [
                    "RPBBOOGGPYY",
                    "RPBOOGYRPB",
                    "O#P#*#R#*#B",
                    "GyyPPbbGyy",
                    "RRR#####YYY",
                    "R#OOMMMGO#",
                    "BBB#####PPP",
                    "B#YYCCCYY#",
                    ".GG##*##OO.",
                    "..PPWWWPP.",
                    "...RROOR...",
                    "....GGG...",
                ]
            ),
        ]
    }
}
