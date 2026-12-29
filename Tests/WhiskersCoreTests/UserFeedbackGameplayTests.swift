import XCTest
@testable import WhiskersCore

final class UserFeedbackGameplayTests: XCTestCase {
    private func stepUntilSettled(_ engine: inout GameEngine, dt: Double = 1.0 / 60.0, maxSteps: Int = 360) -> (resolution: ShotResolution?, steps: Int) {
        for step in 1...maxSteps {
            if let resolution = engine.step(dt: dt) {
                return (resolution, step)
            }
        }
        return (nil, maxSteps)
    }

    // MARK: - R1: Bubble-Charged Column Beam

    func testColumnBeamAccumulatesPopsAndDropsAndNeverResetsOnMiss() {
        var layout: [HexCoord: BubbleKind] = [
            // Persistent left-side anchor so board never empties
            HexCoord(row: 0, col: 0): .color(.green),
            HexCoord(row: 0, col: 1): .color(.yellow),
            // Target cluster: (0,4) & (0,5) red supporting 4 dangling bubbles anchored only via (0,4)
            HexCoord(row: 0, col: 4): .color(.red),
            HexCoord(row: 0, col: 5): .color(.red),
            HexCoord(row: 1, col: 3): .color(.blue),
            HexCoord(row: 2, col: 3): .color(.green),
            HexCoord(row: 2, col: 4): .color(.yellow),
            HexCoord(row: 3, col: 3): .color(.purple),
        ]
        let stage = StageDefinition(
            id: 901,
            world: .redPandaGrove,
            stageInWorld: 1,
            name: "Beam Charge Accumulation",
            shotsPerCeilingDrop: 12,
            allowSpecials: false,
            specialProbability: 0.0,
            parShots: 20,
            layout: layout,
            palette: [.red, .blue, .green, .yellow, .purple],
            objective: .clearAll
        )

        var engine = GameEngine(customStage: stage, seed: 101, initialBubble: .color(.red))
        XCTAssertEqual(engine.beamChargeThreshold, 7)
        XCTAssertEqual(engine.comboCharge, 0)
        XCTAssertFalse(engine.beamReady)

        // Shot 1: shoot straight up into (0,4)/(0,5) red -> pops 3 + drops 4 => 1 popping-shot streak
        engine.setAimAngle(.pi * 0.5)
        XCTAssertTrue(engine.fire())
        let (res1, _) = stepUntilSettled(&engine)
        XCTAssertNotNil(res1)
        XCTAssertEqual(res1!.popped.count, 3)
        XCTAssertEqual(res1!.dropped.count, 4)
        XCTAssertEqual(engine.popStreakCharge, 1)
        XCTAssertEqual(engine.comboCharge, 1)
        XCTAssertEqual(engine.comboCount, 1)

        // Shot 2: intentional miss on far-right ceiling -> comboCount and partial streak reset to 0
        let missStage = StageDefinition(
            id: 901,
            world: .redPandaGrove,
            stageInWorld: 1,
            name: "Beam Charge Miss",
            shotsPerCeilingDrop: 12,
            allowSpecials: false,
            specialProbability: 0.0,
            parShots: 20,
            layout: engine.grid.cells,
            palette: [.red, .blue, .green, .yellow, .purple],
            objective: .clearAll
        )
        var missEngine = GameEngine(customStage: missStage, seed: 102, initialBubble: .color(.purple))
        missEngine.debugSetComboCharge(engine.comboCharge)
        let farRight = Point2D(x: HexGrid.boardWidth - HexGrid.bubbleRadius, y: HexGrid.bubbleRadius)
        missEngine.setAimAngle(Ballistics.aimAngle(from: missEngine.worldLauncherOrigin, toward: farRight)!)
        XCTAssertTrue(missEngine.fire())
        let (missRes, _) = stepUntilSettled(&missEngine)
        XCTAssertNotNil(missRes)
        XCTAssertTrue(missRes!.popped.isEmpty)
        XCTAssertEqual(missEngine.comboCount, 0)
        XCTAssertEqual(missEngine.comboCharge, 0, "Non-popping misses reset an unearned partial streak")

        // Verify .fasterFireball lowers threshold from 7 to 5
        var perkEngine = GameEngine(customStage: stage, seed: 103, companionTrait: .fasterFireball)
        XCTAssertEqual(perkEngine.beamChargeThreshold, 5)
        perkEngine.debugSetComboCharge(4)
        XCTAssertFalse(perkEngine.beamReady)
        perkEngine.debugSetComboCharge(5)
        XCTAssertTrue(perkEngine.beamReady)

        // Avoid unused warning if layout mutated later
        layout.removeAll()
    }

