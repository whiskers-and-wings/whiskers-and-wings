import AppKit
import SwiftUI
import Vision
@testable import WhiskersCore

// Standalone offscreen macOS snapshot + Vision OCR suite (21 cases) covering Home, My Sanctuary (wide & portrait),
// Field Guide, Worlds (incl. Infinite Chapter 4), Gameplay (Red Panda Grove, Lantern Rescue, Pause, Sunlit Cat Loft,
// Songbird Canopy Mac Tabletop, Infinite Stage 31, Daily), Settings, Large Text (.accessibility3), Column Beam + Cancel,
// Super Beam + Streak, Falling Cascade, and Tall Scroll.
@main
struct ProductUI {
    struct UICase {
        let name: String
        let width: Double
        let height: Double
        let large: Bool
        let dark: Bool
        let setup: @MainActor (AppState) -> Void
        let expectedLabels: [String]
    }

    @MainActor
    static func main() throws {
        guard CommandLine.arguments.count >= 2 else {
            fputs("Usage: ProductUI <output-directory>\n", stderr)
            Foundation.exit(2)
        }
        _ = NSApplication.shared
        NSApp.setActivationPolicy(.prohibited)

        let folder = URL(fileURLWithPath: CommandLine.arguments[1], isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)

        let cases: [UICase] = [
            UICase(
                name: "home-portrait-light",
                width: 393, height: 820, large: false, dark: false,
                setup: { state in state.screen = .home },
                expectedLabels: ["Whiskers & Wings", "Play Stage 1", "Daily Challenge", "Field Guide", "Worlds & Stages", "Endless Arcade", "Settings"]
            ),
            UICase(
                name: "sanctuary-diorama-wide-light",
                width: 960, height: 780, large: false, dark: false,
                setup: { state in
                    state.preferences.unlockAllStages = true
                    state.selectedWorld = .sunlitCatLoft
                    state.selectCompanion(SanctuaryCatalog.animal(id: "domino")!)
                    state.screen = .sanctuary
                },
                expectedLabels: ["My Sanctuary", "Follow World Auto", "Sunlit Cat Loft Visitors", "Mochi", "Domino"]
            ),
            UICase(
                name: "sanctuary-diorama-light",
                width: 393, height: 820, large: false, dark: false,
                setup: { state in
                    state.preferences.unlockAllStages = true
                    state.selectedWorld = .redPandaGrove
                    state.screen = .sanctuary
                },
                expectedLabels: ["My Sanctuary", "Red Panda Grove Visitors", "Rusty", "Pema", "Tenzin"]
            ),
            UICase(
                name: "field-guide-light",
                width: 393, height: 820, large: false, dark: false,
                setup: { state in
                    state.progress.recordStageWin(stageId: 1, score: 1500, stars: 3)
                    state.progress.recordStageWin(stageId: 2, score: 1800, stars: 3)
                    state.selectedWorld = .redPandaGrove
                    state.screen = .fieldGuide
                },
                expectedLabels: ["Field Guide", "Red Panda Grove", "The Built-In Blanket", "Ailurus fulgens"]
            ),
            UICase(
                name: "worlds-portrait-dark",
                width: 393, height: 820, large: false, dark: true,
                setup: { state in
                    state.selectedWorld = .redPandaGrove
                    state.screen = .worldSelect
                },
                expectedLabels: ["Red Panda Grove", "Rusty", "Stage 1", "Bamboo Sprouts"]
            ),
            UICase(
                name: "play-stage1-red-panda-light",
                width: 393, height: 820, large: false, dark: false,
                setup: { state in
                    state.startPuzzle(stageId: 1)
                    state.skipOpeningPan()
                    state.engine.setAimAngle(126.0 * .pi / 180.0)
                },
                expectedLabels: ["Stage 1", "Bamboo Sprouts", "Aim, Bounce & Swap", "Score", "Swap", "250"]
            ),
            UICase(
                name: "play-stage10-pause-portrait",
                width: 393, height: 820, large: false, dark: false,
                setup: { state in
                    state.startPuzzle(stageId: 10)
                    state.activeMechanicTip = nil
                    state.isPaused = true
                },
                expectedLabels: ["Paused", "Rusty", "Steady Perch", "Resume", "Restart", "Home"]
            ),
            UICase(
                name: "play-stage2-lantern-rescue-light",
                width: 393, height: 820, large: false, dark: false,
                setup: { state in
                    state.startPuzzle(stageId: 2)
                    state.skipOpeningPan()
                    state.engine.setAimAngle(124.0 * .pi / 180.0)
                },
                expectedLabels: ["Stage 2", "Mossy Fork", "Lanterns", "Firefly Lantern Rescue", "Swap"]
            ),
            UICase(
                name: "play-stage18-cat-loft-dark",
                width: 393, height: 820, large: false, dark: true,
                setup: { state in
                    state.startPuzzle(stageId: 18)
                    state.skipOpeningPan()
                    state.engine.setAimAngle(54.0 * .pi / 180.0)
                },
                expectedLabels: ["Stage 18", "Feather Toy", "Score", "Swap", "250"]
            ),
            UICase(
                name: "play-stage30-songbird-mac-tabletop",
                width: 960, height: 780, large: false, dark: true,
                setup: { state in
                    state.startPuzzle(stageId: 30)
                    state.skipOpeningPan()
                    state.engine.setAimAngle(118.0 * .pi / 180.0)
                },
                expectedLabels: ["Stage 30", "Grand Aviary", "STAGE GOAL", "SANCTUARY QUEST", "Score", "Swap", "250"]
            ),
            UICase(
                name: "play-daily-dark",
                width: 393, height: 820, large: false, dark: true,
                setup: { state in
                    state.startDailyChallenge(dateKey: "2026-12-05")
                    state.skipOpeningPan()
                    state.engine.setAimAngle(105.0 * .pi / 180.0)
                },
                expectedLabels: ["Daily", "2026-12-05", "Score", "Swap"]
            ),
            UICase(
                name: "settings-accessibility-light",
                width: 393, height: 860, large: false, dark: false,
                setup: { state in state.screen = .settings },
                expectedLabels: ["Settings & Accessibility", "Sound Effects", "Ambient Sanctuary Pad", "Colorblind Symbols", "Reduce Motion"]
            ),
            UICase(
                name: "home-large-text-ax3",
                width: 393, height: 960, large: true, dark: false,
                setup: { state in state.screen = .home },
                expectedLabels: ["Whiskers & Wings", "Play Stage 1", "Daily Challenge", "Field Guide"]
            ),
            UICase(
                name: "play-beam-equipped-light",
                width: 393, height: 820, large: false, dark: false,
                setup: { state in
                    state.startPuzzle(stageId: 1)
                    state.skipOpeningPan()
                    state.activeMechanicTip = nil
                    state.engine.debugSetComboCharge(GameEngine.beamChargeThreshold)
                    state.equipBeam()
                    state.engine.setAimAngle(98.0 * .pi / 180.0)
                },
                expectedLabels: ["Stage 1", "Cancel", "Beam", "Score", "Swap"]
            ),
            UICase(
                name: "play-super-beam-equipped-dark",
                width: 393, height: 820, large: false, dark: true,
                setup: { state in
                    state.progress.stageWinStreak = GameEngine.superBeamStreakThreshold
                    state.startPuzzle(stageId: 5)
                    state.skipOpeningPan()
                    state.activeMechanicTip = nil
                    state.equipSuperBeam()
                    state.engine.setAimAngle(90.0 * .pi / 180.0)
                },
                expectedLabels: ["Stage 5", "Streak 3", "Super Beam", "Cancel", "Score"]
            ),
            UICase(
                name: "play-super-beam-double-peek-compact",
                width: 375, height: 667, large: false, dark: true,
                setup: { state in
                    state.progress.selectedCompanionId = "mochi"
                    state.preferences.companionPerksEnabled = true
                    state.progress.stageWinStreak = GameEngine.superBeamStreakThreshold
                    state.startPuzzle(stageId: 5)
                    state.skipOpeningPan()
                    state.activeMechanicTip = nil
                    state.equipSuperBeam()
                    state.engine.setAimAngle(90.0 * .pi / 180.0)
                },
                expectedLabels: ["Stage 5", "Streak 3", "Super Beam", "Cancel", "Swap", "Then"]
            ),
            UICase(
                name: "play-super-beam-double-peek-mac-min",
                width: 340, height: 540, large: false, dark: true,
                setup: { state in
                    state.progress.selectedCompanionId = "mochi"
                    state.preferences.companionPerksEnabled = true
                    state.progress.stageWinStreak = GameEngine.superBeamStreakThreshold
                    state.startPuzzle(stageId: 5)
                    state.skipOpeningPan()
                    state.activeMechanicTip = nil
                    state.equipSuperBeam()
                    state.engine.setAimAngle(90.0 * .pi / 180.0)
                },
                expectedLabels: ["Stage 5", "Streak 3", "Super Beam", "Cancel", "Swap", "Then"]
            ),
            UICase(
                name: "play-falling-cascade-light",
                width: 393, height: 820, large: false, dark: false,
                setup: { state in
                    var layout: [HexCoord: BubbleKind] = [:]
                    for row in 0...11 {
                        layout[HexCoord(row: row, col: 0)] = .color(.green)
                        layout[HexCoord(row: row, col: 1)] = .color(.yellow)
                    }
                    // Shot 1 target: (0,2)/(0,3) blue pair (builds comboCount = 1)
                    layout[HexCoord(row: 0, col: 2)] = .color(.blue)
                    layout[HexCoord(row: 0, col: 3)] = .color(.blue)
                    // Shot 2 target: (0,5)/(0,6) red pair supporting 5 dangling bubbles (comboCount = 2 + cascade!)
                    layout[HexCoord(row: 0, col: 5)] = .color(.red)
                    layout[HexCoord(row: 0, col: 6)] = .color(.red)
                    layout[HexCoord(row: 1, col: 6)] = .color(.purple)
                    layout[HexCoord(row: 2, col: 6)] = .color(.green)
                    layout[HexCoord(row: 2, col: 7)] = .color(.yellow)
                    layout[HexCoord(row: 3, col: 6)] = .color(.blue)
                    layout[HexCoord(row: 4, col: 6)] = .color(.orange)
                    let cascadeStage = StageDefinition(
                        id: 1,
                        world: .redPandaGrove,
                        stageInWorld: 1,
                        name: "Cascade Showcase",
                        shotsPerCeilingDrop: 12,
                        allowSpecials: false,
                        specialProbability: 0.0,
                        parShots: 20,
                        layout: layout,
                        palette: [.red, .blue, .green, .yellow, .purple, .orange],
                        objective: .clearAll
                    )
                    state.startPuzzle(stageId: 1)
                    state.activeMechanicTip = nil

                    var chosenSeed: UInt64 = 1
                    for candidate in UInt64(1)...64 {
                        let probe = GameEngine(customStage: cascadeStage, seed: candidate, initialBubble: .color(.blue))
                        if probe.nextBubble == .color(.red) {
                            chosenSeed = candidate
                            break
                        }
                    }
                    state.engine = GameEngine(customStage: cascadeStage, seed: chosenSeed, initialBubble: .color(.blue))
                    state.displayCameraTopRow = state.engine.cameraTopRow

                    // Shot 1: pop (0,2)/(0,3) blue -> comboCount = 1
                    let targetBlue = state.engine.grid.center(for: HexCoord(row: 0, col: 2))
                    state.engine.setAimAngle(Ballistics.aimAngle(from: state.engine.worldLauncherOrigin, toward: targetBlue)!)
                    state.fireCurrentBubble()
                    for _ in 0..<120 {
                        state.stepSimulation(dt: 1.0 / 60.0)
                        if state.engine.status == .ready { break }
                    }
                    // Clear Shot 1 transient effects so Shot 2 cascade is crisp
                    for _ in 0..<60 {
                        state.stepSimulation(dt: 1.0 / 60.0)
                    }

                    // Shot 2: pop (0,5)/(0,6) red -> comboCount = 2 + drop 5 bubbles + energy orbs!
                    if state.engine.currentBubble != .color(.red) && state.engine.nextBubble == .color(.red) {
                        state.swapBubbles()
                    }
                    let targetRed = state.engine.grid.center(for: HexCoord(row: 0, col: 5))
                    state.engine.setAimAngle(Ballistics.aimAngle(from: state.engine.worldLauncherOrigin, toward: targetRed)!)
                    state.fireCurrentBubble()
                    for _ in 0..<120 {
                        state.stepSimulation(dt: 1.0 / 60.0)
                        if state.engine.status == .ready { break }
                    }
                    // Step 1 frame into active cascade (RunLoop display pump will advance ~0.1-0.4s naturally)
                    state.stepSimulation(dt: 1.0 / 60.0)
                    precondition(!state.fallingBubbles.isEmpty, "Expected live falling bubbles in cascade snapshot")
                    precondition(!state.energyOrbs.isEmpty, "Expected live energy orbs in cascade snapshot")
                    precondition(!state.scoreCallouts.isEmpty, "Expected live floating score popups in cascade snapshot")
                    precondition(state.engine.dropBombCharge >= 5, "Expected cumulative dropBombCharge >= 5 in cascade snapshot")
                    precondition(state.engine.popStreakCharge == 2, "Expected popStreakCharge == 2 in cascade snapshot")
                },
                expectedLabels: ["Stage 1", "2x", "Bomb", "Score", "Swap"]
            ),
            UICase(
                name: "worlds-infinite-chapter4-light",
                width: 393, height: 820, large: false, dark: false,
                setup: { state in
                    state.progress.highestUnlockedStage = 31
                    state.progress.recordStageWin(stageId: 30, score: 12000, stars: 3)
                    state.selectedWorld = .redPandaGrove
                    state.screen = .worldSelect
                },
                expectedLabels: ["Worlds & Stages", "Red Pandas", "Ch 4", "31"]
            ),
            UICase(
                name: "play-stage31-infinite-dark",
                width: 393, height: 820, large: false, dark: true,
                setup: { state in
                    state.preferences.unlockAllStages = true
                    state.startPuzzle(stageId: 31)
                    state.skipOpeningPan()
                    state.activeMechanicTip = nil
                    state.engine.setAimAngle(108.0 * .pi / 180.0)
                },
                expectedLabels: ["Stage 31", "Ch. 4", "Bomb", "Rainbow", "Lightning", "Beam"]
            ),
            UICase(
                name: "play-tall-scrolled-dark",
                width: 393, height: 820, large: false, dark: true,
                setup: { state in
                    state.startPuzzle(stageId: 5)
                    state.activeMechanicTip = nil
                    let initialTop = state.engine.cameraTopRow
                    // Clear bottom-most rows across the width using Super/Column Beam sweeps so camera scrolls upward mid-stage
                    for angleDeg in [52.0, 90.0, 128.0] {
                        state.engine.debugSetComboCharge(GameEngine.beamChargeThreshold)
                        state.equipBeam()
                        state.engine.setAimAngle(angleDeg * .pi / 180.0)
                        state.fireCurrentBubble()
                        for _ in 0..<60 {
                            state.stepSimulation(dt: 1.0 / 60.0)
                            if state.engine.status == .ready { break }
                        }
                    }
                    // Ease displayCameraTopRow to scrolled value and settle transient beam visuals
                    for _ in 0..<45 {
                        state.stepSimulation(dt: 1.0 / 60.0)
                    }
                    precondition(
                        state.engine.cameraTopRow > 0.5 && state.engine.cameraTopRow < initialTop,
                        "Expected partially scrolled tall viewport (initial=\(initialTop), now=\(state.engine.cameraTopRow))"
                    )
                },
                expectedLabels: ["Stage 5", "above", "Score", "Swap"]
            ),
        ]

        for item in cases {
            let defaults = EphemeralUserDefaults()
            let state = AppState(userDefaults: defaults, initialScreen: .home)
            state.enableVoiceOverAnnouncements = false
            item.setup(state)

            let host = NSHostingView(
                rootView: ContentView(appState: state)
                    .preferredColorScheme(item.dark ? .dark : .light)
                    .dynamicTypeSize(item.large ? .accessibility3 : .large)
            )
            let window = NSWindow(
                contentRect: NSRect(x: -20000, y: -20000, width: item.width, height: item.height),
                styleMask: .borderless,
                backing: .buffered,
                defer: false
            )
            window.appearance = NSAppearance(named: item.dark ? .darkAqua : .aqua)
            window.isReleasedWhenClosed = false
            window.backgroundColor = .windowBackgroundColor
            window.contentView = host
            window.orderFront(nil)

            for _ in 0..<60 {
                host.layoutSubtreeIfNeeded()
                host.displayIfNeeded()
                RunLoop.main.run(until: Date().addingTimeInterval(0.002))
            }

            guard let bitmap = host.bitmapImageRepForCachingDisplay(in: host.bounds) else {
                fatalError("No UI bitmap for \(item.name)")
            }
            host.cacheDisplay(in: host.bounds, to: bitmap)
            guard let image = bitmap.cgImage else {
                fatalError("No CGImage for \(item.name)")
            }
            try bitmap.representation(using: .png, properties: [:])!
                .write(to: folder.appendingPathComponent("\(item.name).png"))

            let request = VNRecognizeTextRequest()
            request.recognitionLevel = .accurate
            request.usesLanguageCorrection = false
            try VNImageRequestHandler(cgImage: image).perform([request])
            let labels = (request.results ?? [])
                .compactMap { $0.topCandidates(1).first?.string }
                .joined(separator: "\n")
            try labels.write(
                to: folder.appendingPathComponent("\(item.name)-visible.txt"),
                atomically: true,
                encoding: .utf8
            )

            for expected in item.expectedLabels {
                if !labels.localizedCaseInsensitiveContains(expected) {
                    throw NSError(
                        domain: "WhiskersAndWings.UI",
                        code: 1,
                        userInfo: [NSLocalizedDescriptionKey: "Missing expected label '\(expected)' in \(item.name). Visible:\n\(labels)"]
                    )
                }
            }

            window.close()
            print("PASS \(item.name) (\(item.dark ? "Dark" : "Light"))")
        }

        // Verify stacked Super Beam bottom reserve stays stationary across .ready -> .firing -> .ready.
        let stabilityState = AppState(userDefaults: EphemeralUserDefaults(), initialScreen: .home)
        stabilityState.enableVoiceOverAnnouncements = false
        stabilityState.progress.selectedCompanionId = "mochi"
        stabilityState.preferences.companionPerksEnabled = true
        stabilityState.progress.stageWinStreak = GameEngine.superBeamStreakThreshold
        stabilityState.startPuzzle(stageId: 5)
        stabilityState.activeMechanicTip = nil
        stabilityState.engine.setAimAngle(90.0 * .pi / 180.0)
        let canvas = BubbleCanvasView(appState: stabilityState)
        let canvasSize = CGSize(width: 340, height: 420)
        let readyLayout = canvas.resolvedBoardLayout(containerSize: canvasSize)
        precondition(readyLayout.bottomReserve == 64, "Expected 64pt unified Booster Dock bottom reserve on 340x420 layout")
        let readyLauncher = readyLayout.toScreenPoint(HexGrid.launcherOrigin)

        stabilityState.fireCurrentBubble()
        precondition(stabilityState.engine.status == .firing, "Expected ordinary shot to enter .firing")
        let firingLayout = canvas.resolvedBoardLayout(containerSize: canvasSize)
        precondition(firingLayout == readyLayout, "Board layout must stay stationary during ordinary shot (.firing)")
        precondition(
            firingLayout.toScreenPoint(HexGrid.launcherOrigin) == readyLauncher,
            "Launcher screen position must stay stationary during ordinary shot (.firing)"
        )

        for _ in 0..<180 {
            stabilityState.stepSimulation(dt: 1.0 / 60.0)
            if stabilityState.engine.status == .ready { break }
        }
        precondition(stabilityState.engine.status == .ready, "Expected ordinary shot to settle back to .ready")
        let settledLayout = canvas.resolvedBoardLayout(containerSize: canvasSize)
        precondition(stabilityState.engine.superBeamAvailable, "Super Beam must remain available after an ordinary shot")
        precondition(settledLayout == readyLayout, "Board layout must stay identical after ordinary shot settles")
        print("PASS mac-min-layout-stationary-across-shot")

        // Verify Reduce Motion cancels tall-stage opening pan on first launch (C13).
        let rmState = AppState(userDefaults: EphemeralUserDefaults(), initialScreen: .home)
        rmState.enableVoiceOverAnnouncements = false
        rmState.reduceMotionEnabled = true
        rmState.startPuzzle(stageId: 18)
        precondition(rmState.openingPanElapsed < 0, "Opening pan must not run when Reduce Motion is enabled before launch")
        precondition(rmState.displayCameraTopRow == rmState.engine.cameraTopRow, "Camera must start settled under Reduce Motion")

        // Verify C02 single-write atomic checkpointing across reload (progress + board always agree).
        let sharedDefaults = EphemeralUserDefaults()
        let fundState = AppState(userDefaults: sharedDefaults, initialScreen: .home)
        fundState.enableVoiceOverAnnouncements = false
        fundState.progress.boosterInventory.rainbow = 1
        fundState.saveProgress()
        fundState.startPuzzle(stageId: 1)
        fundState.skipOpeningPan()
        fundState.equipTrayBooster(.rainbow)
        fundState.fireCurrentBubble()
        precondition(fundState.engine.status == .firing, "Funded Rainbow shot must fire")
        let midFlightReload = AppState(userDefaults: sharedDefaults, initialScreen: .home)
        precondition(midFlightReload.progress.boosterInventory.rainbow == 1, "Mid-flight reload must still show 1 Rainbow")
        for _ in 0..<180 {
            fundState.stepSimulation(dt: 1.0 / 60.0)
            if fundState.engine.status == .ready { break }
        }
        let settledReload = AppState(userDefaults: sharedDefaults, initialScreen: .home)
        precondition(settledReload.progress.boosterInventory.rainbow == 0, "Post-settlement reload must show 0 Rainbows")
        precondition(settledReload.savedRunSnapshot?.shotsFired == 1, "Post-settlement reload must include settled shot")
        precondition(sharedDefaults.data(forKey: PersistedCheckpoint.storageKey) != nil, "Atomic checkpoint key must be written")
        fundState.engine.equipTrayBooster(.rainbow)
        fundState.fireCurrentBubble()
        precondition(fundState.engine.status == .ready, "Unfunded armed Rainbow shot must not fire")
        precondition(fundState.engine.equippedBooster == nil, "Unfunded armed Rainbow must disarm cleanly")
        print("PASS app-state-invariants-reduce-motion-and-atomic-boosters")

        try verifyInteractiveButtons()
    }

