import XCTest
@testable import WhiskersCore

final class LevelSpecAndInfiniteTests: XCTestCase {
    func testLevelPackTokenParserAndRoundTripCoversAllTwelveObstacles() throws {
        let rows = [
            "RBGYPO#*.XW",
            "w~@&CM12DF",
            "as+-rbgy...",
        ]
        let spec = LevelSpec(
            id: 999,
            world: .songbirdCanopy,
            name: "Token Torture Test",
            shotBudget: 35,
            ceilingDropInterval: nil,
            objectiveKind: .clearAll,
            lanternCoords: [],
            starThresholds: [1000, 3000, 6000],
            allowSpecials: true,
            specialProbability: 0.12,
            parShots: 30,
            rows: rows
        )
        let def = try spec.toStageDefinition()
        XCTAssertEqual(def.layout[HexCoord(row: 0, col: 6)], .stone)
        XCTAssertEqual(def.layout[HexCoord(row: 0, col: 7)], .lightning)
        XCTAssertEqual(def.layout[HexCoord(row: 0, col: 9)], .bomb)
        XCTAssertEqual(def.layout[HexCoord(row: 0, col: 10)], .wood(hits: 2))
        XCTAssertEqual(def.layout[HexCoord(row: 1, col: 0)], .wood(hits: 1))
        XCTAssertEqual(def.layout[HexCoord(row: 1, col: 1)], .cloud)
        XCTAssertEqual(def.layout[HexCoord(row: 1, col: 2)], .blackHole(active: true, switches: false))
        XCTAssertEqual(def.layout[HexCoord(row: 1, col: 3)], .blackHole(active: true, switches: true))
        XCTAssertEqual(def.layout[HexCoord(row: 1, col: 6)], .ghost(color: .red, solid: true))
        XCTAssertEqual(def.layout[HexCoord(row: 1, col: 8)], .duo(outer: .red, inner: .blue))
        XCTAssertEqual(def.layout[HexCoord(row: 2, col: 0)], .paint(.red))
        XCTAssertEqual(def.layout[HexCoord(row: 2, col: 2)], .plusMoves(.green, 2))
        XCTAssertEqual(def.layout[HexCoord(row: 2, col: 3)], .minusMoves(.red, 2))

        let encoded = try JSONEncoder().encode(LevelPack(schemaVersion: 1, packId: "test", levels: [spec]))
        let decoded = try JSONDecoder().decode(LevelPack.self, from: encoded)
        XCTAssertEqual(decoded.levels.first, spec)
    }

    func testCuratedCampaignPackLoadsAllThirtyStagesAndPassesValidator() {
        let pack = LevelSpecLoader.loadBundledCuratedPack()
        XCTAssertNotNil(pack, "Bundled curated_campaign.json must load cleanly in SwiftPM and Xcode")
        XCTAssertEqual(pack?.levels.count, 30)

        for stage in StageCatalog.stages {
            let issues = LevelValidator.validate(stage)
            XCTAssertTrue(issues.isEmpty, "Curated Stage \(stage.id) failed validation: \(issues)")
        }

        // Verify progressive introduction of new Bubble Pop obstacles across curated campaign
        let allKinds = StageCatalog.stages.flatMap { Array($0.layout.values) }
        XCTAssertTrue(allKinds.contains { if case .wood = $0 { return true }; return false })
        XCTAssertTrue(allKinds.contains(.cloud))
        XCTAssertTrue(allKinds.contains { if case .blackHole = $0 { return true }; return false })
        XCTAssertTrue(allKinds.contains { if case .ghost = $0 { return true }; return false })
        XCTAssertTrue(allKinds.contains { if case .duo = $0 { return true }; return false })
        XCTAssertTrue(allKinds.contains { if case .paint = $0 { return true }; return false })
        XCTAssertTrue(allKinds.contains { if case .plusMoves = $0 { return true }; return false })
        XCTAssertTrue(allKinds.contains { if case .minusMoves = $0 { return true }; return false })
        XCTAssertTrue(allKinds.contains(.bomb))
    }

