import XCTest
@testable import WhiskersCore

final class BoosterParityTests: XCTestCase {
    private func stepUntilSettled(_ engine: inout GameEngine, dt: Double = 1.0 / 60.0, maxSteps: Int = 360) -> ShotResolution? {
        for _ in 0..<maxSteps {
            if let res = engine.step(dt: dt) { return res }
        }
        return nil
    }

    func testTwentyDropBombChargeAccumulatesAcrossMissesAndAvalanchePerkLowersThreshold() {
        var layout: [HexCoord: BubbleKind] = [
            HexCoord(row: 0, col: 0): .color(.green),
            HexCoord(row: 0, col: 10): .color(.yellow),
            HexCoord(row: 0, col: 4): .color(.red),
            HexCoord(row: 0, col: 5): .color(.red),
            HexCoord(row: 1, col: 3): .color(.blue),
            HexCoord(row: 2, col: 3): .color(.purple),
        ]
        let stage = StageDefinition(
            id: 970, world: .redPandaGrove, stageInWorld: 1, name: "Drop Bomb Charge",
            shotsPerCeilingDrop: 12, allowSpecials: false, specialProbability: 0.0, parShots: 20,
            layout: layout, palette: [.red, .blue, .green, .yellow, .purple], shotBudget: 20
        )

        var engine = GameEngine(customStage: stage, seed: 20, initialBubble: .color(.red))
        XCTAssertEqual(engine.dropBombThreshold, 20)
        XCTAssertFalse(engine.freeBombReady)

        engine.setAimAngle(.pi * 0.5)
        XCTAssertTrue(engine.fire())
        let res = stepUntilSettled(&engine)!
        XCTAssertGreaterThanOrEqual(res.dropped.count, 1)
        XCTAssertEqual(engine.dropBombCharge, res.dropped.count)

        // Miss does NOT reset dropBombCharge
        engine.debugSetDropBombCharge(19)
        let farRight = Point2D(x: HexGrid.boardWidth - HexGrid.bubbleRadius, y: HexGrid.bubbleRadius)
        engine.setAimAngle(Ballistics.aimAngle(from: engine.worldLauncherOrigin, toward: farRight)!)
        XCTAssertTrue(engine.fire())
        _ = stepUntilSettled(&engine)
        XCTAssertEqual(engine.dropBombCharge, 19)

        // Avalanche perk lowers threshold from 20 to 15
        var perkEngine = GameEngine(customStage: stage, seed: 21, companionTrait: .avalancheBonus, initialBubble: .color(.red))
        XCTAssertEqual(perkEngine.dropBombThreshold, 15)
        perkEngine.debugSetDropBombCharge(15)
        XCTAssertTrue(perkEngine.freeBombReady)
        layout.removeAll()
    }

    func testSevenPopStreakUnlocksFreeBeamAndResetsProgressOnMissWithoutClearingEarnedFlag() {
        let stage = StageDefinition(
            id: 971, world: .redPandaGrove, stageInWorld: 1, name: "Beam Streak",
            shotsPerCeilingDrop: 12, allowSpecials: false, specialProbability: 0.0, parShots: 20,
            layout: [
                HexCoord(row: 0, col: 0): .color(.green),
                HexCoord(row: 0, col: 5): .color(.blue),
            ],
            palette: [.red, .blue, .green], shotBudget: 20
        )

        var engine = GameEngine(customStage: stage, seed: 30, initialBubble: .color(.red))
        XCTAssertEqual(engine.beamStreakThreshold, 7)
        engine.debugSetPopStreakCharge(6)
        XCTAssertFalse(engine.freeBeamReady)

        // Miss resets popStreakCharge back to 0 when not yet earned
        let farRight = Point2D(x: HexGrid.boardWidth - HexGrid.bubbleRadius, y: HexGrid.bubbleRadius)
        engine.setAimAngle(Ballistics.aimAngle(from: engine.worldLauncherOrigin, toward: farRight)!)
        XCTAssertTrue(engine.fire())
        _ = stepUntilSettled(&engine)
        XCTAssertEqual(engine.popStreakCharge, 0)
        XCTAssertFalse(engine.freeBeamReady)

        // Once earned (7/7), miss does NOT clear freeBeamReady
        engine.debugSetPopStreakCharge(7)
        XCTAssertTrue(engine.freeBeamReady)
        engine.setAimAngle(Ballistics.aimAngle(from: engine.worldLauncherOrigin, toward: farRight)!)
        XCTAssertTrue(engine.fire())
        _ = stepUntilSettled(&engine)
        XCTAssertTrue(engine.freeBeamReady)

        // Quick Spark trait lowers streak threshold from 7 to 5
        let perkEngine = GameEngine(customStage: stage, seed: 31, companionTrait: .fasterFireball)
        XCTAssertEqual(perkEngine.beamStreakThreshold, 5)
    }