    func testColumnBeamEquipAimCancelSwapAndFireDropsDisconnectedAndUpdatesStats() {
        let layout: [HexCoord: BubbleKind] = [
            HexCoord(row: 0, col: 0): .color(.red),
            HexCoord(row: 0, col: 1): .color(.blue),
            HexCoord(row: 0, col: 2): .color(.green),
            HexCoord(row: 0, col: 3): .color(.yellow),
            // Column 5 pillar supporting a side branch that will disconnect once col 5 is blasted
            HexCoord(row: 0, col: 5): .color(.red),
            HexCoord(row: 1, col: 5): .color(.blue),
            HexCoord(row: 2, col: 5): .color(.green),
            HexCoord(row: 3, col: 5): .color(.red),
            HexCoord(row: 4, col: 5): .color(.blue),
            HexCoord(row: 4, col: 6): .color(.green),
            HexCoord(row: 5, col: 6): .color(.yellow),
        ]
        let stage = StageDefinition(
            id: 902,
            world: .redPandaGrove,
            stageInWorld: 2,
            name: "Beam Equip Cancel Fire",
            shotsPerCeilingDrop: 12,
            allowSpecials: true,
            specialProbability: 0.0,
            parShots: 20,
            layout: layout,
            palette: [.red, .blue, .green, .yellow],
            objective: .clearAll
        )
        var engine = GameEngine(customStage: stage, seed: 202, initialBubble: .bomb)
        let savedCurrent = engine.currentBubble
        let savedNext = engine.nextBubble
        let savedUpcoming = engine.upcomingBubble

        // Cannot equip or cancel before charged
        XCTAssertFalse(engine.equipBeam())
        XCTAssertFalse(engine.cancelBooster())
        XCTAssertTrue(engine.swapBubbles())
        XCTAssertTrue(engine.swapBubbles()) // swap back

        engine.debugSetComboCharge(GameEngine.beamChargeThreshold)
        XCTAssertTrue(engine.beamReady)
        XCTAssertTrue(engine.equipBeam())
        XCTAssertEqual(engine.equippedBooster, .beam)
        XCTAssertEqual(engine.comboCharge, GameEngine.beamChargeThreshold)
        XCTAssertEqual(engine.currentBubble, savedCurrent)
        XCTAssertEqual(engine.nextBubble, savedNext)
        XCTAssertEqual(engine.upcomingBubble, savedUpcoming)
        XCTAssertFalse(engine.swapBubbles(), "swapBubbles() must be blocked while booster is equipped")
        XCTAssertFalse(engine.equipBeam(), "Re-equipping already-equipped .beam should return false")

        // Straight laser trajectory with predictedBeamCoords and no snap coord
        engine.setAimAngle(.pi * 0.5)
        let guide = engine.aimGuide()
        XCTAssertFalse(guide.bounced)
        XCTAssertNil(guide.predictedSnapCoord)
        XCTAssertEqual(guide.points.count, 2)
        XCTAssertNotNil(guide.beamEndpoint)
        XCTAssertTrue(guide.predictedBeamCoords.contains(HexCoord(row: 0, col: 5)))
        XCTAssertTrue(guide.predictedBeamCoords.contains(HexCoord(row: 4, col: 5)))

        // Cancel preserves charge, queue, and re-enables swap
        XCTAssertTrue(engine.cancelBooster())
        XCTAssertNil(engine.equippedBooster)
        XCTAssertEqual(engine.comboCharge, GameEngine.beamChargeThreshold)
        XCTAssertEqual(engine.currentBubble, savedCurrent)
        XCTAssertEqual(engine.nextBubble, savedNext)
        XCTAssertEqual(engine.upcomingBubble, savedUpcoming)
        XCTAssertTrue(engine.swapBubbles())
        XCTAssertTrue(engine.swapBubbles())

        // Equip and fire Beam -> blasts col 5, drops (4,6) & (5,6) immediately, preserves queue, resets charge
        XCTAssertTrue(engine.equipBeam())
        XCTAssertTrue(engine.fire())
        let (res, _) = stepUntilSettled(&engine)
        XCTAssertNotNil(res)
        XCTAssertEqual(res!.beamKindFired, .beam)
        XCTAssertFalse(res!.didSnap)
        XCTAssertNotNil(res!.beamOrigin)
        XCTAssertNotNil(res!.beamEndpoint)
        XCTAssertEqual(engine.comboCharge, 0)
        XCTAssertFalse(engine.beamReady)
        XCTAssertNil(engine.equippedBooster)
        XCTAssertEqual(engine.currentBubble, savedCurrent)
        XCTAssertEqual(engine.nextBubble, savedNext)
        XCTAssertEqual(engine.upcomingBubble, savedUpcoming)
        XCTAssertTrue(res!.popped.map(\.coord).contains(HexCoord(row: 0, col: 5)))
        let droppedCoords = Set(res!.dropped.map(\.coord))
        XCTAssertTrue(droppedCoords.contains(HexCoord(row: 4, col: 6)))
        XCTAssertTrue(droppedCoords.contains(HexCoord(row: 5, col: 6)))

        var progress = PlayerProgress()
        progress.recordShotResolution(res!, runBankShots: 0)
        XCTAssertEqual(progress.stats.totalFireballsUsed, 1)
    }

    // MARK: - R2: Win-Streak Super Beam

    func testPlayerProgressWinStreakTrackingLegacyDecodeAndLossReset() throws {
        // Legacy JSON missing stageWinStreak / bestWinStreak decodes cleanly to 0
        let legacyJSON = Data("""
        {
          "highestUnlockedStage": 4,
          "stageRecords": { "1": { "bestScore": 1200, "stars": 3 } },
          "endlessHighScore": 500,
          "lastEndlessSeed": 42,
          "dailyBestScores": {},
          "dailyStreak": 0,
          "unlockedDailyFactIds": [],
          "stats": {},
          "unlockedAnimalIds": ["rusty", "mochi", "pip"],
          "seenMechanicTips": []
        }
        """.utf8)
        var progress = try JSONDecoder().decode(PlayerProgress.self, from: legacyJSON)
        XCTAssertEqual(progress.stageWinStreak, 0)
        XCTAssertEqual(progress.bestWinStreak, 0)

        progress.recordStageWin(stageId: 1, score: 1500, stars: 3)
        XCTAssertEqual(progress.stageWinStreak, 1)
        XCTAssertEqual(progress.bestWinStreak, 1)

        progress.recordDailyWin(dateKey: "2026-12-10", score: 1600)
        XCTAssertEqual(progress.stageWinStreak, 2)
        XCTAssertEqual(progress.bestWinStreak, 2)

        // Replaying same-day Daily must NOT double-increment streak
        progress.recordDailyWin(dateKey: "2026-12-10", score: 2100)
        XCTAssertEqual(progress.stageWinStreak, 2)
        XCTAssertEqual(progress.bestWinStreak, 2)

        progress.recordDailyWin(dateKey: "2026-12-11", score: 1800)
        XCTAssertEqual(progress.stageWinStreak, GameEngine.superBeamStreakThreshold)
        XCTAssertEqual(progress.bestWinStreak, 3)

        // Loss resets current streak while preserving bestWinStreak
        progress.recordLevelLoss()
        XCTAssertEqual(progress.stageWinStreak, 0)
        XCTAssertEqual(progress.bestWinStreak, 3)
    }

