import XCTest
@testable import WhiskersCore

final class UXPolishCoreTests: XCTestCase {
    func testTenzinIsAchievableInWorld1AndBiscuitTracksWorld2Ice() {
        let tenzin = SanctuaryCatalog.animal(id: "tenzin")!
        XCTAssertEqual(tenzin.world, .redPandaGrove)
        XCTAssertEqual(tenzin.unlockGoal, .stagesCleared(target: 5))

        let biscuit = SanctuaryCatalog.animal(id: "biscuit")!
        XCTAssertEqual(biscuit.world, .sunlitCatLoft)
        XCTAssertEqual(biscuit.unlockGoal, .totalIceCracked(target: 8))

        // Every animal's unlock goal must provide actionable guidance & destination metadata
        for animal in SanctuaryCatalog.animals {
            XCTAssertFalse(animal.unlockGoal.sourceHint.isEmpty, "Missing sourceHint for \(animal.id)")
            _ = animal.unlockGoal.destination
        }

        // Verify cross-mode destinations route accurately
        XCTAssertEqual(SanctuaryCatalog.animal(id: "soot")!.unlockGoal.destination, .endless)
        XCTAssertEqual(SanctuaryCatalog.animal(id: "zephyr")!.unlockGoal.destination, .daily)
        XCTAssertEqual(biscuit.unlockGoal.destination, .world(.sunlitCatLoft))
    }

    func testEndlessEngineRespectsRequestedWorldTheme() {
        let defaultEndless = GameEngine(endlessSeed: 99)
        XCTAssertEqual(defaultEndless.worldTheme, .redPandaGrove)

        let catEndless = GameEngine(endlessSeed: 99, world: .sunlitCatLoft)
        XCTAssertEqual(catEndless.worldTheme, .sunlitCatLoft)

        let birdEndless = GameEngine(endlessSeed: 99, world: .songbirdCanopy)
        XCTAssertEqual(birdEndless.worldTheme, .songbirdCanopy)
    }

    func testMechanicTipsIncludeBasicsAndStoneAndRoundTrip() {
        XCTAssertFalse(MechanicTip.basics.title.isEmpty)
        XCTAssertFalse(MechanicTip.basics.body.isEmpty)
        XCTAssertFalse(MechanicTip.stone.title.isEmpty)
        XCTAssertFalse(MechanicTip.stone.body.isEmpty)

        var progress = PlayerProgress()
        progress.markTipSeen(.basics)
        progress.markTipSeen(.stone)
        let decoded = PlayerProgress.decode(from: progress.encode())
        XCTAssertEqual(decoded.seenMechanicTips, [.basics, .stone])
    }