    func testTrayBoosterEquipCancelAndConsumeSemantics() {
        let stage = StageDefinition(
            id: 972, world: .sunlitCatLoft, stageInWorld: 1, name: "Row Lightning Booster",
            shotsPerCeilingDrop: 12, allowSpecials: false, specialProbability: 0.0, parShots: 20,
            layout: [
                HexCoord(row: 0, col: 0): .color(.green),
                HexCoord(row: 0, col: 1): .color(.yellow),
                HexCoord(row: 0, col: 2): .color(.blue),
                HexCoord(row: 0, col: 5): .color(.red),
                HexCoord(row: 0, col: 10): .stone,
            ],
            palette: [.red, .blue, .green, .yellow], shotBudget: 10
        )

        var engine = GameEngine(customStage: stage, seed: 40, initialBubble: .color(.red))
        XCTAssertTrue(engine.equipTrayBooster(.rowLightning))
        XCTAssertEqual(engine.equippedBooster, .rowLightning)
        XCTAssertTrue(engine.cancelBooster())
        XCTAssertNil(engine.equippedBooster)

        // Fire Row Lightning at row 0 -> clears the entire horizontal row including Stone!
        XCTAssertTrue(engine.equipTrayBooster(.rowLightning))
        let guide = engine.aimGuide()
        XCTAssertFalse(guide.predictedRowCoords.isEmpty, "Row Lightning aim guide should preview horizontal row cells")
        engine.setAimAngle(.pi * 0.5)
        XCTAssertTrue(engine.fire())
        let res = stepUntilSettled(&engine)!
        XCTAssertEqual(res.lightningRows, [0])
        XCTAssertTrue(engine.grid.cells.isEmpty)
        XCTAssertEqual(res.statusAfterShot, .won)
    }

    func testBoosterInventoryGrantsAndSelfBalancingRetryAssists() {
        var progress = PlayerProgress()
        XCTAssertEqual(progress.boosterInventory.bomb, 3)
        XCTAssertEqual(progress.boosterInventory.rainbow, 3)
        XCTAssertEqual(progress.boosterInventory.rowLightning, 3)
        XCTAssertEqual(progress.boosterInventory.beam, 3)

        // Consume one bomb
        XCTAssertTrue(progress.consumeBooster(.bomb))
        XCTAssertEqual(progress.boosterInventory.bomb, 2)

        // Two consecutive losses trigger Tier 1 retry assist (3 bonus shots + bomb/rainbow offer)
        progress.recordStageLoss(stageId: 5)
        XCTAssertNil(progress.retryAssist(forStage: 5))
        progress.recordStageLoss(stageId: 5)
        let tier1 = progress.retryAssist(forStage: 5)
        XCTAssertEqual(tier1?.bonusShots, 3)

        // Four consecutive losses escalate to Tier 2 (+5 shots + free beam)
        progress.recordStageLoss(stageId: 5)
        progress.recordStageLoss(stageId: 5)
        let tier2 = progress.retryAssist(forStage: 5)
        XCTAssertEqual(tier2?.bonusShots, 5)
        XCTAssertEqual(tier2?.freeBooster, .beam)

        // Winning clears failure counter AND grants diversity reward once per companion
        let g1 = progress.grantDiversityWinIfNew(companionId: "rusty")
        let g2 = progress.grantDiversityWinIfNew(companionId: "rusty")
        XCTAssertNotNil(g1)
        XCTAssertNil(g2, "Companion diversity reward must grant only once per unique companion")
        progress.recordStageWin(stageId: 5, score: 5000, stars: 3)
        XCTAssertNil(progress.retryAssist(forStage: 5))

        // Codable backward migration
        let legacy = Data(#"{"highestUnlockedStage":2,"stageRecords":{},"endlessHighScore":0,"lastEndlessSeed":1,"dailyBestScores":{},"dailyStreak":0,"unlockedDailyFactIds":[]}"#.utf8)
        let migrated = PlayerProgress.decode(from: legacy)
        XCTAssertEqual(migrated.boosterInventory, BoosterInventory())
        XCTAssertTrue(migrated.consecutiveFailuresByStage.isEmpty)
        XCTAssertTrue(migrated.clearedCompanionIds.isEmpty)
    }
}
