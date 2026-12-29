import XCTest
@testable import WhiskersCore

final class ObstacleParityTests: XCTestCase {
    private func stepUntilSettled(_ engine: inout GameEngine, dt: Double = 1.0 / 60.0, maxSteps: Int = 360) -> ShotResolution? {
        for _ in 0..<maxSteps {
            if let res = engine.step(dt: dt) {
                return res
            }
        }
        return nil
    }

    func testBombBlastRadiusTwoCoversUpToNineteenHexCells() {
        var grid = HexGrid(parityOffset: 0)
        for row in 0...6 {
            for col in 0..<grid.columnCount(forRow: row) {
                grid.set(.color(.blue), at: HexCoord(row: row, col: col))
            }
        }
        let center = HexCoord(row: 3, col: 5)
        let blast2 = grid.bombBlastCoords(around: center, radius: 2)
        XCTAssertEqual(blast2.count, 19, "Interior 2-ring hex blast disc must contain 1 + 6 + 12 = 19 cells")
        let blast1 = grid.bombBlastCoords(around: center, radius: 1)
        XCTAssertEqual(blast1.count, 7, "Interior 1-ring hex blast disc must contain 1 + 6 = 7 cells")
    }

    func testCloudAnchorsAttachedClustersUntilDissipated() {
        var grid = HexGrid(parityOffset: 0)
        // Floating island anchored ONLY by a .cloud at (4, 5), far from row 0
        grid.set(.color(.red), at: HexCoord(row: 0, col: 0))
        grid.set(.cloud, at: HexCoord(row: 4, col: 5))
        grid.set(.color(.blue), at: HexCoord(row: 5, col: 4))
        grid.set(.color(.green), at: HexCoord(row: 6, col: 5))

        XCTAssertTrue(grid.floatingCoords().isEmpty, "Cloud must anchor attached bubbles independently of row 0")

        // Removing the cloud immediately drops the island
        grid.remove(at: HexCoord(row: 4, col: 5))
        let floating = grid.floatingCoords()
        XCTAssertEqual(floating, [HexCoord(row: 5, col: 4), HexCoord(row: 6, col: 5)])
    }

    func testWoodCracksOnAdjacentPopAndBreaksOnSecondHit() {
        let stage = StageDefinition(
            id: 960,
            world: .redPandaGrove,
            stageInWorld: 1,
            name: "Wood Test",
            shotsPerCeilingDrop: 10,
            allowSpecials: false,
            specialProbability: 0.0,
            parShots: 10,
            layout: [
                HexCoord(row: 0, col: 0): .color(.yellow),
                HexCoord(row: 0, col: 4): .color(.red),
                HexCoord(row: 0, col: 5): .color(.red),
                HexCoord(row: 0, col: 6): .wood(hits: 2),
            ],
            palette: [.red, .blue, .yellow],
            shotBudget: 10
        )
        var engine = GameEngine(customStage: stage, seed: 10, initialBubble: .color(.red))
        engine.setAimAngle(.pi * 0.5)
        XCTAssertTrue(engine.fire())
        let res1 = stepUntilSettled(&engine)!
        XCTAssertEqual(res1.crackedWood.count, 1)
        XCTAssertEqual(engine.grid.bubble(at: HexCoord(row: 0, col: 6)), .wood(hits: 1))

        // Direct hit against cracked wood breaks it cleanly!
        let woodPt = engine.grid.center(for: HexCoord(row: 0, col: 6))
        engine.setAimAngle(Ballistics.aimAngle(from: engine.worldLauncherOrigin, toward: woodPt)!)
        XCTAssertTrue(engine.fire())
        let res2 = stepUntilSettled(&engine)!
        XCTAssertEqual(res2.destroyedWood.count, 1)
        XCTAssertNil(engine.grid.bubble(at: HexCoord(row: 0, col: 6)))
    }