    func testSuperBeamWiderRadiusSwitchingCancelAndIndependentChargeConsumption() {
        XCTAssertEqual(GameEngine.superBeamStreakThreshold, 3)
        XCTAssertGreaterThan(Ballistics.superBeamHitRadius, Ballistics.beamHitRadius)

        // Wide multi-column cluster at rows 0...2 across cols 3...7
        var layout: [HexCoord: BubbleKind] = [
            HexCoord(row: 0, col: 0): .color(.green), // keep board alive
        ]
        for row in 0...2 {
            for col in 3...7 {
                layout[HexCoord(row: row, col: col)] = .color(.red)
            }
        }
        let stage = StageDefinition(
            id: 903,
            world: .sunlitCatLoft,
            stageInWorld: 3,
            name: "Wide Super Beam",
            shotsPerCeilingDrop: 12,
            allowSpecials: false,
            specialProbability: 0.0,
            parShots: 20,
            layout: layout,
            palette: [.red, .green],
            objective: .clearAll
        )

        var engine = GameEngine(customStage: stage, seed: 303, initialBubble: .color(.green), superBeamAvailable: true)
        engine.debugSetComboCharge(GameEngine.beamChargeThreshold)
        engine.setAimAngle(.pi * 0.5)

        XCTAssertTrue(engine.superBeamAvailable)
        XCTAssertTrue(engine.superBeamReady)
        XCTAssertTrue(engine.equipBeam())
        let narrowGuide = engine.aimGuide()

        // Seamless switch to Super Beam + cancel preservation
        XCTAssertTrue(engine.equipSuperBeam())
        XCTAssertEqual(engine.equippedBooster, .superBeam)
        let wideGuide = engine.aimGuide()

        XCTAssertGreaterThan(
            wideGuide.predictedBeamCoords.count,
            narrowGuide.predictedBeamCoords.count,
            "Super Beam (hitRadius 2.75) must hit strictly more column bubbles than standard Beam (1.35)"
        )
        XCTAssertTrue(narrowGuide.predictedBeamCoords.isSubset(of: wideGuide.predictedBeamCoords))

        XCTAssertTrue(engine.cancelBooster())
        XCTAssertNil(engine.equippedBooster)
        XCTAssertTrue(engine.superBeamAvailable)
        XCTAssertEqual(engine.comboCharge, GameEngine.beamChargeThreshold)

        // Fire Super Beam: consumes superBeamAvailable ONLY, leaving comboCharge intact
        let savedCurrent = engine.currentBubble
        XCTAssertTrue(engine.equipSuperBeam())
        XCTAssertTrue(engine.fire())
        let (res, _) = stepUntilSettled(&engine)
        XCTAssertNotNil(res)
        XCTAssertEqual(res!.beamKindFired, .superBeam)
        XCTAssertFalse(engine.superBeamAvailable)
        XCTAssertFalse(engine.superBeamReady)
        XCTAssertEqual(engine.comboCharge, GameEngine.beamChargeThreshold, "Firing Super Beam must not consume comboCharge")
        XCTAssertEqual(engine.currentBubble, savedCurrent)
        XCTAssertEqual(Set(res!.popped.map(\.coord)), wideGuide.predictedBeamCoords)

        // Daily Challenge also supports superBeamAvailable
        var daily = GameEngine(dailyDateKey: "2026-12-13", superBeamAvailable: true)
        XCTAssertTrue(daily.superBeamAvailable)
        XCTAssertTrue(daily.equipSuperBeam())
    }

    // MARK: - R3: Snappy Shot Speed & Deterministic Pop/Drop Scoring

    func testSnappyLaunchSpeedYieldsFastFlightAcrossViewport() {
        XCTAssertEqual(Ballistics.launchSpeed, 82.0, accuracy: 1e-9)

        var engine = GameEngine(stageId: 1, seed: 101)
        engine.setAimAngle(.pi * 0.5)
        XCTAssertTrue(engine.fire())
        let (res, steps) = stepUntilSettled(&engine, dt: 1.0 / 60.0)
        XCTAssertNotNil(res)
        let flightSeconds = Double(steps) / 60.0
        XCTAssertGreaterThanOrEqual(flightSeconds, 0.12)
        XCTAssertLessThanOrEqual(flightSeconds, 0.32, "Snappy shot speed should resolve across viewport in ~0.25s")
    }

    func testDeterministicPopDropScoringAndComboTracking() {
        let layout: [HexCoord: BubbleKind] = [
            HexCoord(row: 0, col: 0): .color(.yellow),
            HexCoord(row: 0, col: 4): .color(.red),
            HexCoord(row: 0, col: 5): .color(.red),
            HexCoord(row: 1, col: 3): .color(.blue),
            HexCoord(row: 2, col: 3): .color(.green),
        ]
        let stage = StageDefinition(
            id: 904,
            world: .redPandaGrove,
            stageInWorld: 4,
            name: "Pop Drop Scoring",
            shotsPerCeilingDrop: 12,
            allowSpecials: false,
            specialProbability: 0.0,
            parShots: 20,
            layout: layout,
            palette: [.red, .blue, .green, .yellow],
            objective: .clearAll
        )
        var engineA = GameEngine(customStage: stage, seed: 55, initialBubble: .color(.red))
        var engineB = GameEngine(customStage: stage, seed: 55, initialBubble: .color(.red))
        engineA.setAimAngle(.pi * 0.5)
        engineB.setAimAngle(.pi * 0.5)

        XCTAssertTrue(engineA.fire())
        XCTAssertTrue(engineB.fire())
        let (resA, _) = stepUntilSettled(&engineA)
        let (resB, _) = stepUntilSettled(&engineB)
        XCTAssertNotNil(resA)
        XCTAssertEqual(resA, resB)
        XCTAssertEqual(resA!.popped.count, 3)
        XCTAssertEqual(resA!.dropped.count, 2)
        XCTAssertEqual(resA!.comboCount, 1)
        XCTAssertEqual(resA!.dropBonus, GameEngine.dropBonus(forDroppedCount: 2))
        XCTAssertGreaterThan(resA!.bucketBonus, 0)
        XCTAssertEqual(resA!.bucketHits.count, 2)
        XCTAssertEqual(resA!.scoreAwarded, 30 + resA!.dropBonus + resA!.bucketBonus)
        XCTAssertEqual(engineA.score, engineB.score)
    }

