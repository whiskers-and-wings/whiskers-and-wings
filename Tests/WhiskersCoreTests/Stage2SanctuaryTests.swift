import XCTest
@testable import WhiskersCore
import WhiskersAudioDSP

final class Stage2SanctuaryTests: XCTestCase {
    func testSanctuaryCatalogHas18DistinctAnimalsAnd54VerifiedFacts() {
        let animals = SanctuaryCatalog.animals
        XCTAssertEqual(animals.count, 18)
        XCTAssertEqual(Set(animals.map(\.id)).count, 18)
        XCTAssertEqual(Set(animals.map(\.name)).count, 18)

        for world in WorldTheme.allCases {
            let group = SanctuaryCatalog.animals(in: world)
            XCTAssertEqual(group.count, 6, "Expected 6 collectible animals in \(world.title)")
            XCTAssertTrue(group.contains(where: { $0.unlockGoal == .starter }), "Each world must have a starter companion")
        }

        let allNotes = animals.flatMap(\.facts)
        XCTAssertEqual(allNotes.count, 54, "Expected 3 joyful verified facts per animal (54 total)")
        for animal in animals {
            XCTAssertEqual(animal.facts.count, 3)
            XCTAssertFalse(animal.latinName.isEmpty)
            XCTAssertFalse(animal.habitatTag.isEmpty)
            XCTAssertFalse(animal.dietLabel.isEmpty)
            for note in animal.facts {
                XCTAssertFalse(note.title.isEmpty)
                XCTAssertGreaterThan(note.body.count, 40)
            }
        }
    }

    func testUnlockGoalsEvaluateAccuratelyAcrossAllModes() {
        var progress = PlayerProgress()
        // Starters unlocked by default
        let initialUnlocked = progress.evaluateSanctuaryUnlocks()
        XCTAssertTrue(progress.isAnimalUnlocked("rusty", unlockAll: false))
        XCTAssertTrue(progress.isAnimalUnlocked("mochi", unlockAll: false))
        XCTAssertTrue(progress.isAnimalUnlocked("pip", unlockAll: false))
        XCTAssertFalse(progress.isAnimalUnlocked("kora", unlockAll: false))
        XCTAssertFalse(progress.isAnimalUnlocked("domino", unlockAll: false))
        XCTAssertFalse(progress.isAnimalUnlocked("soot", unlockAll: false))
        XCTAssertFalse(progress.isAnimalUnlocked("zephyr", unlockAll: false))
        _ = initialUnlocked

        // Avalanche drop of 8+ unlocks Kora (Golden Snub-Nosed Monkey)
        progress.stats.maxSingleDrop = 8
        let newly1 = progress.evaluateSanctuaryUnlocks()
        XCTAssertTrue(newly1.contains("kora"))
        XCTAssertTrue(progress.isAnimalUnlocked("kora", unlockAll: false))

        // 3 bank shots in a single run unlocks Domino (Tuxedo Cat)
        progress.stats.maxBankShotsInRun = 3
        let newly2 = progress.evaluateSanctuaryUnlocks()
        XCTAssertTrue(newly2.contains("domino"))

        // Endless score >= 2000 unlocks Soot (Bombay Black Cat)
        progress.recordEndlessScore(2250, seed: 123)
        let newly3 = progress.evaluateSanctuaryUnlocks()
        XCTAssertTrue(newly3.contains("soot"))

        // 2-day Daily streak unlocks Zephyr (Common Swift)
        progress.recordDailyWin(dateKey: "2026-12-04", score: 1200)
        progress.recordDailyWin(dateKey: "2026-12-05", score: 1350)
        let newly4 = progress.evaluateSanctuaryUnlocks()
        XCTAssertTrue(newly4.contains("zephyr"))

        // Progress fraction helper works cleanly
        let bramble = SanctuaryCatalog.animal(id: "bramble")!
        let brambleProg = bramble.unlockGoal.progress(for: progress)
        XCTAssertEqual(brambleProg.current, 0)
        XCTAssertEqual(brambleProg.target, 5)
    }

