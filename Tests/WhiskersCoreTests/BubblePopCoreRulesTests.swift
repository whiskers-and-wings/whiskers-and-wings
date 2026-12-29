import XCTest
@testable import WhiskersCore

final class BubblePopCoreRulesTests: XCTestCase {
    private func stepUntilSettled(_ engine: inout GameEngine, dt: Double = 1.0 / 60.0, maxSteps: Int = 360) -> ShotResolution? {
        for _ in 0..<maxSteps {
            if let res = engine.step(dt: dt) {
                return res
            }
        }
        return nil
    }

    func testShotBudgetStageNeverDropsCeilingAndLosesAtZeroShots() {
        let stage = StageDefinition(
            id: 950,
            world: .redPandaGrove,
            stageInWorld: 1,
            name: "Pure Shot Budget",
            shotsPerCeilingDrop: 2,
            allowSpecials: false,
            specialProbability: 0.0,
            parShots: 3,
            layout: [
                HexCoord(row: 0, col: 0): .color(.blue),
                HexCoord(row: 0, col: 10): .color(.green),
            ],
            palette: [.red, .blue, .green],
            objective: .clearAll,
            shotBudget: 3,
            ceilingDropInterval: nil,
            starThresholds: [500, 1500, 2500]
        )

        var engine = GameEngine(customStage: stage, seed: 11, initialBubble: .color(.red))
        XCTAssertEqual(engine.remainingShots, 3)
        XCTAssertNil(engine.ceilingDropInterval)

        for i in 1...3 {
            engine.setAimAngle(.pi * 0.5)
            XCTAssertTrue(engine.fire())
            XCTAssertEqual(engine.remainingShots, 3 - i, "Shot counter should decrement immediately on fire")
            let res = stepUntilSettled(&engine)
            XCTAssertNotNil(res)
            XCTAssertFalse(res!.ceilingDropped, "Shot-budget stage with nil ceilingDropInterval must never drop ceiling")
            XCTAssertEqual(engine.grid.ceilingDropOffset, 0)
            if i < 3 {
                XCTAssertEqual(engine.status, .ready)
            } else {
                XCTAssertEqual(engine.status, .lost)
            }
        }
    }

    func testOptionalCeilingDropIntervalMixInWorksAlongsideShotBudget() {
        let stage = StageDefinition(
            id: 951,
            world: .songbirdCanopy,
            stageInWorld: 1,
            name: "Ceiling Mix-In",
            shotsPerCeilingDrop: 2,
            allowSpecials: false,
            specialProbability: 0.0,
            parShots: 4,
            layout: [
                HexCoord(row: 0, col: 0): .color(.blue),
                HexCoord(row: 0, col: 5): .color(.green),
                HexCoord(row: 0, col: 10): .color(.yellow),
            ],
            palette: [.red, .blue, .green, .yellow],
            objective: .clearAll,
            shotBudget: 5,
            ceilingDropInterval: 2,
            starThresholds: [500, 1200, 2000]
        )

        var engine = GameEngine(customStage: stage, seed: 22, initialBubble: .color(.red))
        XCTAssertEqual(engine.remainingShots, 5)
        XCTAssertEqual(engine.ceilingDropInterval, 2)
        XCTAssertEqual(engine.shotsUntilCeilingDrop, 2)

        // Shot 1
        engine.setAimAngle(.pi * 0.5)
        XCTAssertTrue(engine.fire())
        let res1 = stepUntilSettled(&engine)
        XCTAssertFalse(res1!.ceilingDropped)
        XCTAssertEqual(engine.grid.ceilingDropOffset, 0)

        // Shot 2 -> ceiling drops AND shot budget decreases
        engine.setAimAngle(.pi * 0.5)
        XCTAssertTrue(engine.fire())
        let res2 = stepUntilSettled(&engine)
        XCTAssertTrue(res2!.ceilingDropped)
        XCTAssertEqual(engine.grid.ceilingDropOffset, 1)
        XCTAssertEqual(engine.remainingShots, 3)

        // Extra ceiling trait grants +2 bonus shots AND +1 first ceiling shot on mix-in stage
        let traitEngine = GameEngine(customStage: stage, seed: 22, companionTrait: .extraCeilingShot, initialBubble: .color(.red))
        XCTAssertEqual(traitEngine.remainingShots, 7)
        XCTAssertEqual(traitEngine.shotsUntilCeilingDrop, 3)
    }