    func testInfiniteLevelGeneratorSweepsStages31Through200DeterministicallyAndValidly() {
        for stageId in 31...200 {
            let s1 = StageCatalog.stage(id: stageId)
            let s2 = InfiniteLevelGenerator.stage(id: stageId)
            XCTAssertNotNil(s1)
            XCTAssertEqual(s1, s2, "Stage \(stageId) must be deterministic and routed seamlessly via StageCatalog")
            let issues = LevelValidator.validate(s1!)
            XCTAssertTrue(issues.isEmpty, "Generated Stage \(stageId) failed validation: \(issues)")
            let maxRow = s1!.layout.keys.map(\.row).max() ?? 0
            XCTAssertGreaterThanOrEqual(maxRow, 17, "Generated Stage \(stageId) should be tall (18+ rows)")
            XCTAssertLessThanOrEqual(maxRow, 23, "Generated Stage \(stageId) should stay <= 24 rows")
        }
    }

    func testPlayerProgressSupportsInfiniteStagesBeyond30() {
        var progress = PlayerProgress(highestUnlockedStage: 30)
        progress.recordStageWin(stageId: 30, score: 12000, stars: 3)
        XCTAssertEqual(progress.highestUnlockedStage, 31)
        XCTAssertTrue(progress.isStageUnlocked(31, unlockAll: false))
        progress.recordStageWin(stageId: 31, score: 14000, stars: 2)
        XCTAssertEqual(progress.highestUnlockedStage, 32)
        XCTAssertEqual(progress.stageRecords[31]?.stars, 2)

        let roundTrip = PlayerProgress.decode(from: progress.encode())
        XCTAssertEqual(roundTrip.highestUnlockedStage, 32)
        XCTAssertEqual(roundTrip.stageRecords[31], StageRecord(bestScore: 14000, stars: 2))
        // Stage field notes stay capped to 1...30
        XCTAssertFalse(roundTrip.isFactUnlocked(stageId: 31, unlockAll: true))
    }

    func testStageCatalogRejectsSwappedOrNonContiguousCuratedPackIDs() throws {
        let pack = try XCTUnwrap(LevelSpecLoader.loadBundledCuratedPack())
        XCTAssertNotNil(StageCatalog.validateCuratedPack(pack))
        var swapped = pack.levels
        swapped.swapAt(0, 1)
        let badPack = LevelPack(schemaVersion: 1, packId: "swapped", levels: swapped)
        XCTAssertNil(StageCatalog.validateCuratedPack(badPack))

        // C12: synthesized-decode raw JSON bypassing init parity mask must throw cleanly instead of trapping.
        let badParityJSON = Data("""
        {
          "id": 1, "world": 0, "name": "Bad Parity", "shotBudget": 20, "ceilingDropInterval": 8,
          "objectiveKind": "clearAll", "lanternCoords": [], "starThresholds": [100, 200, 300],
          "allowSpecials": false, "specialProbability": 0.0, "parShots": 15,
          "initialParity": \(Int.max), "rows": ["RRRRRRRRRRR", "RRRRRRRRRR"]
        }
        """.utf8)
        let badParitySpec = try JSONDecoder().decode(LevelSpec.self, from: badParityJSON)
        XCTAssertThrowsError(try badParitySpec.toStageDefinition())

        let badInterval = LevelSpec(
            id: 1, world: .redPandaGrove, name: "Bad Interval", shotBudget: 20, ceilingDropInterval: Int.max,
            starThresholds: [100, 200, 300], allowSpecials: false, specialProbability: 0.0, parShots: 15,
            rows: ["RRRRRRRRRRR"]
        )
        XCTAssertThrowsError(try badInterval.toStageDefinition())

        let badStars = LevelSpec(
            id: 1, world: .redPandaGrove, name: "Bad Stars", shotBudget: 20,
            starThresholds: [100, 200, SaveBounds.maxScore + 1], allowSpecials: false, specialProbability: 0.0, parShots: 15,
            rows: ["RRRRRRRRRRR"]
        )
        XCTAssertThrowsError(try badStars.toStageDefinition())
    }
}
