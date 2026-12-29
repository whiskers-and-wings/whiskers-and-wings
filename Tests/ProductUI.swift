import AppKit
import SwiftUI
import Vision
@testable import WhiskersCore

// Standalone offscreen macOS snapshot + Vision OCR suite (19 cases) covering Home, My Sanctuary (wide & portrait),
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
    }
}