    func testClearTopRowObjectiveWinsImmediatelyWhenRowZeroIsCleared() {
        let stage = StageDefinition(
            id: 952,
            world: .sunlitCatLoft,
            stageInWorld: 1,
            name: "Crown Clear",
            shotsPerCeilingDrop: 10,
            allowSpecials: false,
            specialProbability: 0.0,
            parShots: 5,
            layout: [
                HexCoord(row: 0, col: 4): .color(.red),
                HexCoord(row: 0, col: 5): .color(.red),
                HexCoord(row: 1, col: 0): .color(.blue),
                HexCoord(row: 2, col: 0): .color(.green),
            ],
            palette: [.red, .blue, .green],
            objective: .clearTopRow,
            shotBudget: 6,
            ceilingDropInterval: nil,
            starThresholds: [500, 1500, 2500]
        )

        var engine = GameEngine(customStage: stage, seed: 33, initialBubble: .color(.red))
        engine.setAimAngle(.pi * 0.5)
        XCTAssertTrue(engine.fire())
        let res = stepUntilSettled(&engine)
        XCTAssertNotNil(res)
        XCTAssertEqual(engine.status, .won)
        XCTAssertFalse(engine.grid.cells.keys.contains(where: { $0.row == 0 }))
        XCTAssertEqual(res!.finaleShotCount, 5)
        XCTAssertEqual(res!.finaleBucketHits.count, 5)
        XCTAssertGreaterThanOrEqual(res!.remainingShotBonus, 2500)
    }

    func testScoreBasedStarThresholdsAndDeterministicWinFinaleBonus() {
        let stage = StageDefinition(
            id: 953,
            world: .redPandaGrove,
            stageInWorld: 1,
            name: "Star Thresholds",
            shotsPerCeilingDrop: 10,
            allowSpecials: false,
            specialProbability: 0.0,
            parShots: 5,
            layout: [
                HexCoord(row: 0, col: 4): .color(.red),
                HexCoord(row: 0, col: 5): .color(.red),
            ],
            palette: [.red],
            objective: .clearAll,
            shotBudget: 5,
            ceilingDropInterval: nil,
            starThresholds: [500, 1500, 2200]
        )

        var e1 = GameEngine(customStage: stage, seed: 44, initialBubble: .color(.red))
        var e2 = GameEngine(customStage: stage, seed: 44, initialBubble: .color(.red))
        XCTAssertEqual(e1.projectedStarsForPuzzle(), 0)

        e1.setAimAngle(.pi * 0.5)
        e2.setAimAngle(.pi * 0.5)
        XCTAssertTrue(e1.fire())
        XCTAssertTrue(e2.fire())
        let r1 = stepUntilSettled(&e1)!
        let r2 = stepUntilSettled(&e2)!

        XCTAssertEqual(r1.finaleShotCount, 4)
        XCTAssertEqual(r1.finaleBucketHits, r2.finaleBucketHits, "Win finale bucket hits must be deterministic per seed")
        XCTAssertEqual(r1.remainingShotBonus, r2.remainingShotBonus)
        let expectedLaunchBonus = 4 * 500
        let expectedBasket = r1.finaleBucketHits.reduce(0) { $0 + HexGrid.bucketValues[$1] }
        XCTAssertEqual(r1.remainingShotBonus, expectedLaunchBonus + expectedBasket)
        XCTAssertEqual(e1.score, e2.score)
        XCTAssertEqual(e1.starsForCurrentPuzzle(), 3, "Score >= 2200 should earn 3 stars")
    }