    @MainActor
    private static func findInteractiveViews(_ v: NSView, out: inout [NSView]) {
        let name = String(describing: type(of: v))
        if (name.contains("KeyViewProxy") || v is NSControl) && !(v is NSScroller) {
            out.append(v)
        }
        for s in v.subviews {
            findInteractiveViews(s, out: &out)
        }
    }

    @MainActor
    private static func findScrollViews(_ v: NSView, out: inout [NSScrollView]) {
        if let sv = v as? NSScrollView {
            out.append(sv)
        }
        for s in v.subviews {
            findScrollViews(s, out: &out)
        }
    }

    @MainActor
    private static func pump(_ host: NSView, steps: Int = 20) {
        for _ in 0..<steps {
            host.layoutSubtreeIfNeeded()
            host.displayIfNeeded()
            RunLoop.main.run(until: Date().addingTimeInterval(0.002))
        }
    }

    /// Pumps until `condition` holds or the timeout passes, so sheet teardown is observed rather than guessed at.
    @MainActor
    private static func pumpUntil(_ host: NSView, timeout: TimeInterval = 3.0, _ condition: () -> Bool) -> Bool {
        let deadline = Date().addingTimeInterval(timeout)
        while !condition() {
            if Date() >= deadline { return false }
            pump(host, steps: 5)
        }
        return true
    }