    func testBlackHoleSwallowsUnmatchedShotAndSwitchesWhenEnabled() {
        let stage = StageDefinition(
            id: 961,
            world: .songbirdCanopy,
            stageInWorld: 1,
            name: "Black Hole Test",
            shotsPerCeilingDrop: 10,
            allowSpecials: false,
            specialProbability: 0.0,
            parShots: 10,
            layout: [
                HexCoord(row: 0, col: 0): .color(.yellow),
                HexCoord(row: 0, col: 5): .blackHole(active: true, switches: true),
            ],
            palette: [.red, .blue, .yellow],
            shotBudget: 10
        )
        var engine = GameEngine(customStage: stage, seed: 11, initialBubble: .color(.red))
        let countBefore = engine.grid.cells.count
        let holePt = engine.grid.center(for: HexCoord(row: 0, col: 5))
        engine.setAimAngle(Ballistics.aimAngle(from: engine.worldLauncherOrigin, toward: holePt)!)
        XCTAssertTrue(engine.fire())
        let res1 = stepUntilSettled(&engine)!
        XCTAssertTrue(res1.blackHoleSwallowed, "Active black hole must swallow unmatched shot")
        XCTAssertEqual(res1.blackHoleCoord, HexCoord(row: 0, col: 5))
        XCTAssertEqual(engine.grid.cells.count, countBefore, "Swallowed shot must not remain on the grid")
        // Switch black hole toggles dormant after turn 1
        XCTAssertEqual(engine.grid.bubble(at: HexCoord(row: 0, col: 5)), .blackHole(active: false, switches: true))

        // Turn 2: shooting at dormant black hole snaps normally without swallowing
        engine.setAimAngle(Ballistics.aimAngle(from: engine.worldLauncherOrigin, toward: holePt)!)
        XCTAssertTrue(engine.fire())
        let res2 = stepUntilSettled(&engine)!
        XCTAssertFalse(res2.blackHoleSwallowed)
        XCTAssertGreaterThan(engine.grid.cells.count, countBefore)
        XCTAssertEqual(engine.grid.bubble(at: HexCoord(row: 0, col: 5)), .blackHole(active: true, switches: true))
    }

    func testGhostAlternatesSolidAndFadedEachTurn() {
        var grid = HexGrid(parityOffset: 0)
        grid.set(.ghost(color: .red, solid: true), at: HexCoord(row: 0, col: 4))
        grid.set(.color(.red), at: HexCoord(row: 0, col: 5))
        grid.set(.color(.red), at: HexCoord(row: 0, col: 6))

        XCTAssertEqual(grid.matchingCluster(from: HexCoord(row: 0, col: 5)).count, 3)
        grid.advanceTurnToggles()
        XCTAssertEqual(grid.bubble(at: HexCoord(row: 0, col: 4)), .ghost(color: .red, solid: false))
        XCTAssertTrue(grid.matchingCluster(from: HexCoord(row: 0, col: 5)).isEmpty, "Faded ghost must not color-match")
        grid.advanceTurnToggles()
        XCTAssertEqual(grid.bubble(at: HexCoord(row: 0, col: 4)), .ghost(color: .red, solid: true))
    }

    func testDuoShedsOuterShellAndPaintRecolorsNeighbors() {
        let stage = StageDefinition(
            id: 962,
            world: .sunlitCatLoft,
            stageInWorld: 1,
            name: "Duo and Paint",
            shotsPerCeilingDrop: 10,
            allowSpecials: false,
            specialProbability: 0.0,
            parShots: 10,
            layout: [
                HexCoord(row: 0, col: 0): .color(.yellow),
                HexCoord(row: 0, col: 3): .color(.blue),
                HexCoord(row: 0, col: 4): .paint(.red),
                HexCoord(row: 0, col: 5): .duo(outer: .red, inner: .green),
                HexCoord(row: 0, col: 6): .color(.blue),
                HexCoord(row: 1, col: 3): .color(.blue),
            ],
            palette: [.red, .blue, .green, .yellow],
            shotBudget: 10
        )
        var engine = GameEngine(customStage: stage, seed: 12, initialBubble: .color(.red))
        engine.setAimAngle(.pi * 0.5)
        XCTAssertTrue(engine.fire())
        let res = stepUntilSettled(&engine)!

        XCTAssertEqual(res.shedDuo.count, 1)
        XCTAssertEqual(engine.grid.bubble(at: HexCoord(row: 0, col: 5)), .color(.green), "Duo must shed to inner color in place")
        XCTAssertFalse(res.paintSplashed.isEmpty, "Paint bubble must recolor adjacent regular bubble(s) to red")
        XCTAssertEqual(engine.grid.bubble(at: HexCoord(row: 1, col: 3)), .color(.red))
    }

