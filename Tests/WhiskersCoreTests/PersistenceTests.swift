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
}