    func testSavedRunSnapshotRoundTripsDeterministicallyAndRejectsCorruptData() {
        // Fresh unshot engine should not be considered resumable
        let unshot = GameEngine(stageId: 2, seed: 42, companionTrait: .extraCeilingShot)
        XCTAssertNil(unshot.makeSnapshot())

        // Fire one shot on a Rescue Lantern stage (with Super Beam + equipped state), then snapshot and restore
        var engine = GameEngine(stageId: 2, seed: 42, companionTrait: .extraCeilingShot, superBeamAvailable: true)
        engine.setAimAngle(110.0 * .pi / 180.0)
        XCTAssertTrue(engine.fire())
        for _ in 0..<240 {
            if engine.step(dt: 1.0 / 60.0) != nil { break }
        }
        XCTAssertEqual(engine.status, .ready)
        XCTAssertEqual(engine.shotsFired, 1)
        XCTAssertTrue(engine.equipSuperBeam())
        XCTAssertGreaterThan(engine.cameraTopRow, 0.0)

        guard let snapshot = engine.makeSnapshot() else {
            XCTFail("Expected non-nil snapshot after 1 settled shot")
            return
        }
        XCTAssertTrue(snapshot.superBeamAvailable)
        XCTAssertEqual(snapshot.equippedBooster, .superBeam)
        XCTAssertEqual(snapshot.cameraTopRow, engine.cameraTopRow, accuracy: 1e-9)

        let encoded = snapshot.encode()
        guard let decoded = SavedRunSnapshot.decode(from: encoded) else {
            XCTFail("Failed to decode SavedRunSnapshot")
            return
        }
        var restored = GameEngine(snapshot: decoded)
        XCTAssertEqual(restored.makeSnapshot(), snapshot)
        XCTAssertTrue(restored.superBeamAvailable)
        XCTAssertEqual(restored.equippedBooster, .superBeam)
        XCTAssertEqual(restored.cameraTopRow, engine.cameraTopRow, accuracy: 1e-9)
        XCTAssertTrue(restored.cancelBooster())
        XCTAssertTrue(engine.cancelBooster())

        // Next shot on original and restored engines must produce bit-identical outcomes
        engine.setAimAngle(72.0 * .pi / 180.0)
        restored.setAimAngle(72.0 * .pi / 180.0)
        XCTAssertTrue(engine.fire())
        XCTAssertTrue(restored.fire())
        var resA: ShotResolution?
        var resB: ShotResolution?
        for _ in 0..<240 {
            if resA == nil { resA = engine.step(dt: 1.0 / 60.0) }
            if resB == nil { resB = restored.step(dt: 1.0 / 60.0) }
            if resA != nil && resB != nil { break }
        }
        XCTAssertEqual(resA, resB)
        XCTAssertEqual(engine, restored)

        // Endless snapshot preserves world theme too
        var endless = GameEngine(endlessSeed: 777, world: .songbirdCanopy, companionTrait: .doublePeek)
        endless.setAimAngle(85.0 * .pi / 180.0)
        XCTAssertTrue(endless.fire())
        for _ in 0..<240 {
            if endless.step(dt: 1.0 / 60.0) != nil { break }
        }
        let endlessSnap = endless.makeSnapshot()!
        let restoredEndless = GameEngine(snapshot: SavedRunSnapshot.decode(from: endlessSnap.encode())!)
        XCTAssertEqual(restoredEndless.worldTheme, .songbirdCanopy)
        XCTAssertEqual(restoredEndless.makeSnapshot(), endlessSnap)

        // Corrupt JSON safely returns nil
        XCTAssertNil(SavedRunSnapshot.decode(from: Data("corrupt{{{".utf8)))
        XCTAssertNil(SavedRunSnapshot.decode(from: nil))

        // All-zero DeterministicRNG state must be rejected so resume can never hang in nextInt()
        let zeroRngJSON = Data("""
        {"s0":0,"s1":0,"s2":0,"s3":0}
        """.utf8)
        XCTAssertNil(try? JSONDecoder().decode(DeterministicRNG.self, from: zeroRngJSON))

        // Stale Daily Challenge snapshot from a prior calendar day must be invalidated
        var daily = GameEngine(dailyDateKey: "2026-12-04")
        daily.setAimAngle(.pi * 0.5)
        XCTAssertTrue(daily.fire())
        for _ in 0..<240 {
            if daily.step(dt: 1.0 / 60.0) != nil { break }
        }
        if let dailySnap = daily.makeSnapshot() {
            let encodedDaily = dailySnap.encode()
            XCTAssertNotNil(SavedRunSnapshot.decode(from: encodedDaily, todayDateKey: "2026-12-04"))
            XCTAssertNil(SavedRunSnapshot.decode(from: encodedDaily, todayDateKey: "2026-12-06"))
        }

        // Terminal or invalid snapshots (empty board, negative score, out-of-bounds HexCoord) must reject cleanly
        let emptyBoardSnap = SavedRunSnapshot(
            mode: .puzzle(stageId: 1),
            endlessWorld: .redPandaGrove,
            companionTrait: nil,
            grid: HexGrid(parityOffset: 0, ceilingDropOffset: 0, cells: [:]),
            rng: DeterministicRNG(seed: 1),
            currentBubble: .color(.red),
            nextBubble: .color(.blue),
            upcomingBubble: .color(.green),
            aimAngleRadians: .pi * 0.5,
            score: 100,
            comboCount: 0,
            comboCharge: 0,
            shotsFired: 2,
            shotsUntilCeilingDrop: 8,
            missesUntilRowPush: 0,
            poppedCount: 3,
            droppedCount: 0,
            bankShotCount: 0,
            endlessRowsPushed: 0,
            remainingLanternCoords: []
        )
        XCTAssertNil(SavedRunSnapshot.decode(from: emptyBoardSnap.encode()))
    }

