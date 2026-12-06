import XCTest
@testable import WhiskersCore

final class HexGridAndRulesTests: XCTestCase {
    func testAlternatingColumnCountsAndParityFlipOnTopRowPush() {
        var grid = HexGrid(parityOffset: 0)
        XCTAssertEqual(HexGrid.evenRowColumns, 11)
        XCTAssertEqual(HexGrid.oddRowColumns, 10)
        XCTAssertEqual(HexGrid.dangerRow, 23)
        XCTAssertEqual(GameEngine.endlessInitialRows, 11)
        XCTAssertEqual(HexGrid.boardWidth, 22.0, accuracy: 1e-9)
        XCTAssertEqual(grid.columnCount(forRow: 0), 11)
        XCTAssertEqual(grid.columnCount(forRow: 1), 10)
        XCTAssertEqual(grid.columnCount(forRow: 2), 11)

        let originalCoord = HexCoord(row: 0, col: 5)
        grid.set(.color(.red), at: originalCoord)
        let originalX = grid.center(for: originalCoord).x

        // Pushing a top row in Endless mode flips parity so existing bubbles move straight down (same X).
        let newTopRow: [BubbleKind] = Array(repeating: .color(.blue), count: 10)
        grid.pushTopRow(newTopRow)

        XCTAssertEqual(grid.parityOffset, 1)
        XCTAssertEqual(grid.columnCount(forRow: 0), 10)
        XCTAssertEqual(grid.columnCount(forRow: 1), 11)
        XCTAssertEqual(grid.bubble(at: HexCoord(row: 1, col: 5)), .color(.red))
        XCTAssertEqual(grid.center(for: HexCoord(row: 1, col: 5)).x, originalX, accuracy: 1e-9)
    }

    func testHexNeighborsRespectEvenAndOddRowParity() {
        let grid = HexGrid(parityOffset: 0)
        // Interior cell on even row (row 2, col 3): neighbors are (1,2),(1,3), (2,2),(2,4), (3,2),(3,3)
        let evenNeighbors = Set(grid.neighbors(of: HexCoord(row: 2, col: 3)))
        XCTAssertEqual(evenNeighbors, Set([
            HexCoord(row: 1, col: 2), HexCoord(row: 1, col: 3),
            HexCoord(row: 2, col: 2), HexCoord(row: 2, col: 4),
            HexCoord(row: 3, col: 2), HexCoord(row: 3, col: 3),
        ]))

        // Interior cell on odd row (row 1, col 3): neighbors are (0,3),(0,4), (1,2),(1,4), (2,3),(2,4)
        let oddNeighbors = Set(grid.neighbors(of: HexCoord(row: 1, col: 3)))
        XCTAssertEqual(oddNeighbors, Set([
            HexCoord(row: 0, col: 3), HexCoord(row: 0, col: 4),
            HexCoord(row: 1, col: 2), HexCoord(row: 1, col: 4),
            HexCoord(row: 2, col: 3), HexCoord(row: 2, col: 4),
        ]))
    }

    func testMatchThreeAndCeilingDetachmentIncludesStoneBlockers() {
        var grid = HexGrid(parityOffset: 0)
        // Anchor cluster of 3 reds at top
        grid.set(.color(.red), at: HexCoord(row: 0, col: 2))
        grid.set(.color(.red), at: HexCoord(row: 0, col: 3))
        grid.set(.color(.red), at: HexCoord(row: 1, col: 2))
        // Hanging stone and blue bubble below the red cluster only
        grid.set(.stone, at: HexCoord(row: 2, col: 2))
        grid.set(.color(.blue), at: HexCoord(row: 3, col: 2))
        // Separately anchored green bubble at (0, 7)
        grid.set(.color(.green), at: HexCoord(row: 0, col: 7))

        let cluster = grid.matchingCluster(from: HexCoord(row: 1, col: 2))
        XCTAssertEqual(cluster, Set([
            HexCoord(row: 0, col: 2),
            HexCoord(row: 0, col: 3),
            HexCoord(row: 1, col: 2),
        ]))
        for coord in cluster { grid.remove(at: coord) }

        let floating = grid.floatingCoords()
        XCTAssertEqual(floating, Set([
            HexCoord(row: 2, col: 2),
            HexCoord(row: 3, col: 2),
        ]))
    }

    func testStoneBlockerDoesNotColorMatchButIsDestroyedByBomb() {
        var grid = HexGrid(parityOffset: 0)
        grid.set(.stone, at: HexCoord(row: 0, col: 1))
        grid.set(.stone, at: HexCoord(row: 0, col: 2))
        grid.set(.stone, at: HexCoord(row: 0, col: 3))
        XCTAssertTrue(grid.matchingCluster(from: HexCoord(row: 0, col: 2)).isEmpty)

        // Place bomb adjacent to stone blockers
        let bombCoord = HexCoord(row: 1, col: 2)
        grid.set(.bomb, at: bombCoord)
        let blast = grid.bombBlastCoords(around: bombCoord)
        XCTAssertTrue(blast.contains(bombCoord))
        XCTAssertTrue(blast.contains(HexCoord(row: 0, col: 2)))
        XCTAssertTrue(blast.contains(HexCoord(row: 0, col: 3)))
    }

