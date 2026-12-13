import XCTest
@testable import WhiskersCore

final class HexGridAndRulesTests: XCTestCase {
    func testAlternatingColumnCountsAndParityFlipOnTopRowPush() {
        var grid = HexGrid(parityOffset: 0)
        XCTAssertEqual(HexGrid.evenRowColumns, 11)
        XCTAssertEqual(HexGrid.oddRowColumns, 10)
        XCTAssertEqual(HexGrid.dangerRow, 15)
        XCTAssertEqual(GameEngine.endlessInitialRows, 8)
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
        // Use a custom stage with enough distinct anchor clusters that firing 4 non-matching shots
        // cannot clear the stage, guaranteeing the ceiling-drop assertions always execute.
        let stage = StageDefinition(
            id: 1,
            world: .redPandaGrove,
            stageInWorld: 1,
            name: "Ceiling Drop Regression",
            shotsPerCeilingDrop: 4,
            allowSpecials: false,
            specialProbability: 0.0,
            parShots: 12,
            layout: [
                HexCoord(row: 0, col: 0): .color(.red),
                HexCoord(row: 0, col: 1): .color(.blue),
                HexCoord(row: 0, col: 5): .color(.green),
                HexCoord(row: 0, col: 9): .color(.yellow),
                HexCoord(row: 0, col: 10): .color(.red),
            ],
            palette: [.red, .blue, .green, .yellow],
            objective: .clearAll
        )
        var engine = GameEngine(customStage: stage, seed: 42, initialBubble: .color(.red))
        XCTAssertEqual(engine.shotsUntilCeilingDrop, 4)

        var ceilingDropped = false
        for shotIndex in 0..<4 {
            XCTAssertEqual(engine.status, .ready, "Engine should remain ready before shot \(shotIndex + 1)")
            // Aim straight up at the green anchor so shots stack without clearing the distant anchors.
            engine.setAimAngle(.pi * 0.5)
            XCTAssertTrue(engine.fire())
            for _ in 0..<240 {
                if let res = engine.step(dt: 1.0 / 60.0) {
                    if res.ceilingDropped { ceilingDropped = true }
                    break
                }
            }
        }
        XCTAssertNotEqual(engine.status, .won, "Test setup must not short-circuit ceiling drop via early win")
        XCTAssertTrue(ceilingDropped, "Puzzle ceiling MUST drop after shotsPerCeilingDrop shots")
        XCTAssertEqual(engine.grid.ceilingDropOffset, 1)
    }