    // MARK: - R4: Scrolling Tall Levels

    func testAll30StagesAndDailyStartScrolledWhileEndlessStartsAtZero() {
        for stage in StageCatalog.stages {
            let engine = GameEngine(stageId: stage.id, seed: 777)
            let maxRow = engine.grid.lowestVisualRow() ?? 0
            XCTAssertGreaterThanOrEqual(maxRow, 17, "Stage \(stage.id) should be tall (18-24 rows)")
            XCTAssertLessThanOrEqual(maxRow, 23)
            XCTAssertGreaterThan(engine.cameraTopRow, 0.0, "Stage \(stage.id) must start scrolled down")
            XCTAssertEqual(
                Double(maxRow) - engine.cameraTopRow,
                Double(HexGrid.targetBottomVisibleRow),
                accuracy: 1e-9
            )
            XCTAssertFalse(engine.hasReachedDangerLine)
        }

        let daily = GameEngine(dailyDateKey: "2026-12-13")
        XCTAssertEqual(daily.grid.lowestVisualRow(), 19)
        XCTAssertEqual(daily.cameraTopRow, Double(19 - HexGrid.targetBottomVisibleRow), accuracy: 1e-9)

        let endless = GameEngine(endlessSeed: 99)
        XCTAssertEqual(GameEngine.endlessInitialRows, 8)
        XCTAssertEqual(endless.grid.lowestVisualRow(), 7)
        XCTAssertEqual(endless.cameraTopRow, 0.0, accuracy: 1e-9)
    }

    func testClearingBottomRowsScrollsCameraUpwardAndNeverScrollsDownwardOnCeilingDrop() {
        // 18-row tall stage (rows 0...17): rows 0...14 on col 0 & 1, rows 15...17 red cluster on col 5
        var layout: [HexCoord: BubbleKind] = [:]
        for row in 0...13 {
            layout[HexCoord(row: row, col: 0)] = .color(.green)
            layout[HexCoord(row: row, col: 1)] = .color(.yellow)
        }
        // Bridge down to col 5 at row 14...17 so everything is ceiling-anchored
        for col in 1...5 {
            layout[HexCoord(row: 14, col: col)] = .color(.blue)
        }
        layout[HexCoord(row: 15, col: 5)] = .color(.red)
        layout[HexCoord(row: 16, col: 5)] = .color(.red)
        layout[HexCoord(row: 17, col: 5)] = .color(.red)

        let stage = StageDefinition(
            id: 905,
            world: .redPandaGrove,
            stageInWorld: 5,
            name: "Tall Camera Scroll",
            shotsPerCeilingDrop: 2,
            allowSpecials: false,
            specialProbability: 0.0,
            parShots: 30,
            layout: layout,
            palette: [.red, .blue, .green, .yellow],
            objective: .clearAll,
            ceilingDropInterval: 2
        )

        var engine = GameEngine(customStage: stage, seed: 404, initialBubble: .color(.red))
        XCTAssertEqual(engine.cameraTopRow, 8.0, accuracy: 1e-9) // 17 - 9

        // Shot 1: clear bottom red cluster at col 5 -> lowestVisualRow drops from 17 to 14 -> cameraTopRow scrolls to 5.0
        let target = engine.grid.center(for: HexCoord(row: 17, col: 5))
        engine.setAimAngle(Ballistics.aimAngle(from: engine.worldLauncherOrigin, toward: target)!)
        XCTAssertTrue(engine.fire())
        let (res1, _) = stepUntilSettled(&engine)
        XCTAssertNotNil(res1)
        XCTAssertGreaterThanOrEqual(res1!.popped.count, 3)
        XCTAssertEqual(engine.grid.lowestVisualRow(), 14)
        XCTAssertEqual(engine.cameraTopRow, 5.0, accuracy: 1e-9)

        // Shot 2: miss on far right triggers ceiling drop (lowestVisualRow rises 14 -> 15);
        // cameraTopRow MUST NOT scroll downward (stays 5.0)!
        let missTarget = Point2D(
            x: HexGrid.boardWidth - HexGrid.bubbleRadius,
            y: engine.visibleCeilingStopY
        )
        engine.setAimAngle(Ballistics.aimAngle(from: engine.worldLauncherOrigin, toward: missTarget)!)
        XCTAssertTrue(engine.fire())
        let (res2, _) = stepUntilSettled(&engine)
        XCTAssertNotNil(res2)
        XCTAssertTrue(res2!.ceilingDropped)
        XCTAssertEqual(engine.cameraTopRow, 5.0, accuracy: 1e-9, "Ceiling drop must NEVER push cameraTopRow downward")

        // Verify danger line still triggers when bubbles reach dangerRow + cameraTopRow
        var nearDangerLayout = layout
        for row in 18...22 {
            nearDangerLayout[HexCoord(row: row, col: 5)] = .color(.green)
        }
        let dangerStage = StageDefinition(
            id: 906,
            world: .redPandaGrove,
            stageInWorld: 6,
            name: "Tall Danger Trigger",
            shotsPerCeilingDrop: 1,
            allowSpecials: false,
            specialProbability: 0.0,
            parShots: 30,
            layout: nearDangerLayout,
            palette: [.red, .blue, .green, .yellow],
            objective: .clearAll,
            ceilingDropInterval: 1
        )
        var dangerEngine = GameEngine(customStage: dangerStage, seed: 405, initialBubble: .color(.red))
        let startCamera = dangerEngine.cameraTopRow // 22 - 9 = 13.0 (danger threshold = 28.0)
        // Stack shots directly downward on row 22 -> 23 -> ... until danger line is crossed
        var lost = false
        for _ in 0..<12 {
            let lowestCoord = dangerEngine.grid.cells.keys.max(by: { $0.row < $1.row })!
            let aimPt = dangerEngine.grid.center(for: lowestCoord)
            dangerEngine.setAimAngle(Ballistics.aimAngle(from: dangerEngine.worldLauncherOrigin, toward: aimPt)!)
            XCTAssertTrue(dangerEngine.fire())
            let (res, _) = stepUntilSettled(&dangerEngine)
            XCTAssertNotNil(res)
            XCTAssertLessThanOrEqual(dangerEngine.cameraTopRow, startCamera, "Camera must never scroll downward during miss stacking")
            if dangerEngine.status == .lost {
                lost = true
                break
            }
        }
        XCTAssertTrue(lost, "Miss-stacking and ceiling drops on a tall stage must trigger danger-line loss")
        XCTAssertTrue(dangerEngine.hasReachedDangerLine)
    }