    func testSavedRunSnapshotResumabilityAndStreakAbandonmentRules() {
        let baseGrid = HexGrid(parityOffset: 0, ceilingDropOffset: 0, cells: [HexCoord(row: 0, col: 0): .color(.red)])
        func makeSnap(mode: GameMode, shotsFired: Int = 2) -> SavedRunSnapshot {
            SavedRunSnapshot(
                mode: mode,
                endlessWorld: .redPandaGrove,
                companionTrait: nil,
                grid: baseGrid,
                rng: DeterministicRNG(seed: 1),
                currentBubble: .color(.red),
                nextBubble: .color(.blue),
                upcomingBubble: .color(.green),
                aimAngleRadians: .pi * 0.5,
                score: 50,
                comboCount: 0,
                comboCharge: 0,
                shotsFired: shotsFired,
                shotsUntilCeilingDrop: 8,
                missesUntilRowPush: 0,
                poppedCount: 0,
                droppedCount: 0,
                bankShotCount: 0,
                endlessRowsPushed: 0,
                remainingLanternCoords: []
            )
        }

        let puzzleSnap = makeSnap(mode: .puzzle(stageId: 1))
        XCTAssertTrue(puzzleSnap.isResumable(todayDateKey: "2026-12-28"))
        XCTAssertTrue(puzzleSnap.abandonsWinStreak(todayDateKey: "2026-12-28"))

        let todayDailySnap = makeSnap(mode: .daily(dateKey: "2026-12-28", seed: 1))
        XCTAssertTrue(todayDailySnap.isResumable(todayDateKey: "2026-12-28"))
        XCTAssertTrue(todayDailySnap.abandonsWinStreak(todayDateKey: "2026-12-28"))

        let staleDailySnap = makeSnap(mode: .daily(dateKey: "2026-12-27", seed: 1))
        XCTAssertFalse(staleDailySnap.isResumable(todayDateKey: "2026-12-28"))
        XCTAssertFalse(staleDailySnap.abandonsWinStreak(todayDateKey: "2026-12-28"))

        let endlessSnap = makeSnap(mode: .endless(seed: 99))
        XCTAssertTrue(endlessSnap.isResumable(todayDateKey: "2026-12-28"))
        XCTAssertFalse(endlessSnap.abandonsWinStreak(todayDateKey: "2026-12-28"))
    }

    func testPinnedCompanionAndLiveDailyStreakGoalProgress() {
        var progress = PlayerProgress()
        XCTAssertFalse(progress.hasActivePinnedCompanion(unlockAll: false))

        // Pinning a locked animal while unlockAll is true stops counting as pinned once unlockAll is turned off
        progress.selectedCompanionId = "domino"
        XCTAssertTrue(progress.hasActivePinnedCompanion(unlockAll: true))
        XCTAssertFalse(progress.hasActivePinnedCompanion(unlockAll: false))

        // Unlocked animal counts as actively pinned
        progress.selectedCompanionId = "rusty"
        XCTAssertTrue(progress.hasActivePinnedCompanion(unlockAll: false))

        // Expired Daily streak shows 0/2 live progress while keeping raw progress deterministic when asOf is omitted
        var streakProgress = PlayerProgress()
        streakProgress.recordDailyWin(dateKey: "2026-12-20", score: 1500)
        let goal = UnlockGoal.dailyStreak(target: 2)
        let rawProg = goal.progress(for: streakProgress)
        XCTAssertEqual(rawProg.current, 1)
        XCTAssertEqual(rawProg.target, 2)

        let expiredProg = goal.progress(for: streakProgress, asOf: "2026-12-28")
        XCTAssertEqual(expiredProg.current, 0)
        XCTAssertEqual(expiredProg.target, 2)

        let activeProg = goal.progress(for: streakProgress, asOf: "2026-12-21")
        XCTAssertEqual(activeProg.current, 1)
        XCTAssertEqual(activeProg.target, 2)

        // Verify nextUnlockCandidate accepts asOf and does not surface Zephyr as 50% complete when streak expired
        let candidateExpired = streakProgress.nextUnlockCandidate(unlockAll: false, asOf: "2026-12-28")
        XCTAssertNotEqual(candidateExpired?.id, "zephyr")
    }
}