    func testRainbowWildcardMatchesMultipleAdjacentColorClusters() {
        var grid = HexGrid(parityOffset: 0)
        // Two reds on the left
        grid.set(.color(.red), at: HexCoord(row: 0, col: 1))
        grid.set(.color(.red), at: HexCoord(row: 0, col: 2))
        // Two blues on the right
        grid.set(.color(.blue), at: HexCoord(row: 0, col: 4))
        grid.set(.color(.blue), at: HexCoord(row: 0, col: 5))
        // Single isolated green below (only 2 with rainbow -> should NOT pop)
        grid.set(.color(.green), at: HexCoord(row: 1, col: 3))
        // Rainbow lands between red and blue at (0, 3)
        let rainbowCoord = HexCoord(row: 0, col: 3)
        grid.set(.rainbow, at: rainbowCoord)

        let matched = grid.matchingCluster(from: rainbowCoord)
        XCTAssertEqual(matched, Set([
            HexCoord(row: 0, col: 1),
            HexCoord(row: 0, col: 2),
            HexCoord(row: 0, col: 3),
            HexCoord(row: 0, col: 4),
            HexCoord(row: 0, col: 5),
        ]))
        XCTAssertFalse(matched.contains(HexCoord(row: 1, col: 3)))
    }

    func testRainbowStaysOnBoardWhenNoAdjacentClusterReachesThree() {
        var grid = HexGrid(parityOffset: 0)
        grid.set(.color(.red), at: HexCoord(row: 0, col: 2))
        grid.set(.rainbow, at: HexCoord(row: 0, col: 3))
        XCTAssertTrue(grid.matchingCluster(from: HexCoord(row: 0, col: 3)).isEmpty)
    }

    func testAimGuideTracesSingleWallBounceAndTerminates() {
        let grid = HexGrid(parityOffset: 0)
        let origin = HexGrid.launcherOrigin
        // Aim up-left at 135 degrees -> should hit left wall and bounce up-right to ceiling
        let angle = 135.0 * .pi / 180.0
        let guide = Ballistics.computeAimGuide(grid: grid, origin: origin, angleRadians: angle, maxBounces: 1)
        XCTAssertTrue(guide.bounced)
        XCTAssertGreaterThanOrEqual(guide.points.count, 3)
        XCTAssertEqual(guide.points[1].x, HexGrid.bubbleRadius, accuracy: 1e-4)
        XCTAssertGreaterThan(guide.points.last!.x, guide.points[1].x)
    }

    func testGameEngineDeterminismAndSwapAndScoring() {
        var engineA = GameEngine(stageId: 1, seed: 999)
        var engineB = GameEngine(stageId: 1, seed: 999)

        let initialCurrent = engineA.currentBubble
        let initialNext = engineA.nextBubble
        XCTAssertTrue(engineA.swapBubbles())
        XCTAssertEqual(engineA.currentBubble, initialNext)
        XCTAssertEqual(engineA.nextBubble, initialCurrent)
        XCTAssertTrue(engineB.swapBubbles())

        engineA.setAimAngle(.pi / 2.0)
        engineB.setAimAngle(.pi / 2.0)
        XCTAssertTrue(engineA.fire())
        XCTAssertTrue(engineB.fire())

        var resA: ShotResolution?
        var resB: ShotResolution?
        for _ in 0..<240 {
            if resA == nil { resA = engineA.step(dt: 1.0 / 60.0) }
            if resB == nil { resB = engineB.step(dt: 1.0 / 60.0) }
        }
        XCTAssertNotNil(resA)
        XCTAssertEqual(resA, resB)
        XCTAssertEqual(engineA, engineB)
    }

    func testExponentialDropBonusAndComboMultiplier() {
        XCTAssertEqual(GameEngine.dropBonus(forDroppedCount: 0), 0)
        XCTAssertEqual(GameEngine.dropBonus(forDroppedCount: 1), 20)
        XCTAssertEqual(GameEngine.dropBonus(forDroppedCount: 2), 40)
        XCTAssertEqual(GameEngine.dropBonus(forDroppedCount: 3), 80)
        XCTAssertEqual(GameEngine.dropBonus(forDroppedCount: 6), 640)
        // Capped safely against overflow
        XCTAssertEqual(GameEngine.dropBonus(forDroppedCount: 40), 20 * 1024)

        XCTAssertEqual(GameEngine.comboMultiplier(forCombo: 1), 1.0, accuracy: 1e-9)
        XCTAssertEqual(GameEngine.comboMultiplier(forCombo: 2), 1.5, accuracy: 1e-9)
        XCTAssertEqual(GameEngine.comboMultiplier(forCombo: 6), 3.5, accuracy: 1e-9)
        XCTAssertEqual(GameEngine.comboMultiplier(forCombo: 10), 3.5, accuracy: 1e-9)
    }

