import XCTest
@testable import BubbleCore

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
                XCTAssertLessThan(coord.row, HexGrid.dangerRow - 2, "Stage \(stage.id) starts too close to danger line")
                grid.set(kind, at: coord)
            }

            let floating = grid.floatingCoords()
            XCTAssertTrue(floating.isEmpty, "Stage \(stage.id) has unanchored floating bubbles: \(floating)")
            XCTAssertFalse(grid.remainingColors().isEmpty, "Stage \(stage.id) must have at least one matchable color")

            // Verify every stage actually uses the wider 11-column canvas (not leftover 8-col layouts).
            let maxUsedCol = stage.layout.keys.map(\.col).max() ?? 0
            XCTAssertGreaterThanOrEqual(maxUsedCol, 8, "Stage \(stage.id) should utilize the 11-column board width")
        }
    }

    func testWorldProgressionIntroducesColorsAndStoneBlockers() {
        let world1 = StageCatalog.stages(in: .coastalGlass)
        let world2 = StageCatalog.stages(in: .prismCavern)
        let world3 = StageCatalog.stages(in: .deepCosmos)

        XCTAssertLessThanOrEqual(world1.first!.palette.count, 4)
        XCTAssertTrue(world2.contains(where: { $0.layout.values.contains(.stone) }), "World 2 should introduce Stone blockers")
        XCTAssertTrue(world3.contains(where: { $0.layout.values.contains(.stone) }), "World 3 should include Stone blockers")
        XCTAssertTrue(world2.allSatisfy(\.allowSpecials), "World 2 should enable Rainbow/Bomb specials")
        XCTAssertTrue(world3.allSatisfy(\.allowSpecials), "World 3 should enable Rainbow/Bomb specials")
    }
}