    func testVisibleColorsPrioritizesViewportColorsOverHiddenUpperRows() {
        var layout: [HexCoord: BubbleKind] = [:]
        // Off-screen upper rows (0...4): purple & orange only
        for row in 0...4 {
            layout[HexCoord(row: row, col: 0)] = .color(.purple)
            layout[HexCoord(row: row, col: 1)] = .color(.orange)
        }
        // Bridge + visible lower rows (5...17): red & blue only
        for row in 5...17 {
            layout[HexCoord(row: row, col: 0)] = .color(.red)
            layout[HexCoord(row: row, col: 1)] = .color(.blue)
        }
        let stage = StageDefinition(
            id: 907,
            world: .songbirdCanopy,
            stageInWorld: 7,
            name: "Visible Color Pool",
            shotsPerCeilingDrop: 12,
            allowSpecials: false,
            specialProbability: 0.0,
            parShots: 30,
            layout: layout,
            palette: [.red, .blue, .purple, .orange],
            objective: .clearAll
        )
        var engine = GameEngine(customStage: stage, seed: 606)
        XCTAssertEqual(engine.cameraTopRow, 8.0, accuracy: 1e-9)
        XCTAssertEqual(engine.grid.visibleColors(cameraTopRow: engine.cameraTopRow), [.red, .blue])

        let allowedVisible: Set<BubbleKind> = [.color(.red), .color(.blue)]
        XCTAssertTrue(allowedVisible.contains(engine.currentBubble))
        XCTAssertTrue(allowedVisible.contains(engine.nextBubble))
        XCTAssertTrue(allowedVisible.contains(engine.upcomingBubble!))

        // Fire a few non-popping shots on the right wall; launcher colors must stay in visible [.red, .blue]
        for _ in 0..<4 {
            let aim = Point2D(x: HexGrid.boardWidth - HexGrid.bubbleRadius, y: engine.visibleCeilingStopY)
            engine.setAimAngle(Ballistics.aimAngle(from: engine.worldLauncherOrigin, toward: aim)!)
            XCTAssertTrue(engine.fire())
            _ = stepUntilSettled(&engine)
            XCTAssertTrue(allowedVisible.contains(engine.currentBubble))
            XCTAssertTrue(allowedVisible.contains(engine.nextBubble))
        }
    }

    func testVisibleTopEdgeAimVsPhysicsParityWithCameraAndCeilingDropOffset() {
        // Tall stage with open center corridor from bottom up to real row 0 (anchored on left edge)
        var layout: [HexCoord: BubbleKind] = [:]
        for row in 0...17 {
            layout[HexCoord(row: row, col: 0)] = .color(.green)
        }
        let stage = StageDefinition(
            id: 908,
            world: .sunlitCatLoft,
            stageInWorld: 8,
            name: "Visible Top Edge Parity",
            shotsPerCeilingDrop: 2,
            allowSpecials: false,
            specialProbability: 0.0,
            parShots: 30,
            layout: layout,
            palette: [.red, .green],
            objective: .clearAll,
            ceilingDropInterval: 2
        )

        var engine = GameEngine(customStage: stage, seed: 707, initialBubble: .color(.red))
        XCTAssertGreaterThan(engine.cameraTopRow, 0.0)

        // Shot 1 (ceilingDropOffset == 0): aim straight up through open corridor -> anchors to real ceiling (row 0), zero floating bubbles
        engine.setAimAngle(.pi * 0.5)
        let guide1 = engine.aimGuide()
        XCTAssertNotNil(guide1.predictedSnapCoord)
        XCTAssertEqual(guide1.predictedSnapCoord?.row, 0, "Open-corridor shot must travel to real ceiling row 0")
        XCTAssertTrue(engine.fire())
        let (res1, _) = stepUntilSettled(&engine)
        XCTAssertNotNil(res1)
        XCTAssertTrue(res1!.didSnap)
        XCTAssertEqual(res1!.snappedCoord, guide1.predictedSnapCoord)
        XCTAssertTrue(engine.grid.floatingCoords().isEmpty, "Open-corridor shot must never leave floating bubbles")
        let snap1Center = engine.grid.center(for: res1!.snappedCoord)
        XCTAssertLessThanOrEqual(
            abs(snap1Center.x - HexGrid.launcherOrigin.x),
            HexGrid.bubbleDiameter,
            "Open-corridor ceiling snap must stay near the aim line instead of teleporting horizontally"
        )

        // Shot 2 (triggers ceilingDropOffset == 1): verify parity at slightly angled shot too
        engine.setAimAngle(84.0 * .pi / 180.0)
        let guide2 = engine.aimGuide()
        XCTAssertNotNil(guide2.predictedSnapCoord)
        XCTAssertTrue(engine.fire())
        let (res2, _) = stepUntilSettled(&engine)
        XCTAssertNotNil(res2)
        XCTAssertTrue(res2!.ceilingDropped)
        XCTAssertEqual(engine.grid.ceilingDropOffset, 1)
        XCTAssertEqual(res2!.snappedCoord, guide2.predictedSnapCoord)
        XCTAssertTrue(engine.grid.floatingCoords().isEmpty)

        // Shot 3 (now with ceilingDropOffset == 1 and cameraTopRow > 0): aim up into open corridor
        engine.setAimAngle(95.0 * .pi / 180.0)
        let guide3 = engine.aimGuide()
        XCTAssertNotNil(guide3.predictedSnapCoord)
        XCTAssertTrue(engine.fire())
        let (res3, _) = stepUntilSettled(&engine)
        XCTAssertNotNil(res3)
        XCTAssertTrue(res3!.didSnap)
        XCTAssertEqual(res3!.snappedCoord, guide3.predictedSnapCoord)
        XCTAssertTrue(engine.grid.floatingCoords().isEmpty)
    }

