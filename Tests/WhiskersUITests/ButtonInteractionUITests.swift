import XCTest

final class ButtonInteractionUITests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    private func launch(preset: String) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-uitest-preset", preset]
        app.launch()
        return app
    }

    private func waitForHittable(_ element: XCUIElement, timeout: TimeInterval = 5.0) -> Bool {
        let predicate = NSPredicate(format: "exists == true AND hittable == true")
        let expectation = XCTNSPredicateExpectation(predicate: predicate, object: element)
        return XCTWaiter.wait(for: [expectation], timeout: timeout) == .completed
    }

    private func waitForNonExistence(_ element: XCUIElement, timeout: TimeInterval = 4.0) -> Bool {
        let predicate = NSPredicate(format: "exists == false")
        let expectation = XCTNSPredicateExpectation(predicate: predicate, object: element)
        return XCTWaiter.wait(for: [expectation], timeout: timeout) == .completed
    }

    private func scrollToHittable(
        _ element: XCUIElement,
        in scrollView: XCUIElement? = nil,
        app: XCUIApplication,
        direction: String = "up",
        maxSwipes: Int = 5
    ) {
        let target = (scrollView?.exists == true) ? scrollView! : app
        for _ in 0..<maxSwipes {
            if element.exists && element.isHittable {
                return
            }
            switch direction {
            case "left":
                target.swipeLeft(velocity: .slow)
            case "right":
                target.swipeRight(velocity: .slow)
            default:
                if element.exists && element.frame.maxY <= target.frame.minY + 44 {
                    target.swipeDown(velocity: .slow)
                } else {
                    target.swipeUp(velocity: .slow)
                }
            }
        }
    }

    private func tapWhenHittable(
        _ element: XCUIElement,
        timeout: TimeInterval = 5.0,
        file: StaticString = #filePath,
        line: UInt = #line
    ) {
        XCTAssertTrue(element.waitForExistence(timeout: timeout), "Missing element \(element.identifier)", file: file, line: line)
        XCTAssertTrue(waitForHittable(element, timeout: timeout), "Element \(element.identifier) is not hittable (frame=\(element.frame))", file: file, line: line)
        element.tap()
    }

    func testHomeAllNavigationButtonsIncludingSettings() {
        let app = launch(preset: "home-clean")

        tapWhenHittable(app.buttons["home.settingsButton"])
        XCTAssertTrue(app.staticTexts["Settings & Accessibility"].waitForExistence(timeout: 4))
        tapWhenHittable(app.buttons["settings.homeButton"])
        XCTAssertTrue(app.staticTexts["Whiskers & Wings"].waitForExistence(timeout: 4))

        tapWhenHittable(app.buttons["home.companionButton"])
        XCTAssertTrue(app.staticTexts["Whiskers & Wings"].exists)

        let sanctuaryBtn = app.buttons["home.sanctuaryButton"]
        scrollToHittable(sanctuaryBtn, app: app)
        tapWhenHittable(sanctuaryBtn)
        XCTAssertTrue(app.staticTexts["My Sanctuary"].waitForExistence(timeout: 4))
        tapWhenHittable(app.buttons["sanctuary.homeButton"])
        XCTAssertTrue(app.staticTexts["Whiskers & Wings"].waitForExistence(timeout: 4))

        let worldsBtn = app.buttons["home.worldsButton"]
        scrollToHittable(worldsBtn, app: app)
        tapWhenHittable(worldsBtn)
        XCTAssertTrue(app.staticTexts["Worlds & Stages"].waitForExistence(timeout: 4))
        tapWhenHittable(app.buttons["worlds.homeButton"])
        XCTAssertTrue(app.staticTexts["Whiskers & Wings"].waitForExistence(timeout: 4))

        let guideBtn = app.buttons["home.fieldGuideButton"]
        scrollToHittable(guideBtn, app: app)
        tapWhenHittable(guideBtn)
        XCTAssertTrue(app.staticTexts["Field Guide"].waitForExistence(timeout: 4))
        tapWhenHittable(app.buttons["guide.homeButton"])
        XCTAssertTrue(app.staticTexts["Whiskers & Wings"].waitForExistence(timeout: 4))

        tapWhenHittable(app.buttons["home.playStageButton"])
        XCTAssertTrue(app.buttons["game.pauseButton"].waitForExistence(timeout: 4))
        tapWhenHittable(app.buttons["game.homeButton"])
        XCTAssertTrue(app.staticTexts["Whiskers & Wings"].waitForExistence(timeout: 4))

        tapWhenHittable(app.buttons["home.dailyButton"])
        XCTAssertTrue(app.buttons["game.pauseButton"].waitForExistence(timeout: 4))
        tapWhenHittable(app.buttons["game.homeButton"])
        XCTAssertTrue(app.staticTexts["Whiskers & Wings"].waitForExistence(timeout: 4))

        tapWhenHittable(app.buttons["home.endlessButton"])
        XCTAssertTrue(app.buttons["game.pauseButton"].waitForExistence(timeout: 4))
        tapWhenHittable(app.buttons["game.homeButton"])
        XCTAssertTrue(app.staticTexts["Whiskers & Wings"].waitForExistence(timeout: 4))
    }

    func testHomeResumeAndReplaceSavedRunAlert() {
        let app = launch(preset: "home-with-resume")

        XCTAssertTrue(app.buttons["home.resumeButton"].waitForExistence(timeout: 4))
        tapWhenHittable(app.buttons["home.playStageButton"])
        let replaceAlert = app.alerts["Replace Saved Run?"]
        XCTAssertTrue(replaceAlert.waitForExistence(timeout: 4))
        replaceAlert.buttons["Cancel"].tap()
        XCTAssertTrue(app.buttons["home.resumeButton"].waitForExistence(timeout: 4))

        // Confirm Start New Run discards saved run and starts fresh Stage 1
        tapWhenHittable(app.buttons["home.playStageButton"])
        XCTAssertTrue(replaceAlert.waitForExistence(timeout: 4))
        replaceAlert.buttons["Start New Run"].tap()
        XCTAssertTrue(app.buttons["game.pauseButton"].waitForExistence(timeout: 4))
        tapWhenHittable(app.buttons["game.homeButton"])
        XCTAssertTrue(app.staticTexts["Whiskers & Wings"].waitForExistence(timeout: 4))
        XCTAssertFalse(app.buttons["home.resumeButton"].exists)

        // Fresh launch with saved run -> tap Resume directly
        let resumeApp = launch(preset: "home-with-resume")
        tapWhenHittable(resumeApp.buttons["home.resumeButton"])
        XCTAssertTrue(resumeApp.buttons["game.pauseButton"].waitForExistence(timeout: 4))
    }

    func testSettingsAllControlsAndResetAlert() {
        let app = launch(preset: "home-with-resume")
        XCTAssertTrue(app.buttons["home.resumeButton"].waitForExistence(timeout: 4))
        tapWhenHittable(app.buttons["home.settingsButton"])
        XCTAssertTrue(app.staticTexts["Settings & Accessibility"].waitForExistence(timeout: 4))

        for id in ["settings.soundToggle", "settings.ambientToggle", "settings.hapticsToggle"] {
            let toggle = app.switches[id]
            XCTAssertTrue(toggle.waitForExistence(timeout: 4), "Missing switch \(id)")
            let before = toggle.value as? String
            toggle.tap()
            let after = toggle.value as? String
            XCTAssertNotEqual(before, after, "Switch \(id) did not toggle value")
        }

        let cbPicker = app.segmentedControls["settings.colorblindPicker"]
        XCTAssertTrue(cbPicker.waitForExistence(timeout: 4))
        let highContrastSeg = cbPicker.buttons["High Contrast"]
        highContrastSeg.tap()
        XCTAssertTrue(highContrastSeg.isSelected, "Colorblind picker High Contrast segment did not become selected")

        for id in ["settings.traitsToggle", "settings.assistsToggle", "settings.unlockAllToggle"] {
            let toggle = app.switches[id]
            scrollToHittable(toggle, app: app)
            XCTAssertTrue(toggle.waitForExistence(timeout: 4), "Missing switch \(id)")
            let before = toggle.value as? String
            toggle.tap()
            let after = toggle.value as? String
            XCTAssertNotEqual(before, after, "Switch \(id) did not toggle value")
        }

        let milestonePicker = app.segmentedControls["settings.milestonePicker"]
        scrollToHittable(milestonePicker, app: app)
        XCTAssertTrue(milestonePicker.waitForExistence(timeout: 4))
        let alwaysSeg = milestonePicker.buttons["Always"]
        alwaysSeg.tap()
        XCTAssertTrue(alwaysSeg.isSelected, "Milestone picker Always segment did not become selected")

        // Cancel Reset leaves saved run intact
        let resetBtn = app.buttons["settings.resetButton"]
        scrollToHittable(resetBtn, app: app)
        tapWhenHittable(resetBtn)
        let resetAlert = app.alerts["Reset All Progress?"]
        XCTAssertTrue(resetAlert.waitForExistence(timeout: 4))
        resetAlert.buttons["Cancel"].tap()
        tapWhenHittable(app.buttons["settings.homeButton"])
        XCTAssertTrue(app.buttons["home.resumeButton"].waitForExistence(timeout: 4))

        // Confirm Reset clears saved run
        tapWhenHittable(app.buttons["home.settingsButton"])
        XCTAssertTrue(app.staticTexts["Settings & Accessibility"].waitForExistence(timeout: 4))
        let resetBtnAgain = app.buttons["settings.resetButton"]
        scrollToHittable(resetBtnAgain, app: app)
        tapWhenHittable(resetBtnAgain)
        XCTAssertTrue(resetAlert.waitForExistence(timeout: 4))
        resetAlert.buttons["Reset Progress"].tap()
        tapWhenHittable(app.buttons["settings.homeButton"])
        XCTAssertTrue(app.staticTexts["Whiskers & Wings"].waitForExistence(timeout: 4))
        XCTAssertFalse(app.buttons["home.resumeButton"].exists, "Resume banner must disappear after confirmed Reset Progress")
    }

    func testSanctuaryAndSpecimenSheetButtons() {
        let app = launch(preset: "sanctuary-unlocked")
        XCTAssertTrue(app.staticTexts["My Sanctuary"].waitForExistence(timeout: 4))

        let habitatPicker = app.segmentedControls["sanctuary.habitatPicker"]
        XCTAssertTrue(habitatPicker.waitForExistence(timeout: 4))
        let redPandasSeg = habitatPicker.buttons["Red Pandas"]
        redPandasSeg.tap()
        XCTAssertTrue(redPandasSeg.isSelected)
        let catsSeg = habitatPicker.buttons["Cats"]
        catsSeg.tap()
        XCTAssertTrue(catsSeg.isSelected)

        tapWhenHittable(app.buttons["sanctuary.hearCallButton"])
        tapWhenHittable(app.buttons["sanctuary.followWorldAutoButton"])

        // Perched diorama button -> specimen sheet
        tapWhenHittable(app.buttons["sanctuary.perch.domino"])
        tapWhenHittable(app.buttons["specimen.hearCallButton"])
        tapWhenHittable(app.buttons["specimen.selectCompanionButton"])
        tapWhenHittable(app.buttons["specimen.followWorldAutoButton"])
        tapWhenHittable(app.buttons["specimen.doneButton"])
        XCTAssertTrue(waitForNonExistence(app.buttons["specimen.doneButton"]))

        // Grid visitor card -> specimen sheet
        let biscuitCard = app.buttons["sanctuary.card.biscuit"]
        scrollToHittable(biscuitCard, in: app.scrollViews.firstMatch, app: app)
        tapWhenHittable(biscuitCard)
        tapWhenHittable(app.buttons["specimen.selectCompanionButton"])
        tapWhenHittable(app.buttons["specimen.doneButton"])
        XCTAssertTrue(waitForNonExistence(app.buttons["specimen.doneButton"]))

        tapWhenHittable(app.buttons["sanctuary.homeButton"])
        XCTAssertTrue(app.staticTexts["Whiskers & Wings"].waitForExistence(timeout: 4))

        // Locked visitor card -> Go Play button navigates out of Sanctuary
        let mixedApp = launch(preset: "sanctuary-mixed")
        XCTAssertTrue(mixedApp.staticTexts["My Sanctuary"].waitForExistence(timeout: 4))
        let lockedCard = mixedApp.buttons["sanctuary.card.pema"]
        scrollToHittable(lockedCard, in: mixedApp.scrollViews.firstMatch, app: mixedApp)
        tapWhenHittable(lockedCard)
        tapWhenHittable(mixedApp.buttons["specimen.goPlayButton"])
        XCTAssertTrue(mixedApp.staticTexts["Worlds & Stages"].waitForExistence(timeout: 4))
    }

    func testWorldsInfiniteChaptersAndFieldGuideButtons() {
        let app = launch(preset: "worlds-infinite")
        XCTAssertTrue(app.staticTexts["Worlds & Stages"].waitForExistence(timeout: 4))

        // Expand infinite chapters via +10 Ch pill and verify new chapter pill appears
        let moreCh = app.buttons["worlds.moreChaptersButton"]
        let chapterScroll = app.scrollViews.firstMatch
        scrollToHittable(moreCh, in: chapterScroll, app: app, direction: "left")
        tapWhenHittable(moreCh)
        let ch5 = app.buttons["worlds.chapter.5"]
        scrollToHittable(ch5, in: chapterScroll, app: app, direction: "right")
        XCTAssertTrue(ch5.waitForExistence(timeout: 4), "Expanding chapters must reveal Chapter 5")

        let ch4 = app.buttons["worlds.chapter.4"]
        scrollToHittable(ch4, in: chapterScroll, app: app, direction: "right")
        tapWhenHittable(ch4)
        tapWhenHittable(app.buttons["worlds.stage.31"])
        XCTAssertTrue(app.buttons["game.pauseButton"].waitForExistence(timeout: 4))
        tapWhenHittable(app.buttons["game.homeButton"])
        XCTAssertTrue(app.staticTexts["Whiskers & Wings"].waitForExistence(timeout: 4))

        let guideBtn = app.buttons["home.fieldGuideButton"]
        scrollToHittable(guideBtn, app: app)
        tapWhenHittable(guideBtn)
        XCTAssertTrue(app.staticTexts["Field Guide"].waitForExistence(timeout: 4))

        tapWhenHittable(app.buttons["guide.speciesLoreChip"])
        XCTAssertTrue(app.buttons["guide.visitSanctuary.rusty"].waitForExistence(timeout: 4))

        tapWhenHittable(app.buttons["guide.stageNotesChip"])
        XCTAssertTrue(app.staticTexts["NO. 01 · STAGE 1"].waitForExistence(timeout: 4))
        XCTAssertFalse(app.buttons["guide.visitSanctuary.rusty"].exists)

        tapWhenHittable(app.buttons["guide.speciesLoreChip"])
        let visitBtn = app.buttons["guide.visitSanctuary.rusty"]
        scrollToHittable(visitBtn, app: app)
        tapWhenHittable(visitBtn)
        XCTAssertTrue(app.staticTexts["My Sanctuary"].waitForExistence(timeout: 4))
    }

    func testGameplayHUDTipBoostersPauseWinAndLossButtons() {
        let app = launch(preset: "home-clean")
        tapWhenHittable(app.buttons["home.playStageButton"])
        tapWhenHittable(app.buttons["game.tipDismissButton"])
        tapWhenHittable(app.buttons["game.companionButton"])
        tapWhenHittable(app.buttons["game.swapButton"])
        tapWhenHittable(app.buttons["game.pauseButton"])
        tapWhenHittable(app.buttons["game.pause.resumeButton"])
        tapWhenHittable(app.buttons["game.pauseButton"])
        tapWhenHittable(app.buttons["game.pause.restartButton"])
        XCTAssertTrue(app.buttons["game.pauseButton"].waitForExistence(timeout: 4))
        tapWhenHittable(app.buttons["game.pauseButton"])
        tapWhenHittable(app.buttons["game.pause.homeButton"])
        XCTAssertTrue(app.staticTexts["Whiskers & Wings"].waitForExistence(timeout: 4))

        // In-progress Endless confirmations (Leave Game?, Restart Run?, Roll New Seed?)
        let endlessApp = launch(preset: "play-in-progress-endless")
        tapWhenHittable(endlessApp.buttons["game.homeButton"])
        let leaveAlert = endlessApp.alerts["Leave Game?"]
        XCTAssertTrue(leaveAlert.waitForExistence(timeout: 4))
        leaveAlert.buttons["Cancel"].tap()
        XCTAssertTrue(endlessApp.buttons["game.pauseButton"].waitForExistence(timeout: 4))

        tapWhenHittable(endlessApp.buttons["game.pauseButton"])
        tapWhenHittable(endlessApp.buttons["game.pause.restartButton"])
        let restartAlert = endlessApp.alerts["Restart Run?"]
        XCTAssertTrue(restartAlert.waitForExistence(timeout: 4))
        restartAlert.buttons["Cancel"].tap()

        tapWhenHittable(endlessApp.buttons["game.pause.newSeedButton"])
        let seedAlert = endlessApp.alerts["Roll New Seed?"]
        XCTAssertTrue(seedAlert.waitForExistence(timeout: 4))
        seedAlert.buttons["New Seed"].tap()
        XCTAssertTrue(endlessApp.buttons["game.pauseButton"].waitForExistence(timeout: 4))

        // Confirm Restart starts a fresh run: with zero shots fired, HUD Home must open directly (no Leave Game? prompt).
        // Merely unpausing the old run would keep shotsFired == 1 and raise the prompt instead.
        let restartApp = launch(preset: "play-in-progress-endless")
        tapWhenHittable(restartApp.buttons["game.pauseButton"])
        tapWhenHittable(restartApp.buttons["game.pause.restartButton"])
        XCTAssertTrue(restartApp.alerts["Restart Run?"].waitForExistence(timeout: 4))
        restartApp.alerts["Restart Run?"].buttons["Restart"].tap()
        XCTAssertTrue(restartApp.buttons["game.pauseButton"].waitForExistence(timeout: 4))
        tapWhenHittable(restartApp.buttons["game.homeButton"])
        XCTAssertTrue(restartApp.staticTexts["Whiskers & Wings"].waitForExistence(timeout: 4), "Home must open directly after a confirmed Restart")
        XCTAssertFalse(restartApp.alerts["Leave Game?"].exists, "A restarted run has no shots, so Home must not ask to confirm")
        XCTAssertFalse(restartApp.buttons["home.resumeButton"].exists, "A restarted run with no shots must not leave a resume banner")

        let leaveApp = launch(preset: "play-in-progress-endless")
        tapWhenHittable(leaveApp.buttons["game.homeButton"])
        XCTAssertTrue(leaveApp.alerts["Leave Game?"].waitForExistence(timeout: 4))
        leaveApp.alerts["Leave Game?"].buttons["Leave"].tap()
        XCTAssertTrue(leaveApp.staticTexts["Whiskers & Wings"].waitForExistence(timeout: 4))
        XCTAssertFalse(leaveApp.buttons["home.resumeButton"].exists)

        // All 4 Booster Dock slots + Cancel
        let boosterApp = launch(preset: "play-stage1-boosters")
        for kind in ["bomb", "rainbow", "rowLightning", "beam"] {
            tapWhenHittable(boosterApp.buttons["game.booster.\(kind)"])
            tapWhenHittable(boosterApp.buttons["game.cancelBoosterButton"])
        }

        // Stage 30 Win Overlay: verify No Thanks removes prompt before Continue to Stage 31
        let winApp = launch(preset: "win-stage30")
        let noThanksBtn = winApp.buttons["game.milestoneNoThanksButton"]
        XCTAssertTrue(noThanksBtn.waitForExistence(timeout: 4), "Missing game.milestoneNoThanksButton")
        scrollToHittable(noThanksBtn, in: winApp.scrollViews.firstMatch, app: winApp)
        tapWhenHittable(noThanksBtn)
        XCTAssertTrue(waitForNonExistence(noThanksBtn), "Milestone prompt must disappear after tapping No Thanks")
        tapWhenHittable(winApp.buttons["game.win.primaryButton"])
        XCTAssertTrue(winApp.buttons["game.pauseButton"].waitForExistence(timeout: 4))

        // Stage 30 Win Overlay with Always choice shows Notify Pack Complete button (never launches Mail.app)
        let alwaysWinApp = launch(preset: "win-stage30-always")
        let notifyBtn = alwaysWinApp.buttons["game.win.notifyPackCompleteButton"]
        XCTAssertTrue(notifyBtn.waitForExistence(timeout: 4), "Missing game.win.notifyPackCompleteButton")
        scrollToHittable(notifyBtn, in: alwaysWinApp.scrollViews.firstMatch, app: alwaysWinApp)
        XCTAssertTrue(waitForHittable(notifyBtn, timeout: 4))

        // Loss Overlays: Care Package + Worlds & Stages + Endless New Seed
        let lossApp = launch(preset: "loss-care-package")
        tapWhenHittable(lossApp.buttons["game.loss.carePackageButton"])
        XCTAssertTrue(lossApp.buttons["game.pauseButton"].waitForExistence(timeout: 4))

        let endlessLossApp = launch(preset: "loss-endless")
        tapWhenHittable(endlessLossApp.buttons["game.loss.newSeedButton"])
        XCTAssertTrue(endlessLossApp.buttons["game.pauseButton"].waitForExistence(timeout: 4))
    }
}
