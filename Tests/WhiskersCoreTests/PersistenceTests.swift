import XCTest
@testable import WhiskersCore

final class PersistenceTests: XCTestCase {
    func testProgressRoundTripAndUnlockLogic() {
        var progress = PlayerProgress()
        XCTAssertTrue(progress.isStageUnlocked(1, unlockAll: false))
        XCTAssertFalse(progress.isStageUnlocked(2, unlockAll: false))
        XCTAssertTrue(progress.isStageUnlocked(30, unlockAll: true))

        progress.recordStageWin(stageId: 1, score: 1200, stars: 2)
        XCTAssertTrue(progress.isStageUnlocked(2, unlockAll: false))
        XCTAssertEqual(progress.stageRecords[1], StageRecord(bestScore: 1200, stars: 2))

        // Lower subsequent score must not overwrite best score or star rating
        progress.recordStageWin(stageId: 1, score: 800, stars: 3)
        XCTAssertEqual(progress.stageRecords[1], StageRecord(bestScore: 1200, stars: 3))

        progress.recordEndlessScore(5400, seed: 777)
        XCTAssertEqual(progress.endlessHighScore, 5400)
        XCTAssertEqual(progress.lastEndlessSeed, 777)

        let decoded = PlayerProgress.decode(from: progress.encode())
        XCTAssertEqual(decoded, progress)
    }

    func testCorruptDataFallsBackSafely() {
        let garbage = Data("not-valid-json{{{".utf8)
        XCTAssertEqual(PlayerProgress.decode(from: garbage), PlayerProgress())
        XCTAssertEqual(PlayerProgress.decode(from: nil), PlayerProgress())
        XCTAssertEqual(GamePreferences.decode(from: garbage), GamePreferences())
        XCTAssertEqual(GamePreferences.decode(from: nil), GamePreferences())
    }

    func testLenientDecodingPreservesValidFieldsWhenOneFieldIsUnknownOrCorrupt() {
        // Unknown enum value in seenMechanicTips must NOT wipe highestUnlockedStage, stageRecords, or endlessHighScore.
        let progressWithUnknownTip = Data("""
        {
          "highestUnlockedStage": 14,
          "stageRecords": { "1": { "bestScore": 2200, "stars": 3 } },
          "endlessHighScore": 8400,
          "lastEndlessSeed": 555,
          "dailyBestScores": { "2026-12-05": 1900 },
          "dailyStreak": 3,
          "lastCompletedDailyKey": "2026-12-05",
          "unlockedDailyFactIds": [1, 2],
          "seenMechanicTips": ["ice", "bossBubble"]
        }
        """.utf8)
        let decodedProgress = PlayerProgress.decode(from: progressWithUnknownTip)
        XCTAssertEqual(decodedProgress.highestUnlockedStage, 14)
        XCTAssertEqual(decodedProgress.stageRecords[1], StageRecord(bestScore: 2200, stars: 3))
        XCTAssertEqual(decodedProgress.endlessHighScore, 8400)
        XCTAssertEqual(decodedProgress.dailyStreak, 3)
        XCTAssertEqual(decodedProgress.seenMechanicTips, [.ice])

        // Mixed-type array & wrong-type scalar field must only default the corrupt field.
        let progressWithMixedCorrupt = Data("""
        {
          "highestUnlockedStage": 9,
          "endlessHighScore": 3100,
          "dailyStreak": "not-an-int",
          "seenMechanicTips": ["fireball", 42, "futureTip"]
        }
        """.utf8)
        let decodedMixed = PlayerProgress.decode(from: progressWithMixedCorrupt)
        XCTAssertEqual(decodedMixed.highestUnlockedStage, 9)
        XCTAssertEqual(decodedMixed.endlessHighScore, 3100)
        XCTAssertEqual(decodedMixed.dailyStreak, 0)
        XCTAssertEqual(decodedMixed.seenMechanicTips, [.fireball])

        // Unknown colorblindMode must default only colorblindMode while keeping all other preferences intact.
        let prefsWithUnknownMode = Data("""
        {
          "soundEnabled": false,
          "ambientEnabled": true,
          "hapticsEnabled": false,
          "colorblindMode": "ultraviolet",
          "unlockAllStages": true,
          "companionPerksEnabled": false
        }
        """.utf8)
        let decodedPrefs = GamePreferences.decode(from: prefsWithUnknownMode)
        XCTAssertFalse(decodedPrefs.soundEnabled)
        XCTAssertTrue(decodedPrefs.ambientEnabled)
        XCTAssertFalse(decodedPrefs.hapticsEnabled)
        XCTAssertEqual(decodedPrefs.colorblindMode, .subtle)
        XCTAssertTrue(decodedPrefs.unlockAllStages)
        XCTAssertFalse(decodedPrefs.companionPerksEnabled)
    }

