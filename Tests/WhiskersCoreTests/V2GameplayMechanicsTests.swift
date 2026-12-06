import XCTest
@testable import WhiskersCore

final class V2GameplayMechanicsTests: XCTestCase {
    func testFloorScoringBucketsAreSymmetricAndDeterministic() {
        XCTAssertEqual(HexGrid.bucketValues, [50, 100, 250, 100, 50])
        XCTAssertEqual(HexGrid.bucketIndex(forX: 0.5), 0)
        XCTAssertEqual(HexGrid.bucketIndex(forX: HexGrid.boardWidth * 0.5), 2)
        XCTAssertEqual(HexGrid.bucketIndex(forX: HexGrid.boardWidth - 0.5), 4)
        XCTAssertEqual(HexGrid.bucketBonus(forX: HexGrid.boardWidth * 0.5), 250)
    }

    func testIceBubbleDoesNotColorMatchUntilCrackedByAdjacentPop() {
        var grid = HexGrid(parityOffset: 0)
        // Two reds + shot red at (1, 1) adjacent to frozen blue at (1, 2)
        grid.set(.color(.red), at: HexCoord(row: 0, col: 1))
        grid.set(.color(.red), at: HexCoord(row: 0, col: 2))
        grid.set(.ice(.red), at: HexCoord(row: 1, col: 2))
        // Frozen red must NOT match with adjacent reds
        XCTAssertTrue(grid.matchingCluster(from: HexCoord(row: 0, col: 1)).isEmpty)

        // Add third regular red at (1, 1): cluster matches and cracks adjacent ice at (1, 2)
        grid.set(.color(.red), at: HexCoord(row: 1, col: 1))
        let matched = grid.matchingCluster(from: HexCoord(row: 1, col: 1))
        XCTAssertEqual(matched.count, 3)
        XCTAssertFalse(matched.contains(HexCoord(row: 1, col: 2)))

        let cracked = grid.crackAdjacentIce(around: matched)
        XCTAssertEqual(cracked, [HexCoord(row: 1, col: 2)])
        XCTAssertEqual(grid.bubble(at: HexCoord(row: 1, col: 2)), .color(.red))
    }

    func testLightningBubbleClearsEntireLogicalRowIncludingStoneAndIce() {
        var grid = HexGrid(parityOffset: 0)
        grid.set(.stone, at: HexCoord(row: 2, col: 0))
        grid.set(.ice(.blue), at: HexCoord(row: 2, col: 1))
        grid.set(.lightning, at: HexCoord(row: 2, col: 5))
        grid.set(.color(.green), at: HexCoord(row: 2, col: 10))
        grid.set(.color(.yellow), at: HexCoord(row: 0, col: 5))

        let zapped = grid.lightningRowCoords(for: HexCoord(row: 2, col: 5))
        XCTAssertEqual(zapped, Set([
            HexCoord(row: 2, col: 0),
            HexCoord(row: 2, col: 1),
            HexCoord(row: 2, col: 5),
            HexCoord(row: 2, col: 10),
        ]))
        XCTAssertFalse(zapped.contains(HexCoord(row: 0, col: 5)))
    }

    func testChameleonBubbleCyclesColorsEveryShot() {
        var grid = HexGrid(parityOffset: 0)
        let coord = HexCoord(row: 0, col: 3)
        grid.set(.chameleon(.red, .blue), at: coord)
        XCTAssertEqual(grid.bubble(at: coord)?.bubbleColor, .red)

        grid.cycleChameleons()
        XCTAssertEqual(grid.bubble(at: coord), .chameleon(.blue, .red))
        XCTAssertEqual(grid.bubble(at: coord)?.bubbleColor, .blue)

        grid.cycleChameleons()
        XCTAssertEqual(grid.bubble(at: coord), .chameleon(.red, .blue))
    }

    func testComboChargeActivatesPiercingFireball() {
        var engine = GameEngine(stageId: 1, seed: 42)
        XCTAssertEqual(engine.comboCharge, 0)
        XCTAssertFalse(engine.fireballReady)
        XCTAssertFalse(engine.activateFireball())

        // Manually charge to threshold and activate
        engine.debugSetComboCharge(GameEngine.comboChargeThreshold)
        XCTAssertTrue(engine.fireballReady)
        XCTAssertTrue(engine.activateFireball())
        XCTAssertEqual(engine.currentBubble, .fireball)
        XCTAssertFalse(engine.fireballReady)

        // Firing Fireball straight up pierces through multiple rows all the way to the ceiling!
        engine.setAimAngle(.pi * 0.5)
        XCTAssertTrue(engine.fire())
        var resolution: ShotResolution?
        for _ in 0..<240 {
            if let res = engine.step(dt: 1.0 / 60.0) {
                resolution = res
                break
            }
        }
        XCTAssertNotNil(resolution)
        XCTAssertTrue(resolution!.fireballPierced)
        XCTAssertGreaterThanOrEqual(resolution!.popped.count, 5, "Fireball should pierce through multiple rows")
    }