    func testMoveModifiersPopPlusAddsPopMinusSubtractsDropMinusIsSafe() {
        // Case A: popping +2 adds 2 remaining shots
        let plusStage = StageDefinition(
            id: 963,
            world: .redPandaGrove,
            stageInWorld: 1,
            name: "Plus Moves",
            shotsPerCeilingDrop: 10,
            allowSpecials: false,
            specialProbability: 0.0,
            parShots: 10,
            layout: [
                HexCoord(row: 0, col: 0): .color(.yellow),
                HexCoord(row: 0, col: 4): .plusMoves(.red, 2),
                HexCoord(row: 0, col: 5): .color(.red),
            ],
            palette: [.red, .yellow],
            shotBudget: 5
        )
        var plusEngine = GameEngine(customStage: plusStage, seed: 13, initialBubble: .color(.red))
        plusEngine.setAimAngle(.pi * 0.5)
        XCTAssertTrue(plusEngine.fire())
        let plusRes = stepUntilSettled(&plusEngine)!
        XCTAssertEqual(plusRes.movesDelta, 2)
        XCTAssertEqual(plusEngine.remainingShots, 6, "5 - 1 fired + 2 plusMoves = 6")

        // Case B: dropping -2 safely skips penalty
        let dropMinusStage = StageDefinition(
            id: 964,
            world: .redPandaGrove,
            stageInWorld: 1,
            name: "Drop Minus Safe",
            shotsPerCeilingDrop: 10,
            allowSpecials: false,
            specialProbability: 0.0,
            parShots: 10,
            layout: [
                HexCoord(row: 0, col: 0): .color(.yellow),
                HexCoord(row: 0, col: 4): .color(.red),
                HexCoord(row: 0, col: 5): .color(.red),
                HexCoord(row: 1, col: 3): .minusMoves(.blue, 2),
            ],
            palette: [.red, .blue, .yellow],
            shotBudget: 5
        )
        var dropMinusEngine = GameEngine(customStage: dropMinusStage, seed: 14, initialBubble: .color(.red))
        dropMinusEngine.setAimAngle(.pi * 0.5)
        XCTAssertTrue(dropMinusEngine.fire())
        let dropMinusRes = stepUntilSettled(&dropMinusEngine)!
        XCTAssertEqual(dropMinusRes.dropped.count, 1)
        XCTAssertEqual(dropMinusRes.movesDelta, 0, "Dropping a minusMoves bubble must NOT penalize remaining shots")
        XCTAssertEqual(dropMinusEngine.remainingShots, 4, "5 - 1 fired = 4")

        // Case C: directly popping -2 subtracts 2 remaining shots
        let popMinusStage = StageDefinition(
            id: 965,
            world: .redPandaGrove,
            stageInWorld: 1,
            name: "Pop Minus Penalty",
            shotsPerCeilingDrop: 10,
            allowSpecials: false,
            specialProbability: 0.0,
            parShots: 10,
            layout: [
                HexCoord(row: 0, col: 0): .color(.yellow),
                HexCoord(row: 0, col: 4): .minusMoves(.red, 2),
                HexCoord(row: 0, col: 5): .color(.red),
            ],
            palette: [.red, .yellow],
            shotBudget: 5
        )
        var popMinusEngine = GameEngine(customStage: popMinusStage, seed: 15, initialBubble: .color(.red))
        popMinusEngine.setAimAngle(.pi * 0.5)
        XCTAssertTrue(popMinusEngine.fire())
        let popMinusRes = stepUntilSettled(&popMinusEngine)!
        XCTAssertEqual(popMinusRes.movesDelta, -2)
        XCTAssertEqual(popMinusEngine.remainingShots, 2, "5 - 1 fired - 2 minusMoves = 2")
    }

    func testAllNewBubbleKindsRoundTripCodable() throws {
        let kinds: [BubbleKind] = [
            .wood(hits: 2),
            .wood(hits: 1),
            .cloud,
            .blackHole(active: true, switches: false),
            .blackHole(active: false, switches: true),
            .ghost(color: .purple, solid: true),
            .ghost(color: .purple, solid: false),
            .duo(outer: .red, inner: .blue),
            .paint(.green),
            .plusMoves(.yellow, 2),
            .minusMoves(.orange, 2),
        ]
        let encoder = JSONEncoder()
        let decoder = JSONDecoder()
        for kind in kinds {
            let data = try encoder.encode(kind)
            let decoded = try decoder.decode(BubbleKind.self, from: data)
            XCTAssertEqual(decoded, kind)
        }
    }

