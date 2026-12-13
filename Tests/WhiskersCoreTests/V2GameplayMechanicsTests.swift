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

    func testComboChargeEquipsCancelsAndFiresColumnBeam() {
        var engine = GameEngine(stageId: 1, seed: 42)
        XCTAssertEqual(engine.comboCharge, 0)
        XCTAssertFalse(engine.beamReady)
        XCTAssertFalse(engine.equipBeam())
        XCTAssertNil(engine.equippedBooster)

        // Manually charge to 18-bubble threshold and equip/cancel cleanly
        engine.debugSetComboCharge(GameEngine.beamChargeThreshold)
        XCTAssertTrue(engine.beamReady)
        XCTAssertTrue(engine.equipBeam())
        XCTAssertEqual(engine.equippedBooster, .beam)
        XCTAssertTrue(engine.cancelBooster())
        XCTAssertNil(engine.equippedBooster)
        XCTAssertEqual(engine.comboCharge, GameEngine.beamChargeThreshold, "Cancelling Beam must preserve charge")

        // Re-equip and fire straight up through the column!
        XCTAssertTrue(engine.equipBeam())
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
        XCTAssertEqual(resolution!.beamKindFired, .beam)
        XCTAssertNotNil(resolution!.beamOrigin)
        XCTAssertNotNil(resolution!.beamEndpoint)
        XCTAssertFalse(resolution!.didSnap, "Column Beam clears a column and never snaps onto the grid")
        XCTAssertGreaterThanOrEqual(resolution!.popped.count, 4, "Column Beam should break through multiple rows")
        XCTAssertEqual(engine.comboCharge, 0, "Firing Beam consumes the charge meter")
    }

    func testBeamEquipCancelAndFirePreservesHeldBombInQueue() {
        let stage = StageDefinition(
            id: 25,
            world: .songbirdCanopy,
            stageInWorld: 5,
            name: "Beam Queue Preservation",
            shotsPerCeilingDrop: 10,
            allowSpecials: true,
            specialProbability: 0.14,
            parShots: 20,
            layout: [
                HexCoord(row: 0, col: 0): .color(.blue),
                HexCoord(row: 0, col: 5): .color(.red),
                HexCoord(row: 1, col: 5): .color(.green),
                HexCoord(row: 0, col: 10): .color(.yellow),
            ],
            palette: [.red, .blue, .green, .yellow],
            objective: .clearAll
        )
        var engine = GameEngine(customStage: stage, seed: 11, initialBubble: .bomb)
        let originalNext = engine.nextBubble
        let originalUpcoming = engine.upcomingBubble

        engine.debugSetComboCharge(GameEngine.beamChargeThreshold)
        XCTAssertTrue(engine.equipBeam())
        XCTAssertEqual(engine.equippedBooster, .beam)
        XCTAssertEqual(engine.currentBubble, .bomb, "Equipping Beam must leave held Bomb untouched")
        XCTAssertEqual(engine.nextBubble, originalNext)
        XCTAssertEqual(engine.upcomingBubble, originalUpcoming)
        XCTAssertFalse(engine.swapBubbles(), "Swap is disabled while a Beam is equipped")

        XCTAssertTrue(engine.cancelBooster())
        XCTAssertNil(engine.equippedBooster)
        XCTAssertEqual(engine.currentBubble, .bomb)
        XCTAssertEqual(engine.nextBubble, originalNext)
        XCTAssertEqual(engine.upcomingBubble, originalUpcoming)

        XCTAssertTrue(engine.equipBeam())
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
        XCTAssertEqual(resolution!.beamKindFired, .beam)
        XCTAssertFalse(resolution!.didSnap)
        XCTAssertEqual(engine.status, .ready)
        XCTAssertEqual(engine.currentBubble, .bomb, "Held Bomb must remain in currentBubble after Beam resolves")
        XCTAssertEqual(engine.nextBubble, originalNext)
    }

    func testEngineIceCracksOnAdjacentPopAndPopsOnFollowUpShot() {
        let stage = StageDefinition(
            id: 14,
            world: .sunlitCatLoft,
            stageInWorld: 4,
            name: "Engine Ice Thaw",
            shotsPerCeilingDrop: 10,
            allowSpecials: false,
            specialProbability: 0.0,
            parShots: 12,
            layout: [
                HexCoord(row: 0, col: 0): .color(.green), // keep stage alive after red pop
                HexCoord(row: 0, col: 4): .color(.red),
                HexCoord(row: 0, col: 5): .color(.red),
                HexCoord(row: 0, col: 6): .ice(.blue),
                HexCoord(row: 0, col: 7): .color(.blue),
            ],
            palette: [.red, .blue, .green],
            objective: .clearAll
        )
        var engine = GameEngine(customStage: stage, seed: 77, initialBubble: .color(.red))

        // Shot 1: fire straight up into (0,4)/(0,5) red pair -> snaps at (1,4), pops 3 reds, cracks (0,6) ice!
        engine.setAimAngle(.pi * 0.5)
        XCTAssertTrue(engine.fire())
        var res1: ShotResolution?
        for _ in 0..<240 {
            if let res = engine.step(dt: 1.0 / 60.0) {
                res1 = res
                break
            }
        }
        XCTAssertNotNil(res1)
        XCTAssertTrue(res1!.didSnap)
        XCTAssertEqual(res1!.popped.count, 3)
        XCTAssertEqual(res1!.crackedIce.map(\.coord), [HexCoord(row: 0, col: 6)])
        XCTAssertEqual(engine.grid.bubble(at: HexCoord(row: 0, col: 6)), .color(.blue))

        // Shot 2: fire a blue bubble into the thawed (0,6) + (0,7) pair and verify the thawed bubble now pops!
        let followUpStage = StageDefinition(
            id: 14,
            world: .sunlitCatLoft,
            stageInWorld: 4,
            name: "Engine Ice Pop After Thaw",
            shotsPerCeilingDrop: 10,
            allowSpecials: false,
            specialProbability: 0.0,
            parShots: 12,
            layout: engine.grid.cells,
            palette: [.blue, .green],
            objective: .clearAll
        )
        var followUpEngine = GameEngine(customStage: followUpStage, seed: 78, initialBubble: .color(.blue))
        let targetCenter = followUpEngine.grid.center(for: HexCoord(row: 0, col: 6))
        let angleToThawed = Ballistics.aimAngle(from: HexGrid.launcherOrigin, toward: targetCenter)!
        followUpEngine.setAimAngle(angleToThawed)
        XCTAssertTrue(followUpEngine.fire())
        var res2: ShotResolution?
        for _ in 0..<240 {
            if let res = followUpEngine.step(dt: 1.0 / 60.0) {
                res2 = res
                break
            }
        }
        XCTAssertNotNil(res2)
        XCTAssertTrue(res2!.didSnap)
        XCTAssertEqual(res2!.popped.count, 3)
        XCTAssertTrue(res2!.popped.map(\.coord).contains(HexCoord(row: 0, col: 6)))
        XCTAssertNil(followUpEngine.grid.bubble(at: HexCoord(row: 0, col: 6)))
    }

    func testEngineLightningDirectContactCascadesAcrossAdjacentRows() {
        let stage = StageDefinition(
            id: 20,
            world: .sunlitCatLoft,
            stageInWorld: 10,
            name: "Engine Lightning Cascade",
            shotsPerCeilingDrop: 10,
            allowSpecials: false,
            specialProbability: 0.0,
            parShots: 12,
            layout: [
                // Keep a top-row anchor on col 0 so board isn't emptied
                HexCoord(row: 0, col: 0): .color(.green),
                HexCoord(row: 0, col: 5): .color(.blue),
                // Row 1: Stone + Ice + Lightning adjacent to Row 2's Lightning chain
                HexCoord(row: 1, col: 0): .stone,
                HexCoord(row: 1, col: 4): .lightning,
                HexCoord(row: 1, col: 5): .ice(.yellow),
                // Row 2: Lightning at (2, 5) adjacent to (1, 4) and (1, 5), plus Stone at (2, 0)
                HexCoord(row: 2, col: 0): .stone,
                HexCoord(row: 2, col: 5): .lightning,
            ],
            palette: [.red, .blue, .green, .yellow],
            objective: .clearAll
        )
        var engine = GameEngine(customStage: stage, seed: 33, initialBubble: .color(.red))

        // Fire straight up into (2,5) Lightning -> triggers row 2 AND cascades into row 1 Lightning at (1,4)!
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
        XCTAssertTrue(resolution!.didSnap)
        XCTAssertEqual(resolution!.lightningRows, [1, 2], "Lightning must cascade into adjacent-row (r±1) Lightning tiles")
        let poppedCoords = Set(resolution!.popped.map(\.coord))
        XCTAssertTrue(poppedCoords.contains(HexCoord(row: 2, col: 0)), "Row 2 Stone must be cleared by Lightning")
        XCTAssertTrue(poppedCoords.contains(HexCoord(row: 1, col: 0)), "Row 1 Stone must be cleared by chained Lightning")
        XCTAssertTrue(poppedCoords.contains(HexCoord(row: 1, col: 5)), "Row 1 Ice must be cleared by chained Lightning")
    }

    func testEngineBeamTriggersLightningCascadeAndFloatingDrop() {
        let stage = StageDefinition(
            id: 20,
            world: .sunlitCatLoft,
            stageInWorld: 10,
            name: "Engine Beam Lightning",
            shotsPerCeilingDrop: 10,
            allowSpecials: false,
            specialProbability: 0.0,
            parShots: 12,
            layout: [
                HexCoord(row: 0, col: 0): .color(.green),
                HexCoord(row: 0, col: 5): .color(.blue),
                HexCoord(row: 1, col: 1): .stone,
                HexCoord(row: 1, col: 4): .lightning,
                HexCoord(row: 2, col: 2): .ice(.purple),
                HexCoord(row: 2, col: 5): .lightning,
                HexCoord(row: 3, col: 2): .color(.red),
            ],
            palette: [.red, .blue, .green, .purple],
            objective: .clearAll
        )
        var engine = GameEngine(customStage: stage, seed: 44, initialBubble: .color(.red))
        engine.debugSetComboCharge(GameEngine.beamChargeThreshold)
        XCTAssertTrue(engine.equipBeam())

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
        XCTAssertEqual(resolution!.beamKindFired, .beam)
        XCTAssertFalse(resolution!.didSnap)
        XCTAssertEqual(resolution!.lightningRows, [1, 2])
        XCTAssertNil(engine.grid.bubble(at: HexCoord(row: 1, col: 1)))
        XCTAssertNil(engine.grid.bubble(at: HexCoord(row: 2, col: 2)))
        XCTAssertEqual(resolution!.dropped.map(\.coord), [HexCoord(row: 3, col: 2)])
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
        XCTAssertEqual(maxRow, 19)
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
        // Same-day replay must not double-count active streak
        mutable.recordDailyWin(dateKey: "2026-12-06", score: 1900)
        XCTAssertEqual(mutable.dailyStreak, 2)
        XCTAssertEqual(mutable.lastCompletedDailyKey, "2026-12-06")
        XCTAssertEqual(mutable.dailyBestScores["2026-12-06"], 3100)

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
