import XCTest
@testable import WhiskersCore

final class Stage3VarietyTests: XCTestCase {
    func testStageCatalogIncludesRescueAndShotLimitObjectivesWithValidTargets() {
        let rescueStages = StageCatalog.stages.filter {
            if case .rescueLanterns = $0.objective { return true }
            return false
        }
        let zenStages = StageCatalog.stages.filter {
            if case .shotLimit = $0.objective { return true }
            return false
        }

        XCTAssertGreaterThanOrEqual(rescueStages.count, 6, "Expected multiple Lantern Rescue stages across worlds")
        XCTAssertGreaterThanOrEqual(zenStages.count, 3, "Expected calm Shot-Limit Zen stages across worlds")

        for world in WorldTheme.allCases {
            let worldStages = StageCatalog.stages(in: world)
            XCTAssertTrue(worldStages.contains { if case .rescueLanterns = $0.objective { return true }; return false })
            XCTAssertTrue(worldStages.contains { if case .shotLimit = $0.objective { return true }; return false })
        }

        // Every rescue lantern coordinate MUST refer to an occupied, non-stone bubble in the stage layout
        for stage in rescueStages {
            if case let .rescueLanterns(coords) = stage.objective {
                XCTAssertFalse(coords.isEmpty, "Stage \(stage.id) rescue objective must have at least one lantern")
                for coord in coords {
                    guard let kind = stage.layout[coord] else {
                        XCTFail("Stage \(stage.id) rescue lantern \(coord) is missing from layout")
                        continue
                    }
                    XCTAssertNotEqual(kind, .stone, "Stage \(stage.id) rescue lantern \(coord) cannot be a Stone blocker")
                }
            }
        }
    }

    func testRescueLanternStageWinsImmediatelyWhenAllLanternsFreedEvenWithBubblesLeft() {
        // Stage 2 (Mossy Fork) has rescue lanterns at top row; test with a tiny custom layout via engine
        let stage = StageDefinition(
            id: 2,
            world: .redPandaGrove,
            stageInWorld: 2,
            name: "Mini Rescue",
            shotsPerCeilingDrop: 10,
            allowSpecials: false,
            specialProbability: 0.0,
            parShots: 6,
            layout: [
                HexCoord(row: 0, col: 4): .color(.red),
                HexCoord(row: 0, col: 5): .color(.red), // lantern target
                HexCoord(row: 0, col: 0): .color(.blue), // remaining bubble left on board!
                HexCoord(row: 0, col: 1): .color(.green),
            ],
            palette: [.red, .blue, .green],
            objective: .rescueLanterns(coords: [HexCoord(row: 0, col: 5)])
        )
        var engine = GameEngine(customStage: stage, seed: 42, initialBubble: .color(.red))
        XCTAssertEqual(engine.remainingLanternCoords, [HexCoord(row: 0, col: 5)])

        // Fire straight up into the pair of reds to free the lantern at (0, 5)
        engine.setAimAngle(.pi * 0.5)
        XCTAssertTrue(engine.fire())
        var res: ShotResolution?
        for _ in 0..<240 {
            if let r = engine.step(dt: 1.0 / 60.0) {
                res = r
                break
            }
        }
        XCTAssertNotNil(res)
        XCTAssertTrue(engine.remainingLanternCoords.isEmpty)
        XCTAssertFalse(engine.grid.cells.isEmpty, "Other bubbles should still be on the board")
        XCTAssertEqual(engine.status, .won, "Freeing all lantern fireflies must win the stage immediately!")
    }