    func testSavedRunSnapshotRoundTripsBoosterAndCameraTopRowAndValidatesBounds() throws {
        var engine = GameEngine(stageId: 5, seed: 808, superBeamAvailable: true)
        engine.debugSetComboCharge(GameEngine.beamChargeThreshold)
        XCTAssertTrue(engine.equipSuperBeam())
        // Fire 1 regular shot after cancelling, then re-equip so shotsFired >= 1
        XCTAssertTrue(engine.cancelBooster())
        engine.setAimAngle(90.0 * .pi / 180.0)
        XCTAssertTrue(engine.fire())
        _ = stepUntilSettled(&engine)
        XCTAssertTrue(engine.equipSuperBeam())

        let snapshot = try XCTUnwrap(engine.makeSnapshot())
        XCTAssertTrue(snapshot.superBeamAvailable)
        XCTAssertEqual(snapshot.equippedBooster, .superBeam)
        XCTAssertGreaterThan(snapshot.cameraTopRow, 0.0)

        let decoded = try XCTUnwrap(SavedRunSnapshot.decode(from: snapshot.encode()))
        XCTAssertEqual(decoded, snapshot)

        // Corrupt negative cameraTopRow must be rejected on decode
        let dict = try JSONSerialization.jsonObject(with: snapshot.encode()) as! [String: Any]
        var negCamDict = dict
        negCamDict["cameraTopRow"] = -1.5
        let negCamData = try JSONSerialization.data(withJSONObject: negCamDict)
        XCTAssertNil(SavedRunSnapshot.decode(from: negCamData))
    }

    func testOpenCorridorVisibleTopEdgeSnapDoesNotTeleportOnRealCatalogStages() {
        // Stage 7 ("Pine Trail") has cameraTopRow == 9.0 with empty center columns 2...8
        var engine = GameEngine(stageId: 7, seed: 777)
        XCTAssertEqual(engine.cameraTopRow, 9.0, accuracy: 1e-9)
        engine.setAimAngle(.pi * 0.5)
        let guide = engine.aimGuide()
        let predicted = try! XCTUnwrap(guide.predictedSnapCoord)
        let predictedCenter = engine.grid.center(for: predicted)
        XCTAssertLessThanOrEqual(
            abs(predictedCenter.x - HexGrid.launcherOrigin.x),
            HexGrid.bubbleDiameter,
            "Stage 7 straight-up shot must not teleport sideways onto a wall pillar"
        )
        XCTAssertTrue(engine.fire())
        let (res, _) = stepUntilSettled(&engine)
        XCTAssertEqual(res?.snappedCoord, predicted)
        XCTAssertTrue(engine.grid.floatingCoords().isEmpty, "Stage 7 open-corridor shot must stay ceiling-anchored")
    }

    func testOpenCorridorShotsOnTallStagesNeverLeaveFloatingBubblesOrAllowFreeAvalanche() {
        // Stage 2 (Mossy Fork) and Stage 7 (Pine Trail) have open center corridors below cameraTopRow
        for stageId in [2, 7] {
            var engine = GameEngine(stageId: stageId, seed: 4242)
            engine.setAimAngle(.pi * 0.5)
            let guide = engine.aimGuide()
            let predicted = try! XCTUnwrap(guide.predictedSnapCoord)
            XCTAssertTrue(engine.fire())
            let (res, _) = stepUntilSettled(&engine)
            XCTAssertNotNil(res)
            XCTAssertEqual(res?.snappedCoord, predicted)
            XCTAssertTrue(
                engine.grid.floatingCoords().isEmpty,
                "Stage \(stageId) open-corridor shot left unanchored bubbles: \(engine.grid.floatingCoords())"
            )
        }

        // Exploit regression: stack 3 non-matching shots straight up an open center corridor,
        // then pop an unrelated 3-match on the left side -> zero center bubbles may drop.
        var layout: [HexCoord: BubbleKind] = [:]
        for row in 0...17 {
            layout[HexCoord(row: row, col: 0)] = .color(.green)
            layout[HexCoord(row: row, col: 1)] = .color(.green)
            layout[HexCoord(row: row, col: 9)] = .color(.yellow)
        }
        // Bottom-left triggerable blue pair at odd row (17, 1) and (17, 2), anchored to green (16, 1)
        layout[HexCoord(row: 17, col: 1)] = .color(.blue)
        layout[HexCoord(row: 17, col: 2)] = .color(.blue)
        let stage = StageDefinition(
            id: 909,
            world: .redPandaGrove,
            stageInWorld: 9,
            name: "No Free Corridor Avalanche",
            shotsPerCeilingDrop: 20,
            allowSpecials: false,
            specialProbability: 0.0,
            parShots: 30,
            layout: layout,
            palette: [.red, .purple, .orange, .blue, .green, .yellow],
            objective: .clearAll
        )
        let nonMatchingColors: [BubbleColor] = [.red, .purple, .orange]
        var engine = GameEngine(customStage: stage, seed: 818, initialBubble: .color(.red))
        for i in 0..<3 {
            let stepStage = StageDefinition(
                id: 909,
                world: .redPandaGrove,
                stageInWorld: 9,
                name: "No Free Corridor Avalanche",
                shotsPerCeilingDrop: 20,
                allowSpecials: false,
                specialProbability: 0.0,
                parShots: 30,
                layout: engine.grid.cells,
                palette: [.red, .purple, .orange, .blue, .green, .yellow],
                objective: .clearAll
            )
            var stepEngine = GameEngine(customStage: stepStage, seed: UInt64(900 + i), initialBubble: .color(nonMatchingColors[i]))
            stepEngine.setAimAngle(.pi * 0.5)
            XCTAssertTrue(stepEngine.fire())
            let (res, _) = stepUntilSettled(&stepEngine)
            XCTAssertNotNil(res)
            XCTAssertTrue(stepEngine.grid.floatingCoords().isEmpty, "Shot \(i + 1) left floating center bubbles")
            engine = stepEngine
        }

        // Now pop the unrelated blue pair on the left side
        let popStage = StageDefinition(
            id: 909,
            world: .redPandaGrove,
            stageInWorld: 9,
            name: "No Free Corridor Avalanche",
            shotsPerCeilingDrop: 20,
            allowSpecials: false,
            specialProbability: 0.0,
            parShots: 30,
            layout: engine.grid.cells,
            palette: [.red, .purple, .orange, .blue, .green, .yellow],
            objective: .clearAll
        )
        var popEngine = GameEngine(customStage: popStage, seed: 950, initialBubble: .color(.blue))
        let blueTarget = popEngine.grid.center(for: HexCoord(row: 17, col: 1))
        popEngine.setAimAngle(Ballistics.aimAngle(from: popEngine.worldLauncherOrigin, toward: blueTarget)!)
        XCTAssertTrue(popEngine.fire())
        let (popRes, _) = stepUntilSettled(&popEngine)
        XCTAssertNotNil(popRes)
        XCTAssertGreaterThanOrEqual(popRes!.popped.count, 3)
        XCTAssertEqual(popRes!.dropped.count, 0, "Popping an unrelated side cluster must not detach ceiling-anchored center bubbles")
    }

