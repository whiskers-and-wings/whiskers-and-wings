import XCTest
@testable import WhiskersCore

final class AnimalFactsAndWorldsTests: XCTestCase {
    func testWorldsMapToRedPandasCatsAndBirds() {
        XCTAssertEqual(WorldTheme.redPandaGrove.rawValue, 0)
        XCTAssertEqual(WorldTheme.sunlitCatLoft.rawValue, 1)
        XCTAssertEqual(WorldTheme.songbirdCanopy.rawValue, 2)

        XCTAssertEqual(WorldTheme.redPandaGrove.title, "Red Panda Grove")
        XCTAssertEqual(WorldTheme.sunlitCatLoft.title, "Sunlit Cat Loft")
        XCTAssertEqual(WorldTheme.songbirdCanopy.title, "Songbird Canopy")

        XCTAssertEqual(WorldTheme.redPandaGrove.companionName, "Rusty")
        XCTAssertEqual(WorldTheme.sunlitCatLoft.companionName, "Mochi")
        XCTAssertEqual(WorldTheme.songbirdCanopy.companionName, "Pip")
    }

    func testCatalogHasThirtyUniqueFactsTenPerAnimalWorld() {
        XCTAssertEqual(AnimalFactCatalog.facts.count, 30)
        XCTAssertEqual(AnimalFactCatalog.facts.map(\.stageId), Array(1...30))
        XCTAssertEqual(Set(AnimalFactCatalog.facts.map(\.title)).count, 30)

        for world in WorldTheme.allCases {
            let worldFacts = AnimalFactCatalog.facts(in: world)
            XCTAssertEqual(worldFacts.count, 10)
            for fact in worldFacts {
                XCTAssertFalse(fact.title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                XCTAssertGreaterThanOrEqual(fact.body.count, 40)
            }
        }
    }

    func testDailyFactLookupIsDeterministic() {
        let a = AnimalFactCatalog.dailyFact(forDateKey: "2026-12-05")
        let b = AnimalFactCatalog.dailyFact(forDateKey: "2026-12-05")
        XCTAssertEqual(a, b)
    }

    func testProgressTracksDiscoveredFactsAndMigratesFromClearedStages() {
        var progress = PlayerProgress()
        XCTAssertEqual(progress.discoveredFactIds(unlockAll: false), [])
        XCTAssertEqual(progress.discoveredFactIds(unlockAll: true).count, 30)

        progress.recordStageWin(stageId: 1, score: 1500, stars: 3)
        XCTAssertTrue(progress.isFactUnlocked(stageId: 1, unlockAll: false))
        XCTAssertFalse(progress.isFactUnlocked(stageId: 2, unlockAll: false))

        // Daily Challenge win unlocks that date's featured fact permanently in the Field Guide
        let dailyKey = "2026-12-05"
        let dailyFact = AnimalFactCatalog.dailyFact(forDateKey: dailyKey)
        progress.recordDailyWin(dateKey: dailyKey, score: 2100)
        XCTAssertTrue(progress.isFactUnlocked(stageId: dailyFact.stageId, unlockAll: false))
        XCTAssertTrue(progress.discoveredFactIds(unlockAll: false).contains(dailyFact.stageId))

        // Decoding a v1/v2 progress blob with cleared stage 5 unlocks fact 5 automatically
        let legacyJSON = Data("""
        {"highestUnlockedStage":6,"stageRecords":{"5":{"bestScore":2000,"stars":2}},"endlessHighScore":1000,"lastEndlessSeed":99}
        """.utf8)
        let migrated = PlayerProgress.decode(from: legacyJSON)
        XCTAssertTrue(migrated.isFactUnlocked(stageId: 5, unlockAll: false))
    }
}