    func testStageRecordAndDailyBestScoresClampOutOfRangeDecodedValues() {
        let tamperedJSON = Data("""
        {
          "highestUnlockedStage": 5,
          "stageRecords": {
            "1": { "bestScore": -50, "stars": 99 },
            "2": { "bestScore": 1400, "stars": -4 }
          },
          "dailyBestScores": {
            "2026-12-05": -300,
            "2026-12-06": 2750
          }
        }
        """.utf8)
        let progress = PlayerProgress.decode(from: tamperedJSON)
        XCTAssertEqual(progress.stageRecords[1], StageRecord(bestScore: 0, stars: 3))
        XCTAssertEqual(progress.stageRecords[2], StageRecord(bestScore: 1400, stars: 0))
        XCTAssertEqual(progress.totalStars, 3)
        XCTAssertEqual(progress.dailyBestScores["2026-12-05"], 0)
        XCTAssertEqual(progress.dailyBestScores["2026-12-06"], 2750)
    }

    func testFutureDatedDailyWinRecoversStreakCleanlyAfterClockRollback() {
        var progress = PlayerProgress()
        progress.recordDailyWin(dateKey: "2027-06-01", score: 2000)
        XCTAssertEqual(progress.dailyStreak, 1)
        XCTAssertEqual(progress.lastCompletedDailyKey, "2027-06-01")
        XCTAssertEqual(progress.activeDailyStreak(asOf: "2026-12-06"), 0)

        // Clock rolled back to 2026-12-06: winning must reset cleanly instead of staying frozen.
        progress.recordDailyWin(dateKey: "2026-12-06", score: 2400)
        XCTAssertEqual(progress.dailyStreak, 1)
        XCTAssertEqual(progress.lastCompletedDailyKey, "2026-12-06")
        XCTAssertEqual(progress.activeDailyStreak(asOf: "2026-12-06"), 1)

        // Next consecutive day increments normally.
        progress.recordDailyWin(dateKey: "2026-12-07", score: 2800)
        XCTAssertEqual(progress.dailyStreak, 2)
        XCTAssertEqual(progress.lastCompletedDailyKey, "2026-12-07")
        XCTAssertEqual(progress.activeDailyStreak(asOf: "2026-12-07"), 2)

        // Same-day replay keeps streak intact without double-counting and updates best score.
        progress.recordDailyWin(dateKey: "2026-12-07", score: 3200)
        XCTAssertEqual(progress.dailyStreak, 2)
        XCTAssertEqual(progress.dailyBestScores["2026-12-07"], 3200)
    }

    func testLegacyV040MigrationAndPackMilestoneChoiceRoundTrip() {
        let legacyProgress = Data("""
        {
          "highestUnlockedStage": 12,
          "stageRecords": { "1": { "bestScore": 1500, "stars": 3 } },
          "endlessHighScore": 2200,
          "dailyStreak": 2
        }
        """.utf8)
        let migrated = PlayerProgress.decode(from: legacyProgress)
        XCTAssertEqual(migrated.highestUnlockedStage, 12)
        XCTAssertEqual(migrated.boosterInventory, BoosterInventory())
        XCTAssertTrue(migrated.consecutiveFailuresByStage.isEmpty)
        XCTAssertTrue(migrated.clearedCompanionIds.isEmpty)

        let legacyPrefs = Data("""
        {
          "soundEnabled": false,
          "ambientEnabled": true,
          "colorblindMode": "highContrast"
        }
        """.utf8)
        let migratedPrefs = GamePreferences.decode(from: legacyPrefs)
        XCTAssertFalse(migratedPrefs.soundEnabled)
        XCTAssertTrue(migratedPrefs.ambientEnabled)
        XCTAssertEqual(migratedPrefs.colorblindMode, .highContrast)
        XCTAssertTrue(migratedPrefs.adaptiveAssistsEnabled)
        XCTAssertEqual(migratedPrefs.packMilestoneChoice, .unasked)

        for choice in PackMilestoneChoice.allCases {
            let p = GamePreferences(packMilestoneChoice: choice)
            XCTAssertEqual(GamePreferences.decode(from: p.encode()).packMilestoneChoice, choice)
        }
    }