    func testFreedLanternNeverResurrectsIfLaterShotSnapsIntoVacatedCell() {
        let stage = StageDefinition(
            id: 2,
            world: .redPandaGrove,
            stageInWorld: 2,
            name: "No Resurrection",
            shotsPerCeilingDrop: 10,
            allowSpecials: false,
            specialProbability: 0.0,
            parShots: 10,
            layout: [
                HexCoord(row: 0, col: 4): .color(.red),
                HexCoord(row: 0, col: 5): .color(.red), // lantern 1 (center)
                HexCoord(row: 0, col: 0): .color(.blue), // lantern 2 (left corner, stays on board)
            ],
            palette: [.red, .blue],
            objective: .rescueLanterns(coords: [HexCoord(row: 0, col: 5), HexCoord(row: 0, col: 0)])
        )
        var engine = GameEngine(customStage: stage, seed: 99, initialBubble: .color(.red))
        XCTAssertEqual(engine.remainingLanternCoords.count, 2)

        // Shot 1: pop the two center reds, freeing lantern (0, 5)
        engine.setAimAngle(.pi * 0.5)
        XCTAssertTrue(engine.fire())
        for _ in 0..<240 {
            if engine.step(dt: 1.0 / 60.0) != nil { break }
        }
        XCTAssertEqual(engine.remainingLanternCoords, [HexCoord(row: 0, col: 0)])
        XCTAssertEqual(engine.status, .ready)

        // Shot 2: fire straight up again so a new bubble snaps right back into row 0 near (0, 5)
        engine.setAimAngle(.pi * 0.5)
        XCTAssertTrue(engine.fire())
        for _ in 0..<240 {
            if engine.step(dt: 1.0 / 60.0) != nil { break }
        }
        XCTAssertEqual(
            engine.remainingLanternCoords,
            [HexCoord(row: 0, col: 0)],
            "A freed lantern cell must NEVER resurrect when a later shot snaps into it"
        )
    }

    func testShotLimitZenStageDoesNotDropCeilingAndLosesWhenBudgetExhausted() {
        let stage = StageDefinition(
            id: 4,
            world: .redPandaGrove,
            stageInWorld: 4,
            name: "Zen Test",
            shotsPerCeilingDrop: 2,
            allowSpecials: false,
            specialProbability: 0.0,
            parShots: 3,
            layout: [
                HexCoord(row: 0, col: 0): .color(.blue),
                HexCoord(row: 0, col: 10): .color(.green),
            ],
            palette: [.blue, .green, .red],
            objective: .shotLimit(maxShots: 2)
        )
        var engine = GameEngine(customStage: stage, seed: 7, initialBubble: .color(.red))
        XCTAssertEqual(engine.remainingShotBudget, 2)

        // Fire 2 non-clearing shots straight up
        for shotNum in 1...2 {
            engine.setAimAngle(.pi * 0.5)
            XCTAssertTrue(engine.fire())
            for _ in 0..<240 {
                if engine.step(dt: 1.0 / 60.0) != nil { break }
            }
            XCTAssertEqual(engine.grid.ceilingDropOffset, 0, "Shot-limit Zen stages must never drop the ceiling")
            if shotNum == 1 {
                XCTAssertEqual(engine.remainingShotBudget, 1)
                XCTAssertEqual(engine.status, .ready)
            } else {
                XCTAssertEqual(engine.remainingShotBudget, 0)
                XCTAssertEqual(engine.status, .lost)
            }
        }
    }

    func testMechanicTipsPersistAndMigrateCleanly() {
        let legacy = Data("""
        {
          "highestUnlockedStage": 1,
          "stageRecords": {},
          "endlessHighScore": 0,
          "lastEndlessSeed": 1,
          "dailyBestScores": {},
          "dailyStreak": 0,
          "unlockedDailyFactIds": []
        }
        """.utf8)
        var progress = PlayerProgress.decode(from: legacy)
        XCTAssertTrue(progress.seenMechanicTips.isEmpty)
        progress.markTipSeen(.rescueLanterns)
        XCTAssertTrue(progress.seenMechanicTips.contains(.rescueLanterns))
        let roundTrip = PlayerProgress.decode(from: progress.encode())
        XCTAssertEqual(roundTrip.seenMechanicTips, [.rescueLanterns])
    }
}