    func testPhasedGhostPassesProjectilesThroughAt60And120HzWithoutOverwriting() {
        let stage = StageDefinition(
            id: 980, world: .songbirdCanopy, stageInWorld: 1, name: "Ghost Pass Through",
            shotsPerCeilingDrop: 12, allowSpecials: false, specialProbability: 0.0, parShots: 10,
            layout: [
                HexCoord(row: 0, col: 5): .color(.red),
                HexCoord(row: 1, col: 5): .color(.red),
                HexCoord(row: 2, col: 5): .ghost(color: .blue, solid: false),
                HexCoord(row: 0, col: 6): .color(.yellow),
                HexCoord(row: 1, col: 6): .color(.yellow),
                HexCoord(row: 2, col: 6): .color(.yellow),
            ],
            palette: [.red, .blue], shotBudget: 10
        )
        for dt in [1.0 / 60.0, 1.0 / 120.0] {
            var engine = GameEngine(customStage: stage, seed: 80, initialBubble: .color(.red))
            engine.setAimAngle(.pi * 0.5)
            let guide = engine.aimGuide()
            XCTAssertTrue(engine.fire())
            let res = stepUntilSettled(&engine, dt: dt)!
            XCTAssertEqual(res.snappedCoord, guide.predictedSnapCoord)
            XCTAssertNotEqual(res.snappedCoord, HexCoord(row: 2, col: 5), "Must not overwrite phased Ghost cell")
            XCTAssertEqual(engine.grid.bubble(at: HexCoord(row: 2, col: 5)), .ghost(color: .blue, solid: true))
        }
    }

    func testActiveBlackHoleSwallowsBeforeMatchingWhileInactiveHoleAllowsMatch() {
        // Active Black Hole at (0,6) beside snap (1,5) must swallow red shot BEFORE matching (0,4)/(0,5) red!
        let activeStage = StageDefinition(
            id: 981, world: .songbirdCanopy, stageInWorld: 1, name: "Black Hole First",
            shotsPerCeilingDrop: 12, allowSpecials: false, specialProbability: 0.0, parShots: 10,
            layout: [
                HexCoord(row: 0, col: 4): .color(.red),
                HexCoord(row: 0, col: 5): .color(.red),
                HexCoord(row: 0, col: 6): .blackHole(active: true, switches: true),
            ],
            palette: [.red, .blue], shotBudget: 10
        )
        var activeEngine = GameEngine(customStage: activeStage, seed: 81, initialBubble: .color(.red))
        activeEngine.setAimAngle(.pi * 0.5)
        XCTAssertTrue(activeEngine.aimGuide().predictedMatchCoords.isEmpty, "Preview must reflect Black Hole swallow")
        XCTAssertTrue(activeEngine.fire())
        let activeRes = stepUntilSettled(&activeEngine)!
        XCTAssertTrue(activeRes.blackHoleSwallowed)
        XCTAssertTrue(activeRes.popped.isEmpty)
        XCTAssertEqual(activeEngine.grid.bubble(at: HexCoord(row: 0, col: 6)), .blackHole(active: false, switches: true))

        // Follow-up shot while dormant now matches (0,4)/(0,5) red normally.
        activeEngine.setAimAngle(.pi * 0.5)
        XCTAssertTrue(activeEngine.fire())
        let secondRes = stepUntilSettled(&activeEngine)!
        XCTAssertFalse(secondRes.blackHoleSwallowed)
        XCTAssertEqual(secondRes.popped.count, 3)
    }