    /// Clicks the real button inside a presented SwiftUI `.alert` sheet, so its action closure runs.
    @MainActor
    private static func clickAlertButton(in sheet: NSWindow, titled title: String) -> Bool {
        func find(_ v: NSView) -> NSButton? {
            if let btn = v as? NSButton, btn.title == title, btn.isEnabled, !btn.isHiddenOrHasHiddenAncestor {
                return btn
            }
            for s in v.subviews {
                if let match = find(s) { return match }
            }
            return nil
        }
        if let root = sheet.contentView, let btn = find(root) {
            btn.performClick(nil)
            return true
        }
        return sheet.sheets.contains { clickAlertButton(in: $0, titled: title) }
    }

    @MainActor
    private static func sendClick(window: NSWindow, winPt: NSPoint) {
        let down = NSEvent.mouseEvent(
            with: .leftMouseDown,
            location: winPt,
            modifierFlags: [],
            timestamp: ProcessInfo.processInfo.systemUptime,
            windowNumber: window.windowNumber,
            context: nil,
            eventNumber: 1,
            clickCount: 1,
            pressure: 1.0
        )!
        let up = NSEvent.mouseEvent(
            with: .leftMouseUp,
            location: winPt,
            modifierFlags: [],
            timestamp: ProcessInfo.processInfo.systemUptime + 0.015,
            windowNumber: window.windowNumber,
            context: nil,
            eventNumber: 2,
            clickCount: 1,
            pressure: 0.0
        )!
        window.sendEvent(down)
        RunLoop.main.run(until: Date().addingTimeInterval(0.008))
        window.sendEvent(up)
        RunLoop.main.run(until: Date().addingTimeInterval(0.025))
    }

    @MainActor
    private static func makeTestWindow<V: View>(
        rootView: V,
        width: CGFloat = 393,
        height: CGFloat = 820
    ) -> (NSWindow, NSHostingView<V>) {
        let host = NSHostingView(rootView: rootView)
        let window = NSWindow(
            contentRect: NSRect(x: -20000, y: -20000, width: width, height: height),
            styleMask: .borderless,
            backing: .buffered,
            defer: false
        )
        window.appearance = NSAppearance(named: .aqua)
        window.isReleasedWhenClosed = false
        window.backgroundColor = .windowBackgroundColor
        window.contentView = host
        window.orderFront(nil)
        pump(host, steps: 30)
        return (window, host)
    }

    @MainActor
    private static func uiFail(_ message: String) throws -> Never {
        throw NSError(
            domain: "WhiskersAndWings.UI.Buttons",
            code: 1,
            userInfo: [NSLocalizedDescriptionKey: message]
        )
    }