    func testAimGuideMatchesPhysicsExactlyAcrossFrameRatesOnAll30Stages() {
        let frameRates: [Double] = [30.0, 60.0, 120.0]

        // Explicitly verify Stage 1 @ 118.41° case plus full sweep across all 30 tall stages with scrolled cameraTopRow.
        let stage1 = StageCatalog.stage(id: 1)!
        let stage1Grid = HexGrid(parityOffset: stage1.initialParity, cells: stage1.layout)
        let stage1CameraTop = Double(max(0, (stage1Grid.lowestVisualRow() ?? 0) - HexGrid.targetBottomVisibleRow))
        let stage1Origin = Point2D(
            x: HexGrid.launcherOrigin.x,
            y: HexGrid.launcherOrigin.y + stage1CameraTop * HexGrid.rowHeight
        )
        let stage1MinSnapRow = max(0, Int(floor(stage1CameraTop)) - stage1Grid.ceilingDropOffset)
        let exactAngle = 118.41 * .pi / 180.0
        let exactGuide = Ballistics.computeAimGuide(
            grid: stage1Grid,
            origin: stage1Origin,
            angleRadians: exactAngle,
            maxBounces: 1,
            piercing: false,
            bubbleKind: .color(.red),
            cameraTopRow: stage1CameraTop
        )
        XCTAssertNotNil(exactGuide.predictedSnapCoord)
        for hz in frameRates {
            var proj = ActiveProjectile(
                position: stage1Origin,
                velocity: Ballistics.velocity(forAngleRadians: exactAngle),
                kind: .color(.red)
            )
            var collided = false
            for _ in 0..<Int(hz * 6) {
                if Ballistics.stepProjectile(&proj, grid: stage1Grid, dt: 1.0 / hz, cameraTopRow: stage1CameraTop) {
                    collided = true
                    break
                }
            }
            XCTAssertTrue(collided, "Stage 1 @ 118.41° failed to collide at \(hz) Hz")
            XCTAssertEqual(
                stage1Grid.nearestEmptyCoord(to: proj.position, minRow: stage1MinSnapRow),
                exactGuide.predictedSnapCoord,
                "Stage 1 @ 118.41° mismatch at \(hz) Hz"
            )
            XCTAssertEqual(proj.bouncedDuringFlight, exactGuide.bounced)
        }

        var checkedPredictions = 0
        for stage in StageCatalog.stages {
            let grid = HexGrid(parityOffset: stage.initialParity, cells: stage.layout)
            let lowest = grid.lowestVisualRow() ?? 0
            let cameraTopRow = lowest >= HexGrid.dangerRow
                ? Double(max(0, lowest - HexGrid.targetBottomVisibleRow))
                : 0.0
            let origin = Point2D(
                x: HexGrid.launcherOrigin.x,
                y: HexGrid.launcherOrigin.y + cameraTopRow * HexGrid.rowHeight
            )
            let minSnapRow = max(0, Int(floor(cameraTopRow)) - grid.ceilingDropOffset)
            let kind: BubbleKind = .color(stage.palette.first ?? .red)
            for deg in stride(from: 10.0, through: 170.0, by: 2.0) {
                let rad = deg * .pi / 180.0
                let guide = Ballistics.computeAimGuide(
                    grid: grid,
                    origin: origin,
                    angleRadians: rad,
                    maxBounces: 1,
                    piercing: false,
                    bubbleKind: kind,
                    cameraTopRow: cameraTopRow
                )
                guard let predicted = guide.predictedSnapCoord else { continue }
                checkedPredictions += 1

                for hz in frameRates {
                    var proj = ActiveProjectile(
                        position: origin,
                        velocity: Ballistics.velocity(forAngleRadians: rad),
                        kind: kind
                    )
                    var collided = false
                    for _ in 0..<Int(hz * 6) {
                        if Ballistics.stepProjectile(&proj, grid: grid, dt: 1.0 / hz, cameraTopRow: cameraTopRow) {
                            collided = true
                            break
                        }
                    }
                    XCTAssertTrue(collided, "Stage \(stage.id) @ \(deg)° did not collide at \(hz) Hz")
                    let actualSnap = grid.nearestEmptyCoord(to: proj.position, minRow: minSnapRow)
                    XCTAssertEqual(
                        actualSnap,
                        predicted,
                        "Stage \(stage.id) @ \(deg)° at \(hz) Hz: guide predicted \(predicted) but physics snapped to \(String(describing: actualSnap))"
                    )
                    XCTAssertEqual(
                        proj.bouncedDuringFlight,
                        guide.bounced,
                        "Stage \(stage.id) @ \(deg)° bounce mismatch at \(hz) Hz"
                    )
                }
            }
        }
        XCTAssertGreaterThan(checkedPredictions, 1200, "Should verify over a thousand predicted shots across all 30 stages")
    }

    func testGameEngineDeterminismAcross30And60And120Hz() {
        let angles = [118.41, 64.5, 142.0, 90.0, 38.25, 125.75].map { $0 * .pi / 180.0 }

        func runSimulation(hz: Double) -> (GameEngine, [ShotResolution]) {
            var engine = GameEngine(stageId: 1, seed: 2026)
            var resolutions: [ShotResolution] = []
            for angle in angles {
                guard engine.status == .ready else { break }
                engine.setAimAngle(angle)
                let guide = engine.aimGuide()
                XCTAssertTrue(engine.fire())
                var settled: ShotResolution?
                for _ in 0..<Int(hz * 6) {
                    if let res = engine.step(dt: 1.0 / hz) {
                        settled = res
                        break
                    }
                }
                guard let res = settled else {
                    XCTFail("Shot did not settle at \(hz) Hz")
                    break
                }
                if let predicted = guide.predictedSnapCoord {
                    XCTAssertEqual(res.snappedCoord, predicted, "Engine snap must match aimGuide at \(hz) Hz")
                }
                resolutions.append(res)
            }
            return (engine, resolutions)
        }

        let (engine30, res30) = runSimulation(hz: 30.0)
        let (engine60, res60) = runSimulation(hz: 60.0)
        let (engine120, res120) = runSimulation(hz: 120.0)

        XCTAssertEqual(res30, res60)
        XCTAssertEqual(res60, res120)
        XCTAssertEqual(engine30, engine60)
        XCTAssertEqual(engine60, engine120)
    }

    func testNearestEmptyCoordFallbackPicksClosestCellAcrossAllRows() {
        var grid = HexGrid(parityOffset: 0)
        // Fill rows 0...8 EXCEPT one distant empty cell at (0, 10).
        // Target point is near row 6, col 5 -> local band rows 4...8 is completely full!
        // Full-grid fallback must scan past row 0 and pick the much closer empty cell on row 9.
        for row in 0...8 {
            for col in 0..<grid.columnCount(forRow: row) {
                if row == 0 && col == 10 { continue }
                grid.set(.color(.blue), at: HexCoord(row: row, col: col))
            }
        }
        let target = grid.center(for: HexCoord(row: 6, col: 5))
        let coord = grid.nearestEmptyCoord(to: target)
        XCTAssertNotNil(coord)
        XCTAssertEqual(coord?.row, 9, "Full-grid fallback must not early-return a distant empty cell on row 0")
        XCTAssertNil(grid.bubble(at: coord!))
    }