    func testSaveBoundsClampOrRejectExtremeIntValuesWithoutTrapping() throws {
        // PlayerProgress Int.max and Int.min values clamp safely without crashing StageCatalog.
        let extremeProgressJSON = Data("""
        {
          "highestUnlockedStage": \(Int.max),
          "stageRecords": {
            "\(Int.max)": { "bestScore": \(Int.max), "stars": 9 },
            "30": { "bestScore": \(Int.max), "stars": 3 },
            "1000": { "bestScore": 9000, "stars": 2 }
          },
          "endlessHighScore": \(Int.max),
          "dailyBestScores": { "2026-12-29": \(Int.max) },
          "dailyStreak": \(Int.max),
          "stageWinStreak": \(Int.max),
          "bestWinStreak": \(Int.min),
          "boosterInventory": { "bomb": \(Int.max), "rainbow": \(Int.min), "rowLightning": \(SaveBounds.maxBoosterStock + 1), "beam": \(SaveBounds.maxBoosterStock) },
          "consecutiveFailuresByStage": { "1": \(Int.max), "\(Int.max)": 5 },
          "stats": { "totalPops": \(Int.max), "totalShotsFired": \(Int.min) }
        }
        """.utf8)
        var extreme = PlayerProgress.decode(from: extremeProgressJSON)
        XCTAssertEqual(extreme.highestUnlockedStage, SaveBounds.maxStageId)
        XCTAssertNil(extreme.stageRecords[Int.max])
        XCTAssertEqual(extreme.stageRecords[30]?.bestScore, SaveBounds.maxScore)
        XCTAssertEqual(extreme.stageRecords[1000]?.bestScore, 9000)
        XCTAssertEqual(extreme.boosterInventory.bomb, SaveBounds.maxBoosterStock)
        XCTAssertEqual(extreme.boosterInventory.rainbow, 0)
        XCTAssertEqual(extreme.boosterInventory.rowLightning, SaveBounds.maxBoosterStock)
        XCTAssertEqual(extreme.boosterInventory.beam, SaveBounds.maxBoosterStock)
        XCTAssertEqual(extreme.consecutiveFailuresByStage[1], SaveBounds.maxFailureCount)
        XCTAssertEqual(extreme.stats.totalPops, SaveBounds.maxCounter)
        XCTAssertEqual(extreme.stats.totalShotsFired, 0)

        // recordStageWin and StageCatalog.stages(inChapter:) stay safe at boundaries.
        extreme.recordStageWin(stageId: Int.max, score: Int.max, stars: 3)
        extreme.recordStageLoss(stageId: SaveBounds.maxStageId)
        XCTAssertFalse(StageCatalog.stages(inChapter: Int.max).isEmpty)
        XCTAssertFalse(StageCatalog.stages(inChapter: Int.min).isEmpty)

        // Legacy Stage 30 winner auto-promotes idempotently to 31 without extra streak or rewards.
        let cleared30JSON = Data("""
        {
          "highestUnlockedStage": 30,
          "stageRecords": { "30": { "bestScore": 12000, "stars": 3 } },
          "stageWinStreak": 2
        }
        """.utf8)
        let promoted = PlayerProgress.decode(from: cleared30JSON)
        XCTAssertEqual(promoted.highestUnlockedStage, 31)
        XCTAssertEqual(promoted.stageWinStreak, 2)
        XCTAssertEqual(PlayerProgress.decode(from: promoted.encode()).highestUnlockedStage, 31)

        // Unlocked-but-uncleared Stage 30 stays at 30.
        let uncleared30 = PlayerProgress.decode(from: Data(#"{"highestUnlockedStage":30,"stageRecords":{"29":{"bestScore":9000,"stars":3}}}"#.utf8))
        XCTAssertEqual(uncleared30.highestUnlockedStage, 30)

        // SavedRunSnapshot extreme values return nil cleanly instead of trapping at launch.
        var engine = GameEngine(stageId: 1, seed: 42)
        engine.setAimAngle(.pi * 0.5)
        XCTAssertTrue(engine.fire())
        for _ in 0..<240 {
            if engine.step(dt: 1.0 / 60.0) != nil { break }
        }
        let baseData = try XCTUnwrap(engine.makeSnapshot()).encode()
        let baseDict = try JSONSerialization.jsonObject(with: baseData) as! [String: Any]

        var bonusOverflow = baseDict
        bonusOverflow.removeValue(forKey: "shotsRemaining")
        bonusOverflow["bonusShotsAwarded"] = Int.max
        let decodedBonus = SavedRunSnapshot.decode(from: try JSONSerialization.data(withJSONObject: bonusOverflow))
        XCTAssertNotNil(decodedBonus)
        XCTAssertEqual(decodedBonus?.bonusShotsAwarded, SaveBounds.maxShotCount)
        XCTAssertLessThanOrEqual(decodedBonus?.shotsRemaining ?? 0, SaveBounds.maxShotCount)

        for (key, value) in [
            ("score", Int.max),
            ("shotsRemaining", 9_000_000_000_000),
            ("popStreakCharge", Int.max),
            ("dropBombCharge", Int.max),
            ("shotsFired", Int.max),
            ("shotsRemaining", -1),
        ] {
            var bad = baseDict
            bad[key] = value
            XCTAssertNil(SavedRunSnapshot.decode(from: try JSONSerialization.data(withJSONObject: bad)), "Expected nil for \(key)=\(value)")
        }
        var badGrid = baseDict
        var gridDict = badGrid["grid"] as! [String: Any]
        gridDict["ceilingDropOffset"] = Int.max
        badGrid["grid"] = gridDict
        XCTAssertNil(SavedRunSnapshot.decode(from: try JSONSerialization.data(withJSONObject: badGrid)))

        // Positive round-trip for stages 31, 200, and 1000.
        for sid in [31, 200, 1000] {
            var p = PlayerProgress(highestUnlockedStage: sid)
            p.recordStageWin(stageId: sid, score: 15000, stars: 3)
            let round = PlayerProgress.decode(from: p.encode())
            XCTAssertEqual(round.highestUnlockedStage, sid + 1)
            XCTAssertEqual(round.stageRecords[sid]?.bestScore, 15000)
        }
    }

    func testLegacyV040LongPuzzleAndDailyRunsPreservePlayableCushion() throws {
        let stage1 = StageCatalog.stage(id: 1)!
        let grid = HexGrid(parityOffset: 0, ceilingDropOffset: 0, cells: stage1.layout)
        let rng = DeterministicRNG(seed: 77)
        let baseJSON: (String, Int) throws -> Data = { modeJSON, fired in
            Data("""
            {
              "mode": \(modeJSON),
              "endlessWorld": 0,
              "grid": \(String(data: try JSONEncoder().encode(grid), encoding: .utf8)!),
              "rng": \(String(data: try JSONEncoder().encode(rng), encoding: .utf8)!),
              "currentBubble": { "color": { "_0": 0 } },
              "nextBubble": { "color": { "_0": 1 } },
              "aimAngleRadians": 1.5707963267948966,
              "score": 800,
              "comboCount": 1,
              "comboCharge": 18,
              "shotsFired": \(fired),
              "shotsUntilCeilingDrop": 6,
              "missesUntilRowPush": 0,
              "poppedCount": 10,
              "droppedCount": 0,
              "bankShotCount": 0,
              "endlessRowsPushed": 0,
              "remainingLanternCoords": [],
              "cameraTopRow": 8.0
            }
            """.utf8)
        }

        // Legacy Stage 1 run AT/PAST new 30-shot budget remains resumable with >= 10 cushion and migrates full Beam once.
        let puzzleSnap = SavedRunSnapshot.decode(from: try baseJSON(#"{"puzzle":{"stageId":1}}"#, 30))
        XCTAssertNotNil(puzzleSnap)
        XCTAssertEqual(puzzleSnap?.shotsRemaining, 10)
        XCTAssertTrue(puzzleSnap?.freeBeamReady ?? false)
        XCTAssertEqual(puzzleSnap?.popStreakCharge, 7)

        // Legacy Daily run at 36 shots remains resumable on today's date, rejected on stale date.
        let dailyKey = "2026-12-29"
        let dailySnap = SavedRunSnapshot.decode(from: try baseJSON(#"{"daily":{"dateKey":"2026-12-29","seed":123}}"#, 36), todayDateKey: dailyKey)
        XCTAssertNotNil(dailySnap)
        XCTAssertEqual(dailySnap?.shotsRemaining, 10)
        XCTAssertNil(SavedRunSnapshot.decode(from: try baseJSON(#"{"daily":{"dateKey":"2026-12-28","seed":123}}"#, 10), todayDateKey: dailyKey))

        // Exhausted Zen stage (Stage 4, maxShots = 46) still rejects.
        let zenSnap = SavedRunSnapshot.decode(from: try baseJSON(#"{"puzzle":{"stageId":4}}"#, 46))
        XCTAssertNil(zenSnap)

        // R2-01: explicit JSON null shotsRemaining rejects on Puzzle and Daily, passes on Endless.
        var engine = GameEngine(stageId: 1, seed: 91)
        engine.setAimAngle(.pi * 0.5)
        XCTAssertTrue(engine.fire())
        for _ in 0..<240 {
            if engine.step(dt: 1.0 / 60.0) != nil { break }
        }
        var nullPuzzle = try JSONSerialization.jsonObject(with: try XCTUnwrap(engine.makeSnapshot()).encode()) as! [String: Any]
        nullPuzzle["shotsRemaining"] = NSNull()
        XCTAssertNil(SavedRunSnapshot.decode(from: try JSONSerialization.data(withJSONObject: nullPuzzle)))

        var nullDaily = nullPuzzle
        nullDaily["mode"] = ["daily": ["dateKey": "2026-12-29", "seed": 123]]
        XCTAssertNil(SavedRunSnapshot.decode(from: try JSONSerialization.data(withJSONObject: nullDaily), todayDateKey: "2026-12-29"))

        var nullEndless = nullPuzzle
        nullEndless["mode"] = ["endless": ["seed": 123]]
        XCTAssertNotNil(SavedRunSnapshot.decode(from: try JSONSerialization.data(withJSONObject: nullEndless)))
    }

    func testAtomicCheckpointAndExtremeCoordOrMoveModifierSanitization() throws {
        var progress = PlayerProgress(highestUnlockedStage: 3)
        progress.boosterInventory.rainbow = 1
        var engine = GameEngine(stageId: 1, seed: 44)
        engine.setAimAngle(.pi * 0.5)
        XCTAssertTrue(engine.fire())
        for _ in 0..<240 {
            if engine.step(dt: 1.0 / 60.0) != nil { break }
        }
        let snap = try XCTUnwrap(engine.makeSnapshot())
        let ckpt = PersistedCheckpoint(progress: progress, activeRun: snap)
        let round = try XCTUnwrap(PersistedCheckpoint.decode(from: ckpt.encode()))
        XCTAssertEqual(round.progress, progress)
        XCTAssertEqual(round.activeRun, snap)

        // Corrupt activeRun inside checkpoint preserves progress cleanly.
        let corruptRunJSON = Data("""
        { "progress": \(String(data: progress.encode(), encoding: .utf8)!), "activeRun": { "corrupt": true } }
        """.utf8)
        let recovered = try XCTUnwrap(PersistedCheckpoint.decode(from: corruptRunJSON))
        XCTAssertEqual(recovered.progress, progress)
        XCTAssertNil(recovered.activeRun)

        // Extreme HexCoord row rejects cleanly without trapping.
        var badCoord = try JSONSerialization.jsonObject(with: snap.encode()) as! [String: Any]
        var badGrid = badCoord["grid"] as! [String: Any]
        badGrid["cells"] = [[["row": Int.max, "col": 0], ["color": ["_0": 0]]]]
        badCoord["grid"] = badGrid
        XCTAssertNil(SavedRunSnapshot.decode(from: try JSONSerialization.data(withJSONObject: badCoord)))

        // Extreme move-modifier payloads sanitize cleanly to 1...SaveBounds.maxMoveModifier.
        let bigPlus = BubbleKind.plusMoves(.green, Int.max).sanitizedForSave()
        let negMinus = BubbleKind.minusMoves(.red, Int.min).sanitizedForSave()
        XCTAssertEqual(bigPlus, .plusMoves(.green, SaveBounds.maxMoveModifier))
        XCTAssertEqual(negMinus, .minusMoves(.red, 1))
    }
}