    func testDailyChallengeIsDeterministicAndAnchored() {
        let stageA = DailyChallenge.stage(forDateKey: "2026-12-05")
        let stageB = DailyChallenge.stage(forDateKey: "2026-12-05")
        let stageOther = DailyChallenge.stage(forDateKey: "2026-12-06")

        XCTAssertEqual(stageA, stageB)
        XCTAssertNotEqual(stageA.layout, stageOther.layout)

        let grid = HexGrid(parityOffset: stageA.initialParity, cells: stageA.layout)
        XCTAssertTrue(grid.floatingCoords().isEmpty, "Daily stage must be 100% ceiling-anchored")
        let maxRow = stageA.layout.keys.map(\.row).max() ?? 0
        XCTAssertGreaterThanOrEqual(maxRow, 9)
        XCTAssertLessThanOrEqual(maxRow, 11)
        _ = grid.remainingColors()
    }

    func testLaterStagesIncludeIceLightningAndChameleonTiles() {
        let world2 = StageCatalog.stages(in: .sunlitCatLoft)
        let world3 = StageCatalog.stages(in: .songbirdCanopy)

        XCTAssertTrue(world2.contains { stage in
            stage.layout.values.contains { if case .ice = $0 { return true }; return false }
        }, "World 2 should introduce Ice bubbles")
        XCTAssertTrue(world2.contains { stage in
            stage.layout.values.contains(.lightning)
        }, "World 2 should introduce Lightning bubbles")
        XCTAssertTrue(world3.contains { stage in
            stage.layout.values.contains { if case .chameleon = $0 { return true }; return false }
        }, "World 3 should introduce Chameleon bubbles")
    }

    func testV1ProgressAndPreferencesMigrateCleanly() {
        let v1ProgressJSON = Data("""
        {"highestUnlockedStage":7,"stageRecords":{"1":{"bestScore":1500,"stars":3}},"endlessHighScore":4200,"lastEndlessSeed":123}
        """.utf8)
        let progress = PlayerProgress.decode(from: v1ProgressJSON)
        XCTAssertEqual(progress.highestUnlockedStage, 7)
        XCTAssertEqual(progress.stageRecords[1], StageRecord(bestScore: 1500, stars: 3))
        XCTAssertEqual(progress.endlessHighScore, 4200)
        XCTAssertEqual(progress.dailyStreak, 0)
        XCTAssertTrue(progress.dailyBestScores.isEmpty)

        var mutable = progress
        mutable.recordDailyWin(dateKey: "2026-12-05", score: 2500)
        XCTAssertEqual(mutable.dailyStreak, 1)
        XCTAssertEqual(mutable.dailyBestScores["2026-12-05"], 2500)
        mutable.recordDailyWin(dateKey: "2026-12-06", score: 3100)
        XCTAssertEqual(mutable.dailyStreak, 2)
        XCTAssertEqual(mutable.activeDailyStreak(asOf: "2026-12-06"), 2)
        XCTAssertEqual(mutable.activeDailyStreak(asOf: "2026-12-07"), 2)
        XCTAssertEqual(mutable.activeDailyStreak(asOf: "2026-12-08"), 0)
        // Out-of-order past date must not regress active streak
        mutable.recordDailyWin(dateKey: "2026-12-04", score: 1900)
        XCTAssertEqual(mutable.dailyStreak, 2)
        XCTAssertEqual(mutable.lastCompletedDailyKey, "2026-12-06")

        let v1PrefsJSON = Data("""
        {"soundEnabled":true,"hapticsEnabled":false,"colorblindMode":"highContrast","unlockAllStages":true}
        """.utf8)
        let prefs = GamePreferences.decode(from: v1PrefsJSON)
        XCTAssertTrue(prefs.soundEnabled)
        XCTAssertFalse(prefs.hapticsEnabled)
        XCTAssertEqual(prefs.colorblindMode, .highContrast)
        XCTAssertTrue(prefs.unlockAllStages)
        XCTAssertFalse(prefs.ambientEnabled)
    }
}
