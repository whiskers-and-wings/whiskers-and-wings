import XCTest
@testable import WhiskersCore

final class StageCatalogTests: XCTestCase {
    func testCatalogHasThirtyUniqueStagesAcrossThreeWorlds() {
        XCTAssertEqual(StageCatalog.stages.count, 30)
        XCTAssertEqual(StageCatalog.stages.map(\.id), Array(1...30))

        for world in WorldTheme.allCases {
            let worldStages = StageCatalog.stages(in: world)
            XCTAssertEqual(worldStages.count, 10, "World \(world) should contain 10 stages")
            XCTAssertEqual(worldStages.map(\.stageInWorld), Array(1...10))
        }
    }

    func testEveryStageHasValidAnchoredLayoutAndReasonableParameters() {
        for stage in StageCatalog.stages {
            XCTAssertFalse(stage.layout.isEmpty, "Stage \(stage.id) must not be empty")
            XCTAssertGreaterThanOrEqual(stage.shotsPerCeilingDrop, 4, "Stage \(stage.id) ceiling drop too fast")
            XCTAssertGreaterThan(stage.parShots, 0, "Stage \(stage.id) parShots must be positive")
            XCTAssertFalse(stage.palette.isEmpty, "Stage \(stage.id) palette must not be empty")

            var grid = HexGrid(parityOffset: stage.initialParity)
            for (coord, kind) in stage.layout {
                XCTAssertTrue(grid.isValidCoord(coord), "Stage \(stage.id) has invalid coord \(coord)")
                XCTAssertLessThanOrEqual(coord.row, 23, "Stage \(stage.id) should fit within 24 tall rows (0...23)")
                grid.set(kind, at: coord)
            }

            let floating = grid.floatingCoords()
            XCTAssertTrue(floating.isEmpty, "Stage \(stage.id) has unanchored floating bubbles: \(floating)")
            XCTAssertFalse(grid.remainingColors().isEmpty, "Stage \(stage.id) must have at least one matchable color")

            if case let .rescueLanterns(coords) = stage.objective {
                XCTAssertFalse(coords.isEmpty, "Stage \(stage.id) rescue objective must have targets")
                for coord in coords {
                    let kind = stage.layout[coord]
                    XCTAssertNotNil(kind, "Stage \(stage.id) lantern target \(coord) must be occupied")
                    XCTAssertNotEqual(kind, .stone, "Stage \(stage.id) lantern target \(coord) must not be .stone")
                }
            }

            // Verify every tall stage spans 18-24 rows (maxUsedRow 17...23), starts scrolled down,
            // and leaves 5 open visible rows above dangerRow = 15.
            let maxUsedRow = stage.layout.keys.map(\.row).max() ?? 0
            XCTAssertGreaterThanOrEqual(maxUsedRow, 17, "Stage \(stage.id) should span at least 18 rows (row 0...17+)")
            XCTAssertLessThanOrEqual(maxUsedRow, 23, "Stage \(stage.id) should span at most 24 rows (row 0...23)")

            let engine = GameEngine(stageId: stage.id, seed: 42)
            XCTAssertGreaterThanOrEqual(engine.cameraTopRow, 8.0, "Tall stage \(stage.id) should start scrolled down")
            let visibleOpenRows = HexGrid.dangerRow - (HexGrid.targetBottomVisibleRow + 1)
            XCTAssertEqual(visibleOpenRows, 5)

            let maxUsedCol = stage.layout.keys.map(\.col).max() ?? 0
            XCTAssertGreaterThanOrEqual(maxUsedCol, 8, "Stage \(stage.id) should utilize the 11-column board width")
        }
    }

    func testWorldProgressionIntroducesColorsAndStoneBlockers() {
        let world1 = StageCatalog.stages(in: .redPandaGrove)
        let world2 = StageCatalog.stages(in: .sunlitCatLoft)
        let world3 = StageCatalog.stages(in: .songbirdCanopy)

        XCTAssertLessThanOrEqual(world1.first!.palette.count, 4)
        XCTAssertTrue(world2.contains(where: { $0.layout.values.contains(.stone) }), "World 2 should introduce Stone blockers")
        XCTAssertTrue(world3.contains(where: { $0.layout.values.contains(.stone) }), "World 3 should include Stone blockers")
        XCTAssertTrue(world2.allSatisfy(\.allowSpecials), "World 2 should enable Rainbow/Bomb specials")
        XCTAssertTrue(world3.allSatisfy(\.allowSpecials), "World 3 should enable Rainbow/Bomb specials")
    }

    func testClearAllAndZenStagesHaveNoPermanentlyAnchoredRowZeroStones() {
        for stage in StageCatalog.stages {
            switch stage.objective {
            case .clearAll, .shotLimit, .clearTopRow:
                let rowZeroStones = stage.layout.filter { $0.key.row == 0 && $0.value == .stone }
                XCTAssertTrue(
                    rowZeroStones.isEmpty,
                    "Stage \(stage.id) (\(stage.name)) must not place permanently anchored Stone blockers on row 0: \(rowZeroStones.keys.sorted())"
                )
            case .rescueLanterns:
                break
            }
        }
    }
}