    @MainActor
    private static func forceStageWin(state: AppState, stageId: Int) {
        state.preferences.unlockAllStages = true
        state.reduceMotionEnabled = true
        state.startPuzzle(stageId: stageId)
        state.skipOpeningPan()
        state.activeMechanicTip = nil
        let orig = StageCatalog.stage(id: stageId)!
        let tiny = StageDefinition(
            id: stageId,
            world: orig.world,
            stageInWorld: orig.stageInWorld,
            name: orig.name,
            shotsPerCeilingDrop: orig.shotsPerCeilingDrop,
            allowSpecials: false,
            specialProbability: 0,
            parShots: orig.parShots,
            layout: [
                HexCoord(row: 0, col: 4): .color(.red),
                HexCoord(row: 0, col: 5): .color(.red),
            ],
            palette: [.red],
            objective: .clearAll,
            shotBudget: 10
        )
        state.engine = GameEngine(customStage: tiny, seed: 1, initialBubble: .color(.red))
        state.displayCameraTopRow = state.engine.cameraTopRow
        if let angle = Ballistics.aimAngle(from: state.engine.worldLauncherOrigin, toward: state.engine.grid.center(for: HexCoord(row: 0, col: 4))) {
            state.engine.setAimAngle(angle)
        }
        state.fireCurrentBubble()
        for _ in 0..<120 {
            state.stepSimulation(dt: 1.0 / 60.0)
            if state.engine.status == .won { break }
        }
        state.skipWinFinale()
    }

    @MainActor
    private static func forceStageLoss(state: AppState, stageId: Int) {
        state.preferences.adaptiveAssistsEnabled = true
        state.progress.recordStageLoss(stageId: stageId)
        state.progress.recordStageLoss(stageId: stageId)
        state.reduceMotionEnabled = true
        state.startPuzzle(stageId: stageId)
        state.skipOpeningPan()
        state.activeMechanicTip = nil
        let orig = StageCatalog.stage(id: stageId)!
        let tiny = StageDefinition(
            id: stageId,
            world: orig.world,
            stageInWorld: orig.stageInWorld,
            name: orig.name,
            shotsPerCeilingDrop: 12,
            allowSpecials: false,
            specialProbability: 0,
            parShots: 10,
            layout: [
                HexCoord(row: 0, col: 0): .color(.blue),
                HexCoord(row: 0, col: 1): .color(.green),
            ],
            palette: [.red, .blue, .green],
            objective: .clearAll,
            shotBudget: 1
        )
        state.engine = GameEngine(customStage: tiny, seed: 1, initialBubble: .color(.red))
        state.displayCameraTopRow = state.engine.cameraTopRow
        state.engine.setAimAngle(90.0 * .pi / 180.0)
        state.fireCurrentBubble()
        for _ in 0..<120 {
            state.stepSimulation(dt: 1.0 / 60.0)
            if state.engine.status == .lost { break }
        }
    }

    @MainActor
    private static func controlRects(in host: NSView) -> [(view: NSView, rect: NSRect)] {
        var views: [NSView] = []
        findInteractiveViews(host, out: &views)
        return views.map { ($0, $0.convert($0.bounds, to: nil)) }
    }

    @MainActor
    private final class UIEventRecorder {
        var sounds: [SoundEffectEvent] = []
        var urls: [URL] = []
    }

