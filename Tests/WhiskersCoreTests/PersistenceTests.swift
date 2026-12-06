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
}