    func testSettleFallbackNeverOverwritesOccupiedRowZeroWhenGridIsCompletelyFull() {
        var layout: [HexCoord: BubbleKind] = [:]
        let tempGrid = HexGrid(parityOffset: 0)
        // Fill through dangerRow + 18 so even the full-grid fallback has zero empty cells.
        for row in 0...(HexGrid.dangerRow + 18) {
            for col in 0..<tempGrid.columnCount(forRow: row) {
                layout[HexCoord(row: row, col: col)] = .stone
            }
        }
        let stage = StageDefinition(
            id: 99,
            world: .redPandaGrove,
            stageInWorld: 1,
            name: "Full Grid Fail-Safe",
            shotsPerCeilingDrop: 10,
            allowSpecials: false,
            specialProbability: 0.0,
            parShots: 10,
            layout: layout,
            palette: [.red, .blue],
            objective: .clearAll
        )
        var engine = GameEngine(customStage: stage, seed: 1, initialBubble: .color(.red))
        let rowZeroBefore = (0..<engine.grid.columnCount(forRow: 0)).map {
            engine.grid.bubble(at: HexCoord(row: 0, col: $0))
        }

        engine.setAimAngle(.pi * 0.5)
        XCTAssertTrue(engine.fire())
        var resolution: ShotResolution?
        for _ in 0..<120 {
            if let res = engine.step(dt: 1.0 / 60.0) {
                resolution = res
                break
            }
        }
        XCTAssertNotNil(resolution)
        XCTAssertFalse(resolution!.didSnap, "Fail-safe settle must report didSnap == false when no empty cell exists")
        XCTAssertEqual(engine.status, .lost)
        XCTAssertEqual(resolution!.statusAfterShot, .lost)

        let rowZeroAfter = (0..<engine.grid.columnCount(forRow: 0)).map {
            engine.grid.bubble(at: HexCoord(row: 0, col: $0))
        }
        XCTAssertEqual(rowZeroAfter, rowZeroBefore, "Fail-safe settle must never overwrite occupied row-0 cells")
    }

    func testDangerLineLossOnDirectSnapAndOnCeilingDrop() {
        // Case A: Direct snap reaching HexGrid.dangerRow triggers loss.
        var verticalColumn: [HexCoord: BubbleKind] = [:]
        for row in 0..<HexGrid.dangerRow {
            verticalColumn[HexCoord(row: row, col: 5)] = (row % 2 == 0) ? .color(.blue) : .color(.green)
        }
        let directStage = StageDefinition(
            id: 97,
            world: .redPandaGrove,
            stageInWorld: 1,
            name: "Direct Danger Line",
            shotsPerCeilingDrop: 10,
            allowSpecials: false,
            specialProbability: 0.0,
            parShots: 10,
            layout: verticalColumn,
            palette: [.red, .blue, .green],
            objective: .clearAll
        )
        var directEngine = GameEngine(customStage: directStage, seed: 5, initialBubble: .color(.red))
        directEngine.setAimAngle(.pi * 0.5)
        XCTAssertTrue(directEngine.fire())
        var directRes: ShotResolution?
        for _ in 0..<240 {
            if let res = directEngine.step(dt: 1.0 / 60.0) {
                directRes = res
                break
            }
        }
        XCTAssertNotNil(directRes)
        XCTAssertTrue(directRes!.didSnap)
        XCTAssertEqual(directRes!.statusAfterShot, .lost)
        XCTAssertEqual(directEngine.status, .lost)

        // Case B: Ceiling drop pushing row (dangerRow - 1) to visual row dangerRow triggers loss.
        let dropStage = StageDefinition(
            id: 98,
            world: .redPandaGrove,
            stageInWorld: 1,
            name: "Ceiling Drop Danger Line",
            shotsPerCeilingDrop: 1,
            allowSpecials: false,
            specialProbability: 0.0,
            parShots: 10,
            layout: verticalColumn,
            palette: [.red, .blue, .green],
            objective: .clearAll
        )
        var dropEngine = GameEngine(customStage: dropStage, seed: 6, initialBubble: .color(.red))
        // Fire to the far left ceiling (row 0) so the shot itself snaps high up, while the ceiling drop pushes row 22 to dangerRow 23.
        dropEngine.setAimAngle(140.0 * .pi / 180.0)
        XCTAssertTrue(dropEngine.fire())
        var dropRes: ShotResolution?
        for _ in 0..<240 {
            if let res = dropEngine.step(dt: 1.0 / 60.0) {
                dropRes = res
                break
            }
        }
        XCTAssertNotNil(dropRes)
        XCTAssertTrue(dropRes!.ceilingDropped)
        XCTAssertEqual(dropRes!.statusAfterShot, .lost)
        XCTAssertEqual(dropEngine.status, .lost)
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