    func testCompanionTraitsModifyEngineDeterministicallyAndDisableCleanly() {
        // 1. Classic mode (nil trait) has standard thresholds
        let classic = GameEngine(stageId: 1, seed: 77, companionTrait: nil)
        XCTAssertEqual(classic.beamChargeThreshold, GameEngine.beamChargeThreshold)
        XCTAssertEqual(classic.shotsUntilCeilingDrop, StageCatalog.stage(id: 1)!.shotsPerCeilingDrop)

        // 2. extraCeilingShot gives +1 extra shot on the initial ceiling countdown
        let rustyEngine = GameEngine(stageId: 1, seed: 77, companionTrait: .extraCeilingShot)
        XCTAssertEqual(rustyEngine.shotsUntilCeilingDrop, StageCatalog.stage(id: 1)!.shotsPerCeilingDrop + 1)

        // 3. fasterFireball lowers beam charge threshold from 18 to 14
        var pipEngine = GameEngine(stageId: 1, seed: 77, companionTrait: .fasterFireball)
        XCTAssertEqual(pipEngine.beamChargeThreshold, 14)
        pipEngine.debugSetComboCharge(13)
        XCTAssertFalse(pipEngine.beamReady)
        pipEngine.debugSetComboCharge(14)
        XCTAssertTrue(pipEngine.beamReady)

        // 4. upcomingBubble is deterministically populated and advances into nextBubble
        var peekEngine = GameEngine(stageId: 1, seed: 77, companionTrait: .doublePeek)
        let initialUpcoming = peekEngine.upcomingBubble
        XCTAssertNotNil(initialUpcoming)
        peekEngine.setAimAngle(.pi * 0.5)
        XCTAssertTrue(peekEngine.fire())
        for _ in 0..<240 {
            if peekEngine.step(dt: 1.0 / 60.0) != nil { break }
        }
        if peekEngine.status == .ready {
            XCTAssertEqual(peekEngine.nextBubble, initialUpcoming, "upcomingBubble must shift cleanly into nextBubble")
        }
    }

    func testProgressAndPreferencesMigrateCompanionFieldsCleanly() {
        let legacyProgress = Data("""
        {
          "highestUnlockedStage": 3,
          "stageRecords": {},
          "endlessHighScore": 0,
          "lastEndlessSeed": 1,
          "dailyBestScores": {},
          "dailyStreak": 0,
          "unlockedDailyFactIds": []
        }
        """.utf8)
        let decoded = PlayerProgress.decode(from: legacyProgress)
        XCTAssertTrue(decoded.unlockedAnimalIds.contains("rusty"))
        XCTAssertTrue(decoded.unlockedAnimalIds.contains("mochi"))
        XCTAssertTrue(decoded.unlockedAnimalIds.contains("pip"))
        XCTAssertNil(decoded.selectedCompanionId)

        let legacyPrefs = Data("""
        { "soundEnabled": true, "ambientEnabled": false, "hapticsEnabled": true, "colorblindMode": "subtle", "unlockAllStages": false }
        """.utf8)
        let decodedPrefs = GamePreferences.decode(from: legacyPrefs)
        XCTAssertTrue(decodedPrefs.companionPerksEnabled)
    }

    func testProceduralAnimalCallAudioIsFiniteAndBoundedForAllWorlds() {
        for worldIdx: Int32 in 0...2 {
            let dsp = bubble_audio_create(48_000, 314)!
            defer { bubble_audio_destroy(dsp) }
            XCTAssertTrue(bubble_audio_enqueue(dsp, BUBBLE_SFX_ANIMAL_CALL, worldIdx, 2))
            let frames = 28_800
            var left = [Float](repeating: 0, count: frames)
            var right = [Float](repeating: 0, count: frames)
            bubble_audio_render(dsp, &left, &right, Int32(frames))
            let peak = zip(left, right).reduce(Float(0)) { max($0, max(abs($1.0), abs($1.1))) }
            XCTAssertTrue(left.allSatisfy(\.isFinite) && right.allSatisfy(\.isFinite))
            XCTAssertGreaterThan(peak, 0.01)
            XCTAssertLessThan(peak, 0.92)
        }
    }
}
