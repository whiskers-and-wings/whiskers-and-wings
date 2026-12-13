import XCTest
@testable import WhiskersCore

final class Stage1FeelAndCraftTests: XCTestCase {
    func testAimGuidePredictsSnapCellAndMatchingClusterWithoutMutatingGrid() {
        var grid = HexGrid(parityOffset: 0)
        // Two green bubbles centered directly above the launcher (col 5 & col 4 on row 0)
        let c1 = HexCoord(row: 0, col: 4)
        let c2 = HexCoord(row: 0, col: 5)
        let decoy = HexCoord(row: 0, col: 6)
        grid.set(.color(.green), at: c1)
        grid.set(.color(.green), at: c2)
        grid.set(.color(.red), at: decoy)
        let snapshot = grid

        let guideMatch = Ballistics.computeAimGuide(
            grid: grid,
            origin: HexGrid.launcherOrigin,
            angleRadians: .pi * 0.5,
            maxBounces: 1,
            piercing: false,
            bubbleKind: .color(.green)
        )

        XCTAssertEqual(grid, snapshot, "Aim preview must never mutate the live grid")
        XCTAssertNotNil(guideMatch.predictedSnapCoord)
        XCTAssertNil(grid.bubble(at: guideMatch.predictedSnapCoord!), "Predicted snap must be empty")
        XCTAssertTrue(guideMatch.predictedMatchCoords.contains(c1))
        XCTAssertTrue(guideMatch.predictedMatchCoords.contains(c2))
        XCTAssertFalse(guideMatch.predictedMatchCoords.contains(decoy))

        // Firing a blue bubble at the same spot should predict a snap cell but NO match
        let guideNoMatch = Ballistics.computeAimGuide(
            grid: grid,
            origin: HexGrid.launcherOrigin,
            angleRadians: .pi * 0.5,
            maxBounces: 1,
            piercing: false,
            bubbleKind: .color(.blue)
        )
        XCTAssertEqual(guideNoMatch.predictedSnapCoord, guideMatch.predictedSnapCoord)
        XCTAssertTrue(guideNoMatch.predictedMatchCoords.isEmpty)
    }

    func testBeamAimGuideHasNoSnapPrediction() {
        var engine = GameEngine(stageId: 1, seed: 42)
        engine.debugSetComboCharge(GameEngine.beamChargeThreshold)
        XCTAssertTrue(engine.equipBeam())
        let guide = engine.aimGuide()
        XCTAssertFalse(guide.bounced)
        XCTAssertNil(guide.predictedSnapCoord)
        XCTAssertTrue(guide.predictedMatchCoords.isEmpty)
        XCTAssertNotNil(guide.beamEndpoint)
        XCTAssertFalse(guide.predictedBeamCoords.isEmpty)
    }

    func testBankShotBounceTrackingAndBonusAwarded() {
        var grid = HexGrid(parityOffset: 0)
        // Cluster of reds on the upper-left wall so a sharp bank off the right or left wall pops them
        grid.set(.color(.red), at: HexCoord(row: 0, col: 0))
        grid.set(.color(.red), at: HexCoord(row: 0, col: 1))
        grid.set(.color(.red), at: HexCoord(row: 1, col: 0))

        // Verify projectile tracks bouncedDuringFlight persistently across substeps
        let velocity = Ballistics.velocity(forAngleRadians: 155.0 * .pi / 180.0)
        var proj = ActiveProjectile(position: HexGrid.launcherOrigin, velocity: velocity, kind: .color(.red))
        XCTAssertFalse(proj.bouncedDuringFlight)
        var collided = false
        for _ in 0..<240 {
            if Ballistics.stepProjectile(&proj, grid: grid, dt: 1.0 / 60.0) {
                collided = true
                break
            }
        }
        XCTAssertTrue(collided)
        XCTAssertTrue(proj.bouncedDuringFlight, "Wall reflection must persist on bouncedDuringFlight until impact")

        // Full engine test: find a bounced angle that yields a predicted match on Stage 1 and fire it
        var engine = GameEngine(stageId: 1, seed: 101)
        var foundAngle: Double?
        for deg in stride(from: 18.0, through: 162.0, by: 1.0) {
            let rad = deg * .pi / 180.0
            engine.setAimAngle(rad)
            let g = engine.aimGuide()
            if g.bounced && !g.predictedMatchCoords.isEmpty {
                foundAngle = rad
                break
            }
        }
        if foundAngle == nil {
            XCTAssertTrue(engine.swapBubbles())
            for deg in stride(from: 18.0, through: 162.0, by: 1.0) {
                let rad = deg * .pi / 180.0
                engine.setAimAngle(rad)
                let g = engine.aimGuide()
                if g.bounced && !g.predictedMatchCoords.isEmpty {
                    foundAngle = rad
                    break
                }
            }
        }
        guard let bankAngle = foundAngle else {
            XCTFail("Expected at least one bank-shot match angle on Stage 1")
            return
        }

        engine.setAimAngle(bankAngle)
        XCTAssertTrue(engine.fire())
        var resolution: ShotResolution?
        for _ in 0..<300 {
            if let res = engine.step(dt: 1.0 / 60.0) {
                resolution = res
                break
            }
        }
        guard let res = resolution else {
            XCTFail("Expected bank shot to settle")
            return
        }
        XCTAssertTrue(res.bankShotMatch)
        XCTAssertGreaterThan(res.bankShotBonus, 0)
        XCTAssertEqual(engine.bankShotCount, 1)
    }