    func testEndlessModePushesRowAfterConsecutiveMisses() {
        var engine = GameEngine(endlessSeed: 12345)
        XCTAssertEqual(engine.mode, .endless(seed: 12345))
        XCTAssertEqual(engine.missesUntilRowPush, GameEngine.endlessMissesPerRowPush)

        var sawRowPush = false
        for shotIndex in 0..<25 {
            guard engine.status == .ready else { break }
            // Sweep angles so we eventually accumulate consecutive non-popping shots.
            let angleDeg = 25.0 + Double((shotIndex * 29) % 130)
            engine.setAimAngle(angleDeg * .pi / 180.0)
            XCTAssertTrue(engine.fire())
            for _ in 0..<240 {
                if let res = engine.step(dt: 1.0 / 60.0) {
                    if res.endlessRowPushed {
                        sawRowPush = true
                    }
                    break
                }
            }
            if sawRowPush { break }
        }
        XCTAssertTrue(sawRowPush, "Endless mode should push a new top row after consecutive non-popping shots")
        XCTAssertGreaterThan(engine.endlessRowsPushed, 0)
    }

    func testPuzzleCeilingDropsAfterConfiguredShots() {
        var engine = GameEngine(stageId: 1, seed: 42)
        let threshold = engine.stageDefinition!.shotsPerCeilingDrop
        XCTAssertEqual(engine.shotsUntilCeilingDrop, threshold)

        var ceilingDropped = false
        for shotIndex in 0..<threshold {
            guard engine.status == .ready else { break }
            let angle = (30.0 + Double((shotIndex * 19) % 120)) * .pi / 180.0
            engine.setAimAngle(angle)
            XCTAssertTrue(engine.fire())
            for _ in 0..<240 {
                if let res = engine.step(dt: 1.0 / 60.0) {
                    if res.ceilingDropped { ceilingDropped = true }
                    break
                }
            }
        }
        if engine.status != .won {
            XCTAssertTrue(ceilingDropped, "Puzzle ceiling should drop after shotsPerCeilingDrop shots")
            XCTAssertGreaterThanOrEqual(engine.grid.ceilingDropOffset, 1)
        }
    }

    func testNearestEmptyCoordNeverOverwritesOccupiedRowZeroBand() {
        var grid = HexGrid(parityOffset: 0)
        // Fill rows 0, 1, 2 completely
        for row in 0...2 {
            for col in 0..<grid.columnCount(forRow: row) {
                grid.set(.color(.red), at: HexCoord(row: row, col: col))
            }
        }
        // Ask for nearest empty coord near row 0: must scan beyond +/-2 band and never return an occupied cell.
        let coord = grid.nearestEmptyCoord(to: Point2D(x: 4.0, y: 1.0))
        XCTAssertNotNil(coord)
        XCTAssertNil(grid.bubble(at: coord!))
        XCTAssertEqual(coord!.row, 3)
    }

    func testAimGuideCornerShotDoesNotPhantomBounceAboveCeiling() {
        let grid = HexGrid(parityOffset: 0)
        // Aim steeply toward the top-left corner from near the top so ceiling is reached before wall.
        let origin = Point2D(x: 1.8, y: 2.2)
        let angle = 115.0 * .pi / 180.0
        let guide = Ballistics.computeAimGuide(grid: grid, origin: origin, angleRadians: angle, maxBounces: 1)
        XCTAssertFalse(guide.bounced, "Ray hitting ceiling before left wall must not report a phantom wall bounce")
        XCTAssertEqual(guide.points.last!.y, HexGrid.bubbleRadius, accuracy: 1e-4)
    }

    func testEndlessMissCounterResetsOnPoppingShot() {
        var engine = GameEngine(endlessSeed: 777)
        // Set up an easy guaranteed match at row 5? Instead verify via direct controlled puzzle/endless board:
        // Force a miss then verify missesUntilRowPush decrements; then pop and verify reset.
        var sawDecrement = false
        var sawReset = false
        for shotIndex in 0..<30 {
            guard engine.status == .ready else { break }
            let beforeMisses = engine.missesUntilRowPush
            let angleDeg = 22.0 + Double((shotIndex * 31) % 136)
            engine.setAimAngle(angleDeg * .pi / 180.0)
            XCTAssertTrue(engine.fire())
            for _ in 0..<240 {
                if let res = engine.step(dt: 1.0 / 60.0) {
                    if res.popped.isEmpty && !res.endlessRowPushed {
                        if engine.missesUntilRowPush == beforeMisses - 1 {
                            sawDecrement = true
                        }
                    } else if !res.popped.isEmpty && !res.endlessRowPushed {
                        XCTAssertEqual(engine.missesUntilRowPush, GameEngine.endlessMissesPerRowPush)
                        if beforeMisses < GameEngine.endlessMissesPerRowPush {
                            sawReset = true
                        }
                    }
                    break
                }
            }
            if sawDecrement && sawReset { break }
        }
        XCTAssertTrue(sawDecrement, "Non-popping shot should decrement miss counter")
        XCTAssertTrue(sawReset, "Popping shot after a miss must reset consecutive miss counter")
    }
}