    func testSavedRunSnapshotRejectsCorruptBoosterAndCameraStates() throws {
        var engine = GameEngine(stageId: 2, seed: 809, superBeamAvailable: true)
        engine.setAimAngle(90.0 * .pi / 180.0)
        XCTAssertTrue(engine.fire())
        _ = stepUntilSettled(&engine)
        let baseData = try XCTUnwrap(engine.makeSnapshot()).encode()
        let baseDict = try JSONSerialization.jsonObject(with: baseData) as! [String: Any]

        // 1. Out-of-bounds cameraTopRow (e.g., 1000.0) must reject
        var hugeCam = baseDict
        hugeCam["cameraTopRow"] = 1000.0
        XCTAssertNil(SavedRunSnapshot.decode(from: try JSONSerialization.data(withJSONObject: hugeCam)))

        // 2. Fractional cameraTopRow must reject
        var fracCam = baseDict
        fracCam["cameraTopRow"] = 5.7
        XCTAssertNil(SavedRunSnapshot.decode(from: try JSONSerialization.data(withJSONObject: fracCam)))

        // 3. Armed free (non-inventory) .beam without full charge must reject
        var freeBeam = baseDict
        freeBeam["comboCharge"] = 0
        freeBeam["popStreakCharge"] = 0
        freeBeam["freeBeamReady"] = false
        freeBeam["equippedBoosterFromInventory"] = false
        freeBeam["equippedBooster"] = "beam"
        XCTAssertNil(SavedRunSnapshot.decode(from: try JSONSerialization.data(withJSONObject: freeBeam)))

        // 3b. Armed inventory-funded .beam with 0 charge MUST decode cleanly (reconciled on resume)
        var invBeam = freeBeam
        invBeam["equippedBoosterFromInventory"] = true
        XCTAssertNotNil(SavedRunSnapshot.decode(from: try JSONSerialization.data(withJSONObject: invBeam)))

        // 4. Armed .superBeam when superBeamAvailable == false must reject
        var freeSuper = baseDict
        freeSuper["superBeamAvailable"] = false
        freeSuper["equippedBooster"] = "superBeam"
        XCTAssertNil(SavedRunSnapshot.decode(from: try JSONSerialization.data(withJSONObject: freeSuper)))

        // 5. Unbounded comboCharge > threshold must reject
        var overflowCharge = baseDict
        overflowCharge["comboCharge"] = 9999
        XCTAssertNil(SavedRunSnapshot.decode(from: try JSONSerialization.data(withJSONObject: overflowCharge)))

        // 6. RescueLanterns snapshot referencing a missing grid cell must reject
        var staleLantern = baseDict
        staleLantern["remainingLanternCoords"] = [["row": 12, "col": 5]]
        XCTAssertNil(SavedRunSnapshot.decode(from: try JSONSerialization.data(withJSONObject: staleLantern)))
    }

    func testBeamFireSnapshotsAimAngleAgainstPostFireDrift() {
        var engine = GameEngine(stageId: 1, seed: 303)
        engine.debugSetComboCharge(GameEngine.beamChargeThreshold)
        XCTAssertTrue(engine.equipBeam())
        let committedAngle = 90.0 * .pi / 180.0
        engine.setAimAngle(committedAngle)
        let previewHits = engine.aimGuide().predictedBeamCoords
        XCTAssertFalse(previewHits.isEmpty)

        XCTAssertTrue(engine.fire())
        // Simulate stray pointer/keyboard drift arriving before the next step(dt:)
        engine.setAimAngle(35.0 * .pi / 180.0)
        let (res, _) = stepUntilSettled(&engine)
        let resolved = try! XCTUnwrap(res)
        XCTAssertEqual(Set(resolved.popped.map(\.coord)), previewHits, "Beam must fire along the angle snapshotted at fire(), not post-fire drift")
    }

    func testBeamSnapCoordIsValidOnOddMinVisibleSnapRowRightWallShot() {
        // Stage 7 starts at cameraTopRow == 9.0 (odd row -> 10 cols, valid col indices 0...9)
        var engine = GameEngine(stageId: 7, seed: 404)
        XCTAssertEqual(engine.minVisibleSnapRow, 9)
        engine.debugSetComboCharge(GameEngine.beamChargeThreshold)
        XCTAssertTrue(engine.equipBeam())
        engine.setAimAngle(20.0 * .pi / 180.0)
        XCTAssertTrue(engine.fire())
        let (res, _) = stepUntilSettled(&engine)
        let resolved = try! XCTUnwrap(res)
        XCTAssertTrue(engine.grid.isValidCoord(resolved.snappedCoord), "Beam snapCoord \(resolved.snappedCoord) must stay valid for odd row parity")
    }