    func testPlayerStatsRecordAndMigrateLegacyV1ProgressCleanly() {
        // Legacy v1 payload without `stats` field must decode with zeroed PlayerStats
        let legacyJSON = """
        {
          "highestUnlockedStage": 4,
          "stageRecords": { "1": { "bestScore": 1400, "stars": 3 } },
          "endlessHighScore": 2100,
          "lastEndlessSeed": 99,
          "dailyBestScores": {},
          "dailyStreak": 2,
          "lastCompletedDailyKey": "2026-12-04",
          "unlockedDailyFactIds": [1]
        }
        """.data(using: .utf8)

        var progress = PlayerProgress.decode(from: legacyJSON)
        XCTAssertEqual(progress.highestUnlockedStage, 4)
        XCTAssertEqual(progress.stats, PlayerStats())

        let res = ShotResolution(
            snappedCoord: HexCoord(row: 2, col: 3),
            snappedKind: .color(.red),
            snappedPosition: Point2D(x: 7, y: 4),
            bombDetonated: false,
            fireballPierced: false,
            popped: [
                BubblePlacement(coord: HexCoord(row: 2, col: 3), kind: .color(.red), position: Point2D(x: 7, y: 4)),
                BubblePlacement(coord: HexCoord(row: 2, col: 4), kind: .color(.red), position: Point2D(x: 9, y: 4)),
                BubblePlacement(coord: HexCoord(row: 2, col: 5), kind: .color(.red), position: Point2D(x: 11, y: 4)),
            ],
            dropped: [
                BubblePlacement(coord: HexCoord(row: 3, col: 4), kind: .color(.blue), position: Point2D(x: 10, y: 6)),
                BubblePlacement(coord: HexCoord(row: 3, col: 5), kind: .color(.green), position: Point2D(x: 12, y: 6)),
            ],
            crackedIce: [
                BubblePlacement(coord: HexCoord(row: 1, col: 3), kind: .color(.yellow), position: Point2D(x: 7, y: 2)),
            ],
            lightningRows: [2, 3],
            lightningVisualYs: [4.0, 6.0],
            bucketHits: [2, 1],
            scoreAwarded: 500,
            dropBonus: 40,
            bucketBonus: 350,
            bankShotMatch: true,
            bankShotBonus: 15,
            comboCount: 4,
            ceilingDropped: false,
            endlessRowPushed: false,
            statusAfterShot: .ready
        )

        progress.recordShotResolution(res, runBankShots: 2)
        XCTAssertEqual(progress.stats.totalPops, 3)
        XCTAssertEqual(progress.stats.totalDrops, 2)
        XCTAssertEqual(progress.stats.maxSingleDrop, 2)
        XCTAssertEqual(progress.stats.totalBankShots, 1)
        XCTAssertEqual(progress.stats.maxBankShotsInRun, 2)
        XCTAssertEqual(progress.stats.totalIceCracked, 1)
        XCTAssertEqual(progress.stats.totalLightningRowsCleared, 2)
        XCTAssertEqual(progress.stats.maxLightningChain, 2)
        XCTAssertEqual(progress.stats.centerBucketHits, 1)
        XCTAssertEqual(progress.stats.maxComboEver, 4)
        XCTAssertEqual(progress.stats.totalShotsFired, 1)

        let roundTripped = PlayerProgress.decode(from: progress.encode())
        XCTAssertEqual(roundTripped, progress)
    }
}
