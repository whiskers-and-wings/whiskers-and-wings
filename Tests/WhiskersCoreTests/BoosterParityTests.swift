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

    func testRealSevenPopStreakGrantsSingleFreeBeamAndPaidMissResetsPartialStreak() {
        var layout: [HexCoord: BubbleKind] = [
            HexCoord(row: 0, col: 0): .color(.yellow),
            HexCoord(row: 0, col: 10): .color(.yellow),
        ]
        // Place 7 spaced red pairs on row 0 across different columns so each straight-ish shot pops one.
        let cols = [1, 2, 4, 5, 7, 8, 9]
        for c in cols {
            layout[HexCoord(row: 0, col: c)] = .color(.red)
        }
        // Better: build clean repeatable 2-bubble targets via a fresh board per pop check.
        let twoBubbleStage = StageDefinition(
            id: 973, world: .redPandaGrove, stageInWorld: 1, name: "Real Streak",
            shotsPerCeilingDrop: 12, allowSpecials: false, specialProbability: 0.0, parShots: 30,
            layout: [
                HexCoord(row: 0, col: 0): .color(.green),
                HexCoord(row: 0, col: 4): .color(.red),
                HexCoord(row: 0, col: 5): .color(.red),
                HexCoord(row: 0, col: 7): .color(.blue),
                HexCoord(row: 0, col: 8): .color(.blue),
            ],
            palette: [.red, .blue, .green], shotBudget: 30
        )
        var engine = GameEngine(customStage: twoBubbleStage, seed: 55, initialBubble: .color(.red))
        XCTAssertEqual(engine.beamChargeThreshold, 7)

        // Pop 1 real cluster -> streak 1, not ready
        engine.setAimAngle(.pi * 0.5)
        XCTAssertTrue(engine.fire())
        let r1 = stepUntilSettled(&engine)!
        XCTAssertEqual(r1.popped.count, 3)
        XCTAssertEqual(engine.popStreakCharge, 1)
        XCTAssertEqual(engine.comboCharge, 1)
        XCTAssertFalse(engine.beamReady)

        // Paid Beam miss (no hits) resets partial streak 1 -> 0
        XCTAssertTrue(engine.equipTrayBooster(.beam))
        XCTAssertTrue(engine.equippedBoosterFromInventory)
        engine.setAimAngle(25.0 * .pi / 180.0)
        XCTAssertTrue(engine.fire())
        XCTAssertEqual(engine.lastFiredTrayBooster, .beam)
        XCTAssertFalse(engine.lastFiredBoosterWasFree)
        let beamMiss = stepUntilSettled(&engine)!
        XCTAssertTrue(beamMiss.popped.isEmpty)
        XCTAssertEqual(engine.popStreakCharge, 0)
        XCTAssertEqual(engine.comboCharge, 0)

        // Earn 6 -> not ready; 7th pop -> freeBeamReady; firing consumes ONCE (no 2nd free Beam!)
        engine.debugSetPopStreakCharge(6)
        XCTAssertFalse(engine.beamReady)
        let blueTarget = engine.grid.center(for: HexCoord(row: 0, col: 7))
        if engine.currentBubble != .color(.blue) && engine.nextBubble == .color(.blue) {
            _ = engine.swapBubbles()
        }
        // Use a deterministic fixture where shot matches blue directly.
        var seventh = GameEngine(
            customStage: twoBubbleStage,
            seed: 56,
            initialBubble: .color(.red)
        )
        seventh.debugSetPopStreakCharge(6)
        seventh.setAimAngle(.pi * 0.5)
        XCTAssertTrue(seventh.fire())
        _ = stepUntilSettled(&seventh)
        XCTAssertTrue(seventh.freeBeamReady)
        XCTAssertTrue(seventh.beamReady)

        XCTAssertTrue(seventh.equipBeam())
        XCTAssertFalse(seventh.equippedBoosterFromInventory)
        seventh.setAimAngle(.pi * 0.5)
        XCTAssertTrue(seventh.fire())
        XCTAssertTrue(seventh.lastFiredBoosterWasFree)
        _ = stepUntilSettled(&seventh)
        XCTAssertFalse(seventh.freeBeamReady, "Firing free Beam must consume charge completely")
        XCTAssertFalse(seventh.beamReady, "No duplicate second free Beam allowed")
        XCTAssertEqual(seventh.comboCharge, 0)
        XCTAssertEqual(seventh.popStreakCharge, 0)
        _ = blueTarget
    }

    func testRowLightningEmptyTargetDoesNotSelfPopAndOverridesQueuedBombPreview() {
        let stage = StageDefinition(
            id: 974, world: .sunlitCatLoft, stageInWorld: 1, name: "Empty Row Lightning",
            shotsPerCeilingDrop: 12, allowSpecials: false, specialProbability: 0.0, parShots: 10,
            layout: [
                HexCoord(row: 3, col: 0): .cloud,
                HexCoord(row: 3, col: 1): .color(.green),
                HexCoord(row: 3, col: 10): .cloud,
            ],
            palette: [.red, .blue, .green], shotBudget: 10
        )
        var engine = GameEngine(customStage: stage, seed: 61, initialBubble: .bomb)
        XCTAssertTrue(engine.equipTrayBooster(.rowLightning))
        // Aim straight up into empty row 0 col 5 (no occupied neighbors)
        engine.setAimAngle(.pi * 0.5)
        let guide = engine.aimGuide()
        XCTAssertTrue(guide.predictedBlastCoords.isEmpty, "Row Lightning must override queued Bomb preview")
        XCTAssertNil(guide.predictedLightningRow)
        XCTAssertTrue(guide.predictedRowCoords.isEmpty)

        XCTAssertTrue(engine.fire())
        let res = stepUntilSettled(&engine)!
        XCTAssertTrue(res.popped.isEmpty, "Row Lightning hitting an empty lane must not self-pop")
        XCTAssertTrue(res.lightningRows.isEmpty)
        XCTAssertEqual(res.scoreAwarded, 0)
        XCTAssertEqual(engine.status, .ready)
    }

    func testInventoryBeamSnapshotRoundTripsAndAllFourTrayBoostersPreserveSelection() {
        let stage = StageCatalog.stage(id: 1)!
        for tray in TrayBoosterKind.allCases {
            var engine = GameEngine(customStage: stage, seed: 70)
            engine.setAimAngle(25.0 * .pi / 180.0)
            XCTAssertTrue(engine.fire())
            _ = stepUntilSettled(&engine)
            XCTAssertTrue(engine.equipTrayBooster(tray))
            XCTAssertTrue(engine.equippedBoosterFromInventory)
            let snap = engine.makeSnapshot()!
            let decoded = SavedRunSnapshot.decode(from: snap.encode())
            XCTAssertNotNil(decoded, "Inventory-funded \(tray) snapshot must decode cleanly")
            let restored = GameEngine(snapshot: decoded!)
            XCTAssertEqual(restored.equippedBooster, tray.boosterKind)
            XCTAssertTrue(restored.equippedBoosterFromInventory)
        }
    }

    func testSuperBeamMissResetsPartialStreakButPreservesEarnedFreeBeam() {
        let stage = StageDefinition(
            id: 975, world: .redPandaGrove, stageInWorld: 1, name: "Super Beam Streak Rule",
            shotsPerCeilingDrop: 12, allowSpecials: false, specialProbability: 0.0, parShots: 10,
            layout: [HexCoord(row: 0, col: 0): .color(.green)],
            palette: [.red, .green], shotBudget: 10
        )
        // Partial streak 6 (default) resets to 0 on non-popping Super Beam miss.
        var defaultEngine = GameEngine(customStage: stage, seed: 75, superBeamAvailable: true)
        defaultEngine.debugSetPopStreakCharge(6)
        XCTAssertTrue(defaultEngine.equipSuperBeam())
        defaultEngine.setAimAngle(25.0 * .pi / 180.0)
        XCTAssertTrue(defaultEngine.fire())
        let miss1 = stepUntilSettled(&defaultEngine)!
        XCTAssertTrue(miss1.popped.isEmpty)
        XCTAssertEqual(defaultEngine.popStreakCharge, 0)
        XCTAssertEqual(defaultEngine.comboCharge, 0)
        XCTAssertFalse(defaultEngine.freeBeamReady)

        // Partial streak 4 (Quick Spark / fasterFireball) resets to 0 on Super Beam miss.
        var perkEngine = GameEngine(customStage: stage, seed: 76, companionTrait: .fasterFireball, superBeamAvailable: true)
        perkEngine.debugSetPopStreakCharge(4)
        XCTAssertTrue(perkEngine.equipSuperBeam())
        perkEngine.setAimAngle(25.0 * .pi / 180.0)
        XCTAssertTrue(perkEngine.fire())
        let miss2 = stepUntilSettled(&perkEngine)!
        XCTAssertTrue(miss2.popped.isEmpty)
        XCTAssertEqual(perkEngine.popStreakCharge, 0)
        XCTAssertFalse(perkEngine.freeBeamReady)

        // Already-earned free Beam (7/7) survives a non-popping Super Beam miss.
        var earnedEngine = GameEngine(customStage: stage, seed: 77, superBeamAvailable: true)
        earnedEngine.debugSetPopStreakCharge(7)
        XCTAssertTrue(earnedEngine.equipSuperBeam())
        earnedEngine.setAimAngle(25.0 * .pi / 180.0)
        XCTAssertTrue(earnedEngine.fire())
        _ = stepUntilSettled(&earnedEngine)
        XCTAssertTrue(earnedEngine.freeBeamReady)
    }
}