    func testDailyClockRollbackDoesNotDoubleCountStageWinStreakAndStageRecordsFilterBounds() throws {
        var progress = PlayerProgress()
        progress.recordDailyWin(dateKey: "2026-12-05", score: 1000)
        XCTAssertEqual(progress.stageWinStreak, 1)
        progress.recordDailyWin(dateKey: "2026-12-06", score: 1200)
        XCTAssertEqual(progress.stageWinStreak, 2)
        // Clock rollback replay of already-completed 2026-12-05 must NOT increment stageWinStreak again
        progress.recordDailyWin(dateKey: "2026-12-05", score: 1500)
        XCTAssertEqual(progress.stageWinStreak, 2)

        // Non-positive stageRecords keys must be ignored on decode while infinite stages (>= 1) are preserved
        let corruptJSON = Data("""
        {"highestUnlockedStage":5,"stageRecords":{"-1":{"bestScore":999,"stars":3},"0":{"bestScore":999,"stars":3},"1":{"bestScore":500,"stars":2},"99":{"bestScore":999,"stars":3}}}
        """.utf8)
        let decoded = PlayerProgress.decode(from: corruptJSON)
        XCTAssertEqual(Set(decoded.stageRecords.keys), [1, 99])
        XCTAssertEqual(decoded.totalStars, 5)
    }

    func testSuperBeamDoesNotRechargePartialBeamMeterAndBoostersRejectDuringFlight() {
        var engine = GameEngine(stageId: 1, seed: 515, superBeamAvailable: true)
        // Set partial charge (well below 7) so a recharge bug cannot hide behind clamp(7)
        engine.debugSetComboCharge(3)
        XCTAssertTrue(engine.equipSuperBeam())
        engine.setAimAngle(.pi * 0.5)
        XCTAssertTrue(engine.fire())
        // During .firing, all booster controls must be rejected
        XCTAssertFalse(engine.equipBeam())
        XCTAssertFalse(engine.equipSuperBeam())
        XCTAssertFalse(engine.cancelBooster())
        let (res, _) = stepUntilSettled(&engine)
        XCTAssertNotNil(res)
        XCTAssertFalse(res!.popped.isEmpty)
        XCTAssertEqual(engine.comboCharge, 3, "Super Beam pops/drops must not add to a partial Column Beam charge")
    }

    func testNearestEmptyCoordSupports25RowTallStage() {
        var grid = HexGrid(parityOffset: 0)
        // Fill rows 0...29 cleanly on col 5
        for row in 0...29 {
            grid.set(.color(.blue), at: HexCoord(row: row, col: 5))
        }
        let impact = Point2D(x: 11.0, y: 30.0 * HexGrid.rowHeight + HexGrid.bubbleRadius)
        let coord = grid.nearestEmptyCoord(to: impact, minRow: 15)
        XCTAssertEqual(coord?.row, 30, "nearestEmptyCoord must not artificially cap maxRow at 29 on 25+ row stages")
    }

    func testEngineSnapSupports25RowTallStage() {
        var layout: [HexCoord: BubbleKind] = [:]
        // Vertical column across rows 0...29 on col 5 (alternating colors so shot settles instead of popping).
        for row in 0...29 {
            layout[HexCoord(row: row, col: 5)] = .color(row.isMultiple(of: 2) ? .blue : .green)
        }
        let tallStage = StageDefinition(
            id: 910,
            world: .redPandaGrove,
            stageInWorld: 10,
            name: "Tall Snap Regression",
            shotsPerCeilingDrop: 20,
            allowSpecials: false,
            specialProbability: 0.0,
            parShots: 30,
            layout: layout,
            palette: [.red, .blue, .green, .yellow, .purple, .orange],
            objective: .clearAll
        )
        var engine = GameEngine(customStage: tallStage, seed: 960, initialBubble: .color(.yellow))
        engine.setAimAngle(.pi * 0.5)
        let guide = engine.aimGuide()
        XCTAssertEqual(guide.predictedSnapCoord?.row, 30, "Aim guide must snap cleanly at row 30 on a 30-row stack")
        XCTAssertTrue(engine.fire())
        let (res, _) = stepUntilSettled(&engine)
        let resolved = try! XCTUnwrap(res)
        XCTAssertEqual(resolved.snappedCoord.row, 30, "Engine must snap cleanly at row 30 on a 30-row stack")
    }

    func testStepFireballDoesNotBurnHiddenBubbleAboveVisibleTopEdgeAndIsRowVisible() {
        var grid = HexGrid(parityOffset: 0, ceilingDropOffset: 0)
        // Hidden row 8 directly above cameraTopRow = 9.0, plus visible row 10 below it
        let hidden = HexCoord(row: 8, col: 5)
        let visible = HexCoord(row: 10, col: 5)
        grid.set(.color(.purple), at: hidden)
        grid.set(.color(.green), at: visible)

        XCTAssertFalse(grid.isRowVisible(8, cameraTopRow: 9.0))
        XCTAssertTrue(grid.isRowVisible(9, cameraTopRow: 9.0))
        XCTAssertTrue(grid.isRowVisible(10, cameraTopRow: 9.0))

        let origin = Point2D(
            x: HexGrid.launcherOrigin.x,
            y: HexGrid.launcherOrigin.y + 9.0 * HexGrid.rowHeight
        )
        var fireball = ActiveProjectile(
            position: origin,
            velocity: Ballistics.velocity(forAngleRadians: .pi * 0.5),
            kind: .fireball
        )
        var allHits = Set<HexCoord>()
        var reached = false
        for _ in 0..<240 {
            let (hits, done) = Ballistics.stepFireball(&fireball, grid: grid, dt: 1.0 / 60.0, cameraTopRow: 9.0)
            allHits.formUnion(hits)
            if done {
                reached = true
                break
            }
        }
        XCTAssertTrue(reached)
        XCTAssertTrue(allHits.contains(visible), "Vertical Fireball must pierce visible bubble at (10, 5)")
        XCTAssertFalse(allHits.contains(hidden), "Vertical Fireball must NOT burn hidden bubble at (8, 5) above visible top edge")
    }
}