    @MainActor
    private static func verifyInteractiveButtons() throws {
        var failures: [String] = []
        func check(_ cond: Bool, _ msg: String) {
            if !cond {
                failures.append(msg)
                print("FAIL \(msg)")
            } else {
                print("PASS \(msg)")
            }
        }

        // Helper to run an isolated ContentView test with intercepted OpenURLAction so mailto: never launches Mail.app.
        func withApp(
            width: CGFloat = 393,
            height: CGFloat = 820,
            dynamicType: DynamicTypeSize = .large,
            setup: (AppState) -> Void,
            body: (AppState, NSWindow, NSView, UIEventRecorder) -> Void
        ) {
            let state = AppState(userDefaults: EphemeralUserDefaults(), initialScreen: .home)
            state.enableVoiceOverAnnouncements = false
            state.reduceMotionEnabled = true
            let recorder = UIEventRecorder()
            state.onSoundEvent = { recorder.sounds.append($0) }
            setup(state)
            let root = ContentView(appState: state)
                .dynamicTypeSize(dynamicType)
                .environment(\.openURL, OpenURLAction { url in
                    recorder.urls.append(url)
                    return .handled
                })
            let (win, host) = makeTestWindow(rootView: root, width: width, height: height)
            defer {
                if let sheet = win.attachedSheet {
                    win.endSheet(sheet)
                }
                win.close()
            }
            body(state, win, host, recorder)
        }

        // Helper to enforce >= 44x44pt minimum touch/click target size on interactive buttons.
        func checkMinTarget(_ rect: NSRect, _ name: String) {
            check(rect.width >= 43.5 && rect.height >= 43.5, "\(name) size=\(rect.width)x\(rect.height) >= 44x44")
        }

        // Helper to click a confirmation alert button and require the sheet to close by itself.
        // Returns false (after recording a failure) when the alert, its button, or its dismissal is missing.
        func confirmAlert(_ win: NSWindow, _ host: NSView, _ title: String, _ name: String) -> Bool {
            guard pumpUntil(host, { win.attachedSheet != nil }), let sheet = win.attachedSheet else {
                check(false, "\(name) expected an alert sheet containing \"\(title)\"")
                return false
            }
            guard clickAlertButton(in: sheet, titled: title) else {
                check(false, "\(name) alert has no clickable \"\(title)\" button")
                return false
            }
            let closed = pumpUntil(host) { win.attachedSheet == nil }
            pump(host, steps: 15)
            check(closed && win.attachedSheet == nil, "\(name) alert closes after clicking \"\(title)\"")
            return closed
        }

        // Helper to fire one shot and let it settle, so the run counts as in progress.
        func fireOneShot(_ s: AppState) {
            s.fireCurrentBubble()
            for _ in 0..<120 {
                s.stepSimulation(dt: 1.0 / 60.0)
                if s.engine.status == .ready { break }
            }
        }

        // Helper to seed a saved Stage 1 run with one shot fired.
        func seedSavedRun(_ s: AppState) {
            s.startPuzzle(stageId: 1)
            s.skipOpeningPan()
            s.activeMechanicTip = nil
            fireOneShot(s)
            s.saveActiveRunSnapshot()
            check(s.savedRunSnapshot?.shotsFired == 1, "Fixture seeds a saved run with 1 shot")
        }

        // 1. HomeView — portrait, sandbox, and accessibility3 large text
        for (label, unlockAll, dynSize, height) in [
            ("portrait", false, DynamicTypeSize.large, CGFloat(820)),
            ("sandbox", true, DynamicTypeSize.large, CGFloat(820)),
            ("ax3", false, DynamicTypeSize.accessibility3, CGFloat(960)),
        ] {
            var settingsRect: NSRect = .zero
            withApp(height: height, dynamicType: dynSize, setup: { s in
                s.preferences.unlockAllStages = unlockAll
                s.screen = .home
            }) { s, win, host, _ in
                let ctrls = controlRects(in: host)
                guard ctrls.count >= 8 else {
                    check(false, "Home(\(label)) expected >=8 controls, got \(ctrls.count)")
                    return
                }
                settingsRect = ctrls[0].rect
                checkMinTarget(settingsRect, "Home(\(label)).settingsButton")
                for (edge, x) in [("left", settingsRect.minX + 10), ("mid", settingsRect.midX), ("right", settingsRect.maxX - 10)] {
                    s.screen = .home
                    pump(host, steps: 15)
                    sendClick(window: win, winPt: NSPoint(x: x, y: settingsRect.midY))
                    pump(host, steps: 15)
                    check(s.screen == .settings, "Home(\(label)).settingsButton click (\(edge)) navigates to .settings (got \(s.screen))")
                }
            }

            if label == "portrait" {
                let expectedTargets: [(Int, String, (AppState, [SoundEffectEvent]) -> Bool)] = [
                    (1, "companionButton", { _, snd in snd.contains { if case .animalCall = $0 { return true }; return false } }),
                    (2, "playStageButton", { s, _ in s.screen == .playing && s.engine.mode == .puzzle(stageId: 1) }),
                    (3, "dailyButton", { s, _ in if case .daily = s.engine.mode { return s.screen == .playing }; return false }),
                    (4, "endlessButton", { s, _ in if case .endless = s.engine.mode { return s.screen == .playing }; return false }),
                    (5, "sanctuaryButton", { s, _ in s.screen == .sanctuary }),
                    (6, "worldsButton", { s, _ in s.screen == .worldSelect }),
                    (7, "fieldGuideButton", { s, _ in s.screen == .fieldGuide }),
                ]
                for (idx, name, ok) in expectedTargets {
                    withApp(setup: { $0.screen = .home }) { s, win, host, recorder in
                        let ctrls = controlRects(in: host)
                        guard idx < ctrls.count else {
                            check(false, "Home.\(name) index \(idx) out of bounds (\(ctrls.count))")
                            return
                        }
                        let r = ctrls[idx].rect
                        sendClick(window: win, winPt: NSPoint(x: r.midX, y: r.midY))
                        pump(host, steps: 15)
                        check(ok(s, recorder.sounds), "Home.\(name) triggers expected action (screen=\(s.screen), mode=\(s.engine.mode), sounds=\(recorder.sounds.count))")
                    }
                }
            }
        }

        // HomeView with saved run: Resume banner & Replace Saved Run alert
        withApp(setup: { s in
            seedSavedRun(s)
            s.screen = .home
        }) { s, win, host, _ in
            let ctrls = controlRects(in: host)
            guard ctrls.count >= 4 else {
                check(false, "HomeWithResume expected >=4 controls, got \(ctrls.count)")
                return
            }
            let rResume = ctrls[2].rect
            sendClick(window: win, winPt: NSPoint(x: rResume.midX, y: rResume.midY))
            pump(host, steps: 15)
            check(s.screen == .playing && s.engine.shotsFired == 1, "HomeWithResume.resumeButton resumes saved run (shots=\(s.engine.shotsFired))")
        }
        withApp(setup: { s in
            seedSavedRun(s)
            s.screen = .home
        }) { s, win, host, _ in
            let ctrls = controlRects(in: host)
            guard ctrls.count >= 4 else {
                check(false, "HomeWithResume expected >=4 controls, got \(ctrls.count)")
                return
            }
            let rPlay = ctrls[3].rect
            sendClick(window: win, winPt: NSPoint(x: rPlay.midX, y: rPlay.midY))
            pump(host, steps: 15)
            check(s.pendingRunStart == .nextPuzzle, "HomeWithResume.playStageButton opens Replace Saved Run alert (pending=\(String(describing: s.pendingRunStart)))")
            guard confirmAlert(win, host, "Cancel", "HomeWithResume.playStageButton") else { return }
            check(s.screen == .home && s.pendingRunStart == nil && s.savedRunSnapshot != nil, "HomeWithResume alert Cancel preserves saved run")

            let again = controlRects(in: host)
            guard again.count == ctrls.count else {
                check(false, "HomeWithResume after Cancel expected \(ctrls.count) controls, got \(again.count)")
                return
            }
            sendClick(window: win, winPt: NSPoint(x: again[3].rect.midX, y: again[3].rect.midY))
            pump(host, steps: 15)
            guard confirmAlert(win, host, "Start New Run", "HomeWithResume.playStageButton(again)") else { return }
            check(
                s.screen == .playing && s.engine.mode == .puzzle(stageId: 1) && s.engine.shotsFired == 0 && s.savedRunSnapshot == nil,
                "HomeWithResume alert Start New Run starts fresh Stage 1 and discards saved run (mode=\(s.engine.mode), shots=\(s.engine.shotsFired))"
            )
        }

        // 2. SettingsView — all switches, segmented pickers, Home, and Reset alert (tall window so Reset is visible without scrolling)
        withApp(height: 1400, setup: { $0.screen = .settings }) { s, win, host, _ in
            let ctrls = controlRects(in: host)
            guard ctrls.count >= 9 else {
                check(false, "Settings expected >=9 controls, got \(ctrls.count)")
                return
            }
            checkMinTarget(ctrls[0].rect, "Settings.homeButton")
            checkMinTarget(ctrls[8].rect, "Settings.resetButton")

            // Sound toggle
            sendClick(window: win, winPt: NSPoint(x: ctrls[1].rect.midX, y: ctrls[1].rect.midY))
            pump(host, steps: 10)
            check(s.preferences.soundEnabled == false, "Settings.soundToggle toggles false")

            // Ambient toggle
            sendClick(window: win, winPt: NSPoint(x: ctrls[2].rect.midX, y: ctrls[2].rect.midY))
            pump(host, steps: 10)
            check(s.preferences.ambientEnabled == true, "Settings.ambientToggle toggles true")

            // Colorblind segmented picker (center segment = High Contrast)
            sendClick(window: win, winPt: NSPoint(x: ctrls[3].rect.midX, y: ctrls[3].rect.midY))
            pump(host, steps: 10)
            check(s.preferences.colorblindMode == .highContrast, "Settings.colorblindPicker selects highContrast (got \(s.preferences.colorblindMode))")

            // Traits toggle
            sendClick(window: win, winPt: NSPoint(x: ctrls[4].rect.midX, y: ctrls[4].rect.midY))
            pump(host, steps: 10)
            check(s.preferences.companionPerksEnabled == false, "Settings.traitsToggle toggles false")

            // Assists toggle
            sendClick(window: win, winPt: NSPoint(x: ctrls[5].rect.midX, y: ctrls[5].rect.midY))
            pump(host, steps: 10)
            check(s.preferences.adaptiveAssistsEnabled == false, "Settings.assistsToggle toggles false")

            // Unlock all toggle
            sendClick(window: win, winPt: NSPoint(x: ctrls[6].rect.midX, y: ctrls[6].rect.midY))
            pump(host, steps: 10)
            check(s.preferences.unlockAllStages == true, "Settings.unlockAllToggle toggles true")

            // Milestone picker (center = Always) — re-query because Unlock All adds Sandbox label above
            let updated = controlRects(in: host)
            if updated.count >= 9 {
                sendClick(window: win, winPt: NSPoint(x: updated[7].rect.midX, y: updated[7].rect.midY))
                pump(host, steps: 10)
                check(s.preferences.packMilestoneChoice == .alwaysAskOnPackEnd, "Settings.milestonePicker selects alwaysAskOnPackEnd (got \(s.preferences.packMilestoneChoice))")
            } else {
                check(false, "Settings.milestonePicker missing after Unlock All: expected >=9 controls, got \(updated.count)")
            }

            // Home button
            sendClick(window: win, winPt: NSPoint(x: ctrls[0].rect.midX, y: ctrls[0].rect.midY))
            pump(host, steps: 12)
            check(s.screen == .home, "Settings.homeButton returns to .home")
        }

        // Settings Reset Sanctuary Progress button opens confirmation alert (fresh window for both unlockAll states
        // so macOS offscreen KeyViewProxy frame reflects the settled layout after conditional Sandbox label insertion).
        for unlockAll in [false, true] {
            withApp(height: 1400, setup: { s in
                s.preferences.unlockAllStages = unlockAll
                s.progress.recordStageWin(stageId: 1, score: 1200, stars: 3)
                seedSavedRun(s)
                check(s.progress.highestUnlockedStage > 1, "Settings(unlockAll=\(unlockAll)) fixture seeds a stage 1 win")
                s.screen = .settings
            }) { s, win, host, _ in
                let ctrls = controlRects(in: host)
                guard ctrls.count >= 9 else {
                    check(false, "Settings(unlockAll=\(unlockAll)) expected >=9 controls, got \(ctrls.count)")
                    return
                }
                let resetRect = ctrls[8].rect
                checkMinTarget(resetRect, "Settings(unlockAll=\(unlockAll)).resetButton")
                sendClick(window: win, winPt: NSPoint(x: resetRect.midX, y: resetRect.midY))
                pump(host, steps: 25)
                check(win.attachedSheet != nil, "Settings(unlockAll=\(unlockAll)).resetButton presents confirmation alert")
                let name = "Settings(unlockAll=\(unlockAll)).resetButton"
                if unlockAll {
                    guard confirmAlert(win, host, "Cancel", name) else { return }
                    check(s.progress.highestUnlockedStage > 1 && s.savedRunSnapshot != nil, "\(name) alert Cancel keeps progress and saved run")
                } else {
                    guard confirmAlert(win, host, "Reset Progress", name) else { return }
                    check(s.progress.highestUnlockedStage == 1 && s.savedRunSnapshot == nil, "\(name) alert Reset Progress clears progress and saved run")
                }
            }
        }

        // 3. SanctuaryView & SpecimenDetailSheet
        withApp(height: 1200, setup: { s in
            s.preferences.unlockAllStages = true
            if let domino = SanctuaryCatalog.animal(id: "domino") { s.selectCompanion(domino) }
            s.screen = .sanctuary
        }) { s, win, host, recorder in
            let ctrls = controlRects(in: host)
            guard ctrls.count >= 12 else {
                check(false, "Sanctuary expected >=12 controls, got \(ctrls.count)")
                return
            }
            checkMinTarget(ctrls[0].rect, "Sanctuary.homeButton")
            // Habitat picker (middle segment = Cats)
            sendClick(window: win, winPt: NSPoint(x: ctrls[1].rect.midX, y: ctrls[1].rect.midY))
            pump(host, steps: 10)
            check(s.selectedWorld == .sunlitCatLoft, "Sanctuary.habitatPicker switches to sunlitCatLoft")
            // Hear call button
            let prevSounds = recorder.sounds.count
            sendClick(window: win, winPt: NSPoint(x: ctrls[2].rect.midX, y: ctrls[2].rect.midY))
            pump(host, steps: 10)
            check(recorder.sounds.count > prevSounds, "Sanctuary.hearCallButton emits animalCall")
            // Follow World Auto button
            check(s.progress.selectedCompanionId == "domino", "Sanctuary fixture pins domino before Follow World Auto")
            sendClick(window: win, winPt: NSPoint(x: ctrls[3].rect.midX, y: ctrls[3].rect.midY))
            pump(host, steps: 10)
            check(s.progress.selectedCompanionId == nil, "Sanctuary.followWorldAutoButton clears pinned companion")
            // Re-query Home button & click
            let after = controlRects(in: host)
            guard !after.isEmpty else {
                check(false, "Sanctuary.homeButton missing after re-query (0 controls)")
                return
            }
            sendClick(window: win, winPt: NSPoint(x: after[0].rect.midX, y: after[0].rect.midY))
            pump(host, steps: 12)
            check(s.screen == .home, "Sanctuary.homeButton returns to .home")
        }
        // Perched diorama button & visitor grid card each open SpecimenDetailSheet (isolated windows)
        for (targetName, idx) in [("perch", 4), ("card", 10)] {
            withApp(height: 1200, setup: { s in
                s.preferences.unlockAllStages = true
                if let domino = SanctuaryCatalog.animal(id: "domino") { s.selectCompanion(domino) }
                s.screen = .sanctuary
            }) { _, win, host, _ in
                let ctrls = controlRects(in: host)
                guard idx < ctrls.count else {
                    check(false, "Sanctuary.\(targetName) index \(idx) out of bounds (\(ctrls.count))")
                    return
                }
                sendClick(window: win, winPt: NSPoint(x: ctrls[idx].rect.midX, y: ctrls[idx].rect.midY))
                pump(host, steps: 20)
                check(win.attachedSheet != nil, "Sanctuary.\(targetName) opens SpecimenDetailSheet")
                if let sheet = win.attachedSheet { win.endSheet(sheet) }
            }
        }

        // SpecimenDetailSheet — unlocked (inactive) & locked & pinned
        if let animal = SanctuaryCatalog.animal(id: "domino") {
            var calls: [String] = []
            let sheet = SpecimenDetailSheet(
                animal: animal, unlocked: true, isActive: false, isPinned: false,
                progress: PlayerProgress(), todayKey: "2026-12-29", perksEnabled: true,
                onHearCall: { calls.append("hearCall") },
                onSelectCompanion: { calls.append("select") },
                onFollowWorldAuto: { calls.append("auto") },
                onGoPlayGoal: { calls.append("go:\($0)") }
            )
            let (win, host) = makeTestWindow(rootView: sheet, width: 420, height: 800)
            let ctrls = controlRects(in: host)
            check(ctrls.count == 3, "SpecimenDetailSheet(unlocked, inactive) has 3 controls (got \(ctrls.count))")
            if ctrls.count == 3 {
                checkMinTarget(ctrls[0].rect, "SpecimenDetailSheet.doneButton")
                sendClick(window: win, winPt: NSPoint(x: ctrls[1].rect.midX, y: ctrls[1].rect.midY))
                pump(host, steps: 10)
                check(calls.contains("hearCall"), "SpecimenDetailSheet.hearCallButton fires callback")
                sendClick(window: win, winPt: NSPoint(x: ctrls[2].rect.midX, y: ctrls[2].rect.midY))
                pump(host, steps: 10)
                check(calls.contains("select"), "SpecimenDetailSheet.selectCompanionButton fires callback")
            }
            win.close()

            calls.removeAll()
            let pinnedSheet = SpecimenDetailSheet(
                animal: animal, unlocked: true, isActive: true, isPinned: true,
                progress: PlayerProgress(), todayKey: "2026-12-29", perksEnabled: true,
                onHearCall: { calls.append("hearCall") },
                onSelectCompanion: { calls.append("select") },
                onFollowWorldAuto: { calls.append("auto") },
                onGoPlayGoal: { calls.append("go:\($0)") }
            )
            let (pWin, pHost) = makeTestWindow(rootView: pinnedSheet, width: 420, height: 800)
            let pCtrls = controlRects(in: pHost)
            check(pCtrls.count == 3, "SpecimenDetailSheet(pinned) has 3 enabled controls (got \(pCtrls.count))")
            if pCtrls.count == 3 {
                sendClick(window: pWin, winPt: NSPoint(x: pCtrls[2].rect.midX, y: pCtrls[2].rect.midY))
                pump(pHost, steps: 10)
                check(calls.contains("auto"), "SpecimenDetailSheet.followWorldAutoButton fires callback")
            }
            pWin.close()

            calls.removeAll()
            let lockedSheet = SpecimenDetailSheet(
                animal: animal, unlocked: false, isActive: false, isPinned: false,
                progress: PlayerProgress(), todayKey: "2026-12-29", perksEnabled: true,
                onHearCall: { calls.append("hearCall") },
                onSelectCompanion: { calls.append("select") },
                onFollowWorldAuto: { calls.append("auto") },
                onGoPlayGoal: { calls.append("go:\($0)") }
            )
            let (lWin, lHost) = makeTestWindow(rootView: lockedSheet, width: 420, height: 800)
            let lCtrls = controlRects(in: lHost)
            check(lCtrls.count == 2, "SpecimenDetailSheet(locked) has 2 controls (got \(lCtrls.count))")
            if lCtrls.count == 2 {
                sendClick(window: lWin, winPt: NSPoint(x: lCtrls[1].rect.midX, y: lCtrls[1].rect.midY))
                pump(lHost, steps: 10)
                check(calls.contains(where: { $0.hasPrefix("go:") }), "SpecimenDetailSheet.goPlayButton fires callback")
            }
            lWin.close()
        } else {
            check(false, "SpecimenDetailSheet fixture animal domino missing from SanctuaryCatalog")
        }

        // 4. WorldSelectView — curated & infinite chapters (including chapter bar height <= 80pt)
        withApp(setup: { $0.screen = .worldSelect }) { s, win, host, _ in
            let ctrls = controlRects(in: host)
            check(ctrls.count >= 3, "WorldSelect(curated) has >=3 controls")
            if ctrls.count >= 3 {
                checkMinTarget(ctrls[0].rect, "WorldSelect.homeButton")
                sendClick(window: win, winPt: NSPoint(x: ctrls[1].rect.midX, y: ctrls[1].rect.midY))
                pump(host, steps: 10)
                check(s.selectedWorld == .sunlitCatLoft, "WorldSelect.worldPicker switches to sunlitCatLoft")
                sendClick(window: win, winPt: NSPoint(x: ctrls[0].rect.midX, y: ctrls[0].rect.midY))
                pump(host, steps: 10)
                check(s.screen == .home, "WorldSelect.homeButton returns to .home")
            }
        }
        withApp(setup: { s in
            s.preferences.unlockAllStages = true
            s.screen = .worldSelect
        }) { s, win, host, _ in
            var scrollViews: [NSScrollView] = []
            findScrollViews(host, out: &scrollViews)
            if let chapterScroll = scrollViews.first {
                let h = chapterScroll.convert(chapterScroll.bounds, to: nil).height
                check(h <= 80.0, "WorldSelect(infinite) horizontal chapter bar height=\(h) <= 80")
            } else {
                check(false, "WorldSelect(infinite) expected horizontal chapter NSScrollView")
            }
            let ctrls = controlRects(in: host)
            guard ctrls.count >= 7 else {
                check(false, "WorldSelect(infinite) expected >=7 controls, got \(ctrls.count)")
                return
            }
            // Click +10 Ch pill ([5]) and verify chapter strip document width expands, then click Ch 4 ([4]) -> Stage 31
            let beforeDocW = scrollViews.first?.documentView?.bounds.width ?? 0
            sendClick(window: win, winPt: NSPoint(x: ctrls[5].rect.midX, y: ctrls[5].rect.midY))
            pump(host, steps: 20)
            let afterDocW = scrollViews.first?.documentView?.bounds.width ?? 0
            check(afterDocW > beforeDocW + 200, "WorldSelect(infinite) +10 Ch expands chapter strip (\(beforeDocW) -> \(afterDocW))")

            sendClick(window: win, winPt: NSPoint(x: ctrls[4].rect.midX, y: ctrls[4].rect.midY))
            pump(host, steps: 12)
            let afterCh4 = controlRects(in: host)
            if let stage31 = afterCh4.first(where: { $0.rect.minY < 450 && $0.rect.height > 80 }) {
                sendClick(window: win, winPt: NSPoint(x: stage31.rect.midX, y: stage31.rect.midY))
                pump(host, steps: 12)
                check(s.screen == .playing && s.engine.mode == .puzzle(stageId: 31), "WorldSelect(infinite) Ch 4 -> Stage 31 launches puzzle 31 (got \(s.engine.mode))")
            } else {
                check(false, "WorldSelect(infinite) could not locate Stage 31 card after clicking Ch 4")
            }
        }

        // 5. FieldGuideView — Home, World picker, Species Lore chip
        withApp(height: 1000, setup: { s in
            s.preferences.unlockAllStages = true
            s.screen = .fieldGuide
        }) { s, win, host, _ in
            let ctrls = controlRects(in: host)
            guard ctrls.count >= 4 else {
                check(false, "FieldGuide expected >=4 controls, got \(ctrls.count)")
                return
            }
            checkMinTarget(ctrls[0].rect, "FieldGuide.homeButton")
            sendClick(window: win, winPt: NSPoint(x: ctrls[1].rect.midX, y: ctrls[1].rect.midY))
            pump(host, steps: 10)
            check(s.selectedWorld == .sunlitCatLoft, "FieldGuide.worldPicker switches to sunlitCatLoft")
            @MainActor
            func ocrText(of host: NSView) -> String? {
                guard let bmp = host.bitmapImageRepForCachingDisplay(in: host.bounds) else { return nil }
                host.cacheDisplay(in: host.bounds, to: bmp)
                guard let img = bmp.cgImage else { return nil }
                let req = VNRecognizeTextRequest()
                req.recognitionLevel = .accurate
                req.usesLanguageCorrection = false
                try? VNImageRequestHandler(cgImage: img).perform([req])
                return (req.results ?? []).compactMap { $0.topCandidates(1).first?.string }.joined(separator: " ")
            }
            // Switch to Species Lore chip ([3]) and verify content unique to Species Lore appears
            sendClick(window: win, winPt: NSPoint(x: ctrls[3].rect.midX, y: ctrls[3].rect.midY))
            pump(host, steps: 20)
            if let txt = ocrText(of: host) {
                check(txt.localizedCaseInsensitiveContains("Ginger Tabby") || txt.localizedCaseInsensitiveContains("Sunlit Windowpane") || txt.localizedCaseInsensitiveContains("Visit in Sanctuary"), "FieldGuide.speciesLoreChip displays unique Species Lore content")
            } else {
                check(false, "FieldGuide.speciesLoreChip OCR capture failed")
            }
            // Switch back to Stage Notes chip ([2]) and verify Stage 11 note returns
            sendClick(window: win, winPt: NSPoint(x: ctrls[2].rect.midX, y: ctrls[2].rect.midY))
            pump(host, steps: 20)
            if let txt = ocrText(of: host) {
                check(txt.localizedCaseInsensitiveContains("The Slow-Blink Kiss") && !txt.localizedCaseInsensitiveContains("Ginger Tabby"), "FieldGuide.stageNotesChip restores Cats Stage Notes")
            } else {
                check(false, "FieldGuide.stageNotesChip OCR capture failed")
            }
            sendClick(window: win, winPt: NSPoint(x: ctrls[0].rect.midX, y: ctrls[0].rect.midY))
            pump(host, steps: 10)
            check(s.screen == .home, "FieldGuide.homeButton returns to .home")
        }

        // 6. Gameplay Portrait — Tip dismiss, HUD Home/Pause, Companion, Swap, 4 Boosters, Cancel Beam
        withApp(setup: { s in
            s.startPuzzle(stageId: 1)
            s.skipOpeningPan()
        }) { s, win, host, _ in
            let ctrls = controlRects(in: host)
            check(ctrls.count == 10, "Playing(tip) expected 10 controls, got \(ctrls.count)")
            if ctrls.count == 10 {
                sendClick(window: win, winPt: NSPoint(x: ctrls[3].rect.midX, y: ctrls[3].rect.midY))
                pump(host, steps: 12)
                check(s.activeMechanicTip == nil, "Playing.tipDismissButton clears mechanic tip")
            }
        }
        for (idx, name, checkFn) in [
            (1, "hudHome", { (s: AppState, _: [SoundEffectEvent]) in s.screen == .home }),
            (2, "hudPause", { (s: AppState, _: [SoundEffectEvent]) in s.isPaused }),
            (3, "companion", { (_: AppState, snd: [SoundEffectEvent]) in snd.contains { if case .animalCall = $0 { return true }; return false } }),
            (4, "swap", { (s: AppState, _: [SoundEffectEvent]) in s.engine.currentBubble == .color(.green) }),
            (5, "boosterBomb", { (s: AppState, _: [SoundEffectEvent]) in s.engine.equippedBooster == .bomb }),
            (6, "boosterRainbow", { (s: AppState, _: [SoundEffectEvent]) in s.engine.equippedBooster == .rainbow }),
            (7, "boosterLightning", { (s: AppState, _: [SoundEffectEvent]) in s.engine.equippedBooster == .rowLightning }),
            (8, "boosterBeam", { (s: AppState, _: [SoundEffectEvent]) in s.engine.equippedBooster == .beam }),
        ] as [(Int, String, (AppState, [SoundEffectEvent]) -> Bool)] {
            withApp(setup: { s in
                s.startPuzzle(stageId: 1)
                s.skipOpeningPan()
                s.activeMechanicTip = nil
                s.engine.debugSetComboCharge(GameEngine.beamChargeThreshold)
            }) { s, win, host, recorder in
                let ctrls = controlRects(in: host)
                guard idx < ctrls.count else {
                    check(false, "Playing.\(name) index \(idx) out of bounds")
                    return
                }
                checkMinTarget(ctrls[idx].rect, "Playing.\(name)")
                sendClick(window: win, winPt: NSPoint(x: ctrls[idx].rect.midX, y: ctrls[idx].rect.midY))
                pump(host, steps: 12)
                check(checkFn(s, recorder.sounds), "Playing.\(name) triggers expected action")
            }
        }
        withApp(setup: { s in
            s.startPuzzle(stageId: 1)
            s.skipOpeningPan()
            s.activeMechanicTip = nil
            s.engine.debugSetComboCharge(GameEngine.beamChargeThreshold)
            s.equipBeam()
        }) { s, win, host, _ in
            check(s.engine.equippedBooster == .beam, "Playing.cancelBoosterButton fixture arms the beam")
            let ctrls = controlRects(in: host)
            if ctrls.count >= 5 {
                checkMinTarget(ctrls[4].rect, "Playing.cancelBoosterButton")
                sendClick(window: win, winPt: NSPoint(x: ctrls[4].rect.midX, y: ctrls[4].rect.midY))
                pump(host, steps: 12)
                check(s.engine.equippedBooster == nil, "Playing.cancelBoosterButton clears armed beam")
            } else {
                check(false, "Playing.cancelBoosterButton expected >=5 controls, got \(ctrls.count)")
            }
        }

        // Wide tabletop left-wing companion button
        withApp(width: 960, height: 780, setup: { s in
            s.startPuzzle(stageId: 1)
            s.skipOpeningPan()
            s.activeMechanicTip = nil
        }) { _, win, host, recorder in
            let ctrls = controlRects(in: host)
            if ctrls.count >= 10 {
                sendClick(window: win, winPt: NSPoint(x: ctrls[9].rect.midX, y: ctrls[9].rect.midY))
                pump(host, steps: 10)
                check(recorder.sounds.contains { if case .animalCall = $0 { return true }; return false }, "PlayingWide.leftWingCompanionButton emits animalCall")
            } else {
                check(false, "PlayingWide expected 10 controls, got \(ctrls.count)")
            }
        }

        // 7. Pause Overlay (Endless so New Seed appears)
        for (idx, name, ok) in [
            (2, "pause.resume", { (s: AppState) in !s.isPaused }),
            (3, "pause.restart", { (s: AppState) in !s.isPaused && s.screen == .playing && s.engine.shotsFired == 0 }),
            (4, "pause.newSeed", { (s: AppState) in if case let .endless(seed) = s.engine.mode { return seed != 42 }; return false }),
            (5, "pause.home", { (s: AppState) in s.screen == .home }),
        ] {
            withApp(setup: { s in
                s.startEndless(seed: 42)
                s.isPaused = true
            }) { s, win, host, _ in
                let ctrls = controlRects(in: host)
                guard idx < ctrls.count else {
                    check(false, "Pause.\(name) index out of bounds")
                    return
                }
                checkMinTarget(ctrls[idx].rect, "Pause.\(name)")
                sendClick(window: win, winPt: NSPoint(x: ctrls[idx].rect.midX, y: ctrls[idx].rect.midY))
                pump(host, steps: 12)
                check(ok(s), "Pause.\(name) triggers expected action")
            }
        }

        // In-progress Endless run (shotsFired >= 1): HUD Home, Pause Restart, Pause New Seed present confirmation alerts
        withApp(setup: { s in
            s.startEndless(seed: 42)
            s.engine.setAimAngle(90.0 * .pi / 180.0)
            fireOneShot(s)
            s.saveActiveRunSnapshot()
            check(s.savedRunSnapshot != nil, "Playing(in-progress).hudHome fixture has a saved run")
        }) { s, win, host, _ in
            let ctrls = controlRects(in: host)
            if ctrls.count >= 2 {
                sendClick(window: win, winPt: NSPoint(x: ctrls[1].rect.midX, y: ctrls[1].rect.midY))
                pump(host, steps: 20)
                check(win.attachedSheet != nil && s.isConfirmingAction, "Playing(in-progress).hudHome presents Leave Game alert")
                guard confirmAlert(win, host, "Leave", "Playing(in-progress).hudHome") else { return }
                check(s.screen == .home && s.savedRunSnapshot == nil, "Playing(in-progress).hudHome alert Leave returns Home and discards the run (screen=\(s.screen))")
            } else {
                check(false, "Playing(in-progress) expected >=2 controls")
            }
        }
        for (idx, name, expectedLabel, confirmTitle, seedOk) in [
            (3, "Pause(in-progress).restart", "Restart Run alert", "Restart", { (seed: UInt64) in seed == 42 }),
            (4, "Pause(in-progress).newSeed", "Roll New Seed alert", "New Seed", { (seed: UInt64) in seed != 42 }),
        ] as [(Int, String, String, String, (UInt64) -> Bool)] {
            withApp(setup: { s in
                s.startEndless(seed: 42)
                s.engine.setAimAngle(90.0 * .pi / 180.0)
                fireOneShot(s)
                check(s.engine.shotsFired == 1, "\(name) fixture has 1 shot fired")
                s.isPaused = true
            }) { s, win, host, _ in
                let ctrls = controlRects(in: host)
                if idx < ctrls.count {
                    sendClick(window: win, winPt: NSPoint(x: ctrls[idx].rect.midX, y: ctrls[idx].rect.midY))
                    pump(host, steps: 20)
                    check(win.attachedSheet != nil && s.isConfirmingAction, "\(name) presents \(expectedLabel)")
                    guard confirmAlert(win, host, confirmTitle, name) else { return }
                    let seedMatches: Bool = {
                        if case let .endless(seed) = s.engine.mode { return seedOk(seed) }
                        return false
                    }()
                    check(
                        !s.isPaused && s.screen == .playing && s.engine.shotsFired == 0 && seedMatches && !s.isConfirmingAction,
                        "\(name) alert \(confirmTitle) starts a fresh run (mode=\(s.engine.mode), shots=\(s.engine.shotsFired), paused=\(s.isPaused), confirming=\(s.isConfirmingAction))"
                    )
                } else {
                    check(false, "\(name) index \(idx) out of bounds (\(ctrls.count))")
                }
            }
        }

        // 8. Win Overlay (Stage 1, Stage 10 world transition, Stage 30 Grand Finale + Always Notify)
        for (idx, name, ok) in [
            (2, "win1.nextStage", { (s: AppState) in s.engine.mode == .puzzle(stageId: 2) && s.screen == .playing }),
            (3, "win1.replay", { (s: AppState) in s.engine.mode == .puzzle(stageId: 1) && s.engine.status == .ready }),
            (4, "win1.fieldGuide", { (s: AppState) in s.screen == .fieldGuide }),
            (5, "win1.worlds", { (s: AppState) in s.screen == .worldSelect }),
        ] {
            withApp(setup: { forceStageWin(state: $0, stageId: 1) }) { s, win, host, _ in
                let ctrls = controlRects(in: host)
                guard idx < ctrls.count else {
                    check(false, "Win1.\(name) index out of bounds")
                    return
                }
                checkMinTarget(ctrls[idx].rect, "Win1.\(name)")
                sendClick(window: win, winPt: NSPoint(x: ctrls[idx].rect.midX, y: ctrls[idx].rect.midY))
                pump(host, steps: 12)
                check(ok(s), "Win1.\(name) triggers expected action")
            }
        }
        withApp(setup: { forceStageWin(state: $0, stageId: 10) }) { s, win, host, _ in
            let ctrls = controlRects(in: host)
            if ctrls.count >= 3 {
                checkMinTarget(ctrls[2].rect, "Win10.enterSunlitCatLoft")
                sendClick(window: win, winPt: NSPoint(x: ctrls[2].rect.midX, y: ctrls[2].rect.midY))
                pump(host, steps: 12)
                check(s.engine.mode == .puzzle(stageId: 11) && s.screen == .playing, "Win10.enterSunlitCatLoft launches Stage 11")
            } else {
                check(false, "Win10 expected >=3 controls, got \(ctrls.count)")
            }
        }
        for (idx, name, ok) in [
            (2, "win30.continueTo31", { (s: AppState, _: [URL]) in s.engine.mode == .puzzle(stageId: 31) && s.screen == .playing }),
            (3, "win30.visitSanctuary", { (s: AppState, _: [URL]) in s.screen == .sanctuary }),
            (7, "win30.notifyOnce", { (s: AppState, urls: [URL]) in s.preferences.packMilestoneChoice == .neverAsk && urls.contains { $0.absoluteString.contains("pack%3Dcurated-v1") } }),
            (8, "win30.always", { (s: AppState, urls: [URL]) in s.preferences.packMilestoneChoice == .alwaysAskOnPackEnd && urls.contains { $0.absoluteString.contains("pack%3Dcurated-v1") } }),
            (9, "win30.noThanks", { (s: AppState, urls: [URL]) in s.preferences.packMilestoneChoice == .neverAsk && urls.isEmpty }),
        ] {
            withApp(height: 1000, setup: { forceStageWin(state: $0, stageId: 30) }) { s, win, host, recorder in
                let ctrls = controlRects(in: host)
                guard idx < ctrls.count else {
                    check(false, "Win30.\(name) index out of bounds (\(ctrls.count))")
                    return
                }
                checkMinTarget(ctrls[idx].rect, "Win30.\(name)")
                sendClick(window: win, winPt: NSPoint(x: ctrls[idx].rect.midX, y: ctrls[idx].rect.midY))
                pump(host, steps: 12)
                check(ok(s, recorder.urls), "Win30.\(name) triggers expected action (mile=\(s.preferences.packMilestoneChoice), urls=\(recorder.urls.count))")
            }
        }
        // Stage 30 with packMilestoneChoice = .alwaysAskOnPackEnd -> Notify Pack Complete button
        withApp(height: 1000, setup: { s in
            s.preferences.packMilestoneChoice = .alwaysAskOnPackEnd
            forceStageWin(state: s, stageId: 30)
        }) { _, win, host, recorder in
            let ctrls = controlRects(in: host)
            if let notifyCtrl = ctrls.last {
                checkMinTarget(notifyCtrl.rect, "Win30(always).notifyPackComplete")
                sendClick(window: win, winPt: NSPoint(x: notifyCtrl.rect.midX, y: notifyCtrl.rect.midY))
                pump(host, steps: 12)
                check(recorder.urls.contains { $0.absoluteString.contains("pack%3Dcurated-v1") }, "Win30(always).notifyPackComplete emits pack=curated-v1 mailto URL")
            } else {
                check(false, "Win30(always) expected notify button")
            }
        }

        // 9. Loss Overlay (Puzzle Care Package + Endless New Seed)
        for (idx, name, ok) in [
            (2, "loss.carePackage", { (s: AppState) in s.engine.status == .ready && (s.engine.remainingShotBudget ?? 0) > 32 }),
            (3, "loss.tryAgain", { (s: AppState) in s.engine.status == .ready && s.engine.shotsFired == 0 }),
            (4, "loss.worlds", { (s: AppState) in s.screen == .worldSelect }),
            (5, "loss.home", { (s: AppState) in s.screen == .home }),
        ] {
            withApp(setup: { forceStageLoss(state: $0, stageId: 1) }) { s, win, host, _ in
                let ctrls = controlRects(in: host)
                guard idx < ctrls.count else {
                    check(false, "Loss.\(name) index out of bounds")
                    return
                }
                checkMinTarget(ctrls[idx].rect, "Loss.\(name)")
                sendClick(window: win, winPt: NSPoint(x: ctrls[idx].rect.midX, y: ctrls[idx].rect.midY))
                pump(host, steps: 12)
                check(ok(s), "Loss.\(name) triggers expected action")
            }
        }
        withApp(setup: { s in
            s.startEndless(seed: 42)
            var cells: [HexCoord: BubbleKind] = [HexCoord(row: 0, col: 0): .color(.blue)]
            for r in 0..<HexGrid.dangerRow {
                cells[HexCoord(row: r, col: 5)] = .stone
            }
            let lossGrid = HexGrid(parityOffset: 0, ceilingDropOffset: 0, cells: cells)
            let snap = SavedRunSnapshot(
                mode: .endless(seed: 42), endlessWorld: .redPandaGrove, companionTrait: nil,
                grid: lossGrid, rng: DeterministicRNG(seed: 42),
                currentBubble: .color(.red), nextBubble: .color(.blue), upcomingBubble: .color(.green),
                aimAngleRadians: .pi * 0.5, score: 120, comboCount: 0, comboCharge: 0,
                shotsFired: 1, shotsUntilCeilingDrop: 12, missesUntilRowPush: 1,
                poppedCount: 0, droppedCount: 0, bankShotCount: 0, endlessRowsPushed: 0,
                remainingLanternCoords: [], cameraTopRow: 0.0
            )
            s.engine = GameEngine(snapshot: snap)
            s.displayCameraTopRow = s.engine.cameraTopRow
            s.engine.setAimAngle(90.0 * .pi / 180.0)
            s.fireCurrentBubble()
            for _ in 0..<120 {
                s.stepSimulation(dt: 1.0 / 60.0)
                if s.engine.status == .lost { break }
            }
        }) { s, win, host, _ in
            let ctrls = controlRects(in: host)
            if ctrls.count >= 4 {
                checkMinTarget(ctrls[3].rect, "Loss(endless).newSeed")
                sendClick(window: win, winPt: NSPoint(x: ctrls[3].rect.midX, y: ctrls[3].rect.midY))
                pump(host, steps: 12)
                if case let .endless(seed) = s.engine.mode {
                    check(s.engine.status == .ready && seed != 42, "Loss(endless).newSeed starts fresh seed (got \(seed))")
                } else {
                    check(false, "Loss(endless).newSeed stayed in endless mode (got \(s.engine.mode))")
                }
            } else {
                check(false, "Loss(endless) expected >=4 controls, got \(ctrls.count)")
            }
        }

        if !failures.isEmpty {
            try uiFail("Interactive button verification failed (\(failures.count) issue(s)):\n- " + failures.joined(separator: "\n- "))
        }
        print("PASS verify-interactive-buttons-all-screens")
    }
}