    func testChainAdjacentCloudAndWoodResolveAcrossLightningAndBeam() {
        // Row Lightning at row 0 clears (0,9) -> must dissipate Cloud at (1,9) and crack Wood at (1,0)
        let lightningStage = StageDefinition(
            id: 982, world: .songbirdCanopy, stageInWorld: 1, name: "Chain Adjacency",
            shotsPerCeilingDrop: 12, allowSpecials: false, specialProbability: 0.0, parShots: 10,
            layout: [
                HexCoord(row: 0, col: 0): .color(.red),
                HexCoord(row: 0, col: 5): .color(.green),
                HexCoord(row: 0, col: 10): .color(.blue),
                HexCoord(row: 1, col: 0): .wood(hits: 2),
                HexCoord(row: 2, col: 0): .cloud,
                HexCoord(row: 1, col: 9): .cloud,
            ],
            palette: [.red, .blue, .green], shotBudget: 10
        )
        var lEngine = GameEngine(customStage: lightningStage, seed: 82, initialBubble: .color(.red))
        XCTAssertTrue(lEngine.equipTrayBooster(.rowLightning))
        lEngine.setAimAngle(.pi * 0.5)
        XCTAssertTrue(lEngine.fire())
        let lRes = stepUntilSettled(&lEngine)!
        XCTAssertEqual(lRes.dissipatedClouds.count, 1)
        XCTAssertEqual(lRes.crackedWood.count, 1)
        XCTAssertEqual(lEngine.grid.bubble(at: HexCoord(row: 1, col: 0)), .wood(hits: 1))
        XCTAssertNil(lEngine.grid.bubble(at: HexCoord(row: 1, col: 9)))

        // Column Beam hitting (0,5) must crack adjacent Wood at (0,4) once and dissipate adjacent Cloud at (0,6)
        let beamStage = StageDefinition(
            id: 983, world: .songbirdCanopy, stageInWorld: 1, name: "Beam Adjacency",
            shotsPerCeilingDrop: 12, allowSpecials: false, specialProbability: 0.0, parShots: 10,
            layout: [
                HexCoord(row: 0, col: 0): .color(.yellow),
                HexCoord(row: 0, col: 4): .wood(hits: 2),
                HexCoord(row: 0, col: 5): .color(.green),
                HexCoord(row: 0, col: 6): .cloud,
            ],
            palette: [.green, .yellow], shotBudget: 10
        )
        var bEngine = GameEngine(customStage: beamStage, seed: 83, initialBubble: .color(.green))
        bEngine.debugSetPopStreakCharge(7)
        XCTAssertTrue(bEngine.equipBeam())
        bEngine.setAimAngle(.pi * 0.5)
        XCTAssertTrue(bEngine.fire())
        let bRes = stepUntilSettled(&bEngine)!
        XCTAssertGreaterThanOrEqual(bRes.dissipatedClouds.count, 1)
        XCTAssertEqual(bRes.crackedWood.count, 1)
        XCTAssertEqual(bEngine.grid.bubble(at: HexCoord(row: 0, col: 4)), .wood(hits: 1))
    }

    func testDirectCloudDissipationAndWoodDestructionFreeLanternTargets() {
        let cloudRescue = StageDefinition(
            id: 984, world: .redPandaGrove, stageInWorld: 1, name: "Cloud Lantern",
            shotsPerCeilingDrop: 12, allowSpecials: false, specialProbability: 0.0, parShots: 10,
            layout: [
                HexCoord(row: 0, col: 0): .color(.red),
                HexCoord(row: 0, col: 5): .cloud,
            ],
            palette: [.red, .blue], objective: .rescueLanterns(coords: [HexCoord(row: 0, col: 5)]), shotBudget: 10
        )
        var cEngine = GameEngine(customStage: cloudRescue, seed: 84, initialBubble: .color(.blue))
        cEngine.setAimAngle(.pi * 0.5)
        XCTAssertTrue(cEngine.fire())
        let cRes = stepUntilSettled(&cEngine)!
        XCTAssertTrue(cEngine.remainingLanternCoords.isEmpty)
        XCTAssertEqual(cRes.statusAfterShot, .won)

        let woodRescue = StageDefinition(
            id: 985, world: .redPandaGrove, stageInWorld: 1, name: "Wood Lantern",
            shotsPerCeilingDrop: 12, allowSpecials: false, specialProbability: 0.0, parShots: 10,
            layout: [
                HexCoord(row: 0, col: 0): .color(.red),
                HexCoord(row: 0, col: 5): .wood(hits: 1),
            ],
            palette: [.red, .blue], objective: .rescueLanterns(coords: [HexCoord(row: 0, col: 5)]), shotBudget: 10
        )
        var wEngine = GameEngine(customStage: woodRescue, seed: 85, initialBubble: .color(.blue))
        wEngine.setAimAngle(.pi * 0.5)
        XCTAssertTrue(wEngine.fire())
        let wRes = stepUntilSettled(&wEngine)!
        XCTAssertTrue(wEngine.remainingLanternCoords.isEmpty)
        XCTAssertEqual(wRes.statusAfterShot, .won)
    }
}