    func testAimGuideDefaultsToTwoBouncesAndMatchesFlightPhysics() {
        let grid = HexGrid(parityOffset: 0, ceilingDropOffset: 0, cells: [
            HexCoord(row: 0, col: 5): .color(.blue),
        ])
        let origin = HexGrid.launcherOrigin
        // Steep angle that bounces off right then left wall exactly twice before reaching ceiling
        let twoBounceAngle = 32.0 * .pi / 180.0
        let guide = Ballistics.computeAimGuide(grid: grid, origin: origin, angleRadians: twoBounceAngle)
        XCTAssertTrue(guide.bounced)
        XCTAssertEqual(guide.points.count, 4, "Default 2-bounce aim guide should include origin, 2 wall vertices, and ceiling/bubble endpoint")

        var proj = ActiveProjectile(position: origin, velocity: Ballistics.velocity(forAngleRadians: twoBounceAngle), kind: .color(.red))
        var bouncedCount = 0
        for _ in 0..<240 {
            let hit = Ballistics.stepProjectile(&proj, grid: grid, dt: 1.0 / 60.0)
            if proj.bouncedOnLastStep { bouncedCount += 1 }
            if hit { break }
        }
        XCTAssertEqual(bouncedCount, 2)
        XCTAssertEqual(proj.position.x, guide.points.last!.x, accuracy: 1e-6)
        XCTAssertEqual(proj.position.y, guide.points.last!.y, accuracy: 1e-6)
    }

    func testLegacyV040SnapshotAndPreferencesMigrateCleanly() {
        let stage = StageCatalog.stage(id: 1)!
        let grid = HexGrid(parityOffset: 0, ceilingDropOffset: 0, cells: stage.layout)
        let rng = DeterministicRNG(seed: 123)
        let legacyJSON = Data("""
        {
          "mode": { "puzzle": { "stageId": 1 } },
          "endlessWorld": 0,
          "grid": \(String(data: try! JSONEncoder().encode(grid), encoding: .utf8)!),
          "rng": \(String(data: try! JSONEncoder().encode(rng), encoding: .utf8)!),
          "currentBubble": { "color": { "_0": 0 } },
          "nextBubble": { "color": { "_0": 1 } },
          "aimAngleRadians": 1.5707963267948966,
          "score": 400,
          "comboCount": 1,
          "comboCharge": 4,
          "shotsFired": 3,
          "shotsUntilCeilingDrop": 8,
          "missesUntilRowPush": 0,
          "poppedCount": 4,
          "droppedCount": 0,
          "bankShotCount": 0,
          "endlessRowsPushed": 0,
          "remainingLanternCoords": [],
          "cameraTopRow": 8.0
        }
        """.utf8)
        let snap = SavedRunSnapshot.decode(from: legacyJSON)
        XCTAssertNotNil(snap)
        XCTAssertEqual(snap?.shotsRemaining, max(0, stage.shotBudget - 3))
        XCTAssertEqual(snap?.bonusShotsAwarded, 0)

        let legacyPrefsJSON = Data("""
        { "soundEnabled": true, "ambientEnabled": false, "hapticsEnabled": true }
        """.utf8)
        let prefs = GamePreferences.decode(from: legacyPrefsJSON)
        XCTAssertTrue(prefs.adaptiveAssistsEnabled)
        XCTAssertEqual(prefs.packMilestoneChoice, .unasked)
    }

    func testCuratedStagesUseShotBudgetsWithOptionalCeilingMixIns() {
        XCTAssertEqual(StageCatalog.stages.count, 30)
        for stage in StageCatalog.stages {
            XCTAssertGreaterThanOrEqual(stage.shotBudget, 20, "Stage \(stage.id) shotBudget too low")
            XCTAssertEqual(stage.starThresholds.count, 3)
            XCTAssertLessThan(stage.starThresholds[0], stage.starThresholds[1])
            XCTAssertLessThan(stage.starThresholds[1], stage.starThresholds[2])
        }
        let shotBudgetOnlyCount = StageCatalog.stages.filter { $0.ceilingDropInterval == nil }.count
        XCTAssertGreaterThanOrEqual(shotBudgetOnlyCount, 24, "Most stages should use pure Bubble Pop shot budgets")
    }
}
