import SwiftUI
#if canImport(WhiskersCore)
import WhiskersCore
#endif

#if os(macOS)
import AppKit
#endif

@main
struct WhiskersAndWingsApp: App {
    @StateObject private var appState = AppState()
    @Environment(\.scenePhase) private var scenePhase
    private let soundEngine = SoundEffectsEngine()
    private let haptics = HapticsController()
    #if DEBUG && !os(macOS)
    private let isUITestSession: Bool
    #endif

    init() {
        #if os(macOS)
        Self.handleScreenshotIfRequested()
        #endif
        #if DEBUG && !os(macOS)
        self.isUITestSession = CommandLine.arguments.contains("-uitest-preset")
        if let state = Self.makeDebugUITestStateIfRequested() ?? Self.makeDebugScreenshotStateIfRequested() {
            _appState = StateObject(wrappedValue: state)
        }
        #endif
    }

    var body: some Scene {
        #if os(macOS)
        Window("Whiskers & Wings", id: "main") {
            rootView
        }
        .defaultSize(width: 960, height: 780)
        #else
        WindowGroup {
            rootView
        }
        #endif
    }

    private var rootView: some View {
        ContentView(appState: appState)
            .onAppear {
                appState.refreshTodayKey()
                #if DEBUG && !os(macOS)
                if isUITestSession { return }
                #endif
                appState.onSoundEvent = { [soundEngine] event in
                    soundEngine.play(event)
                }
                appState.onAmbientChanged = { [soundEngine] enabled, world, sfxEnabled in
                    soundEngine.setAmbient(enabled: enabled, world: world, sfxEnabled: sfxEnabled)
                }
                appState.onHapticEvent = { [haptics] event in
                    haptics.play(event)
                }
                soundEngine.setAmbient(
                    enabled: appState.preferences.ambientEnabled,
                    world: appState.activeWorldTheme,
                    sfxEnabled: appState.preferences.soundEnabled
                )
                soundEngine.resumeIfNeeded()
            }
            .onDisappear {
                appState.saveActiveRunSnapshot()
                #if DEBUG && !os(macOS)
                if isUITestSession { return }
                #endif
                soundEngine.pauseForBackground()
            }
            .onChange(of: scenePhase) { _, phase in
                #if DEBUG && !os(macOS)
                if isUITestSession {
                    if phase == .active {
                        appState.refreshTodayKey()
                    } else {
                        appState.saveActiveRunSnapshot()
                    }
                    return
                }
                #endif
                switch phase {
                case .active:
                    appState.refreshTodayKey()
                    soundEngine.setAmbient(
                        enabled: appState.preferences.ambientEnabled,
                        world: appState.activeWorldTheme,
                        sfxEnabled: appState.preferences.soundEnabled
                    )
                    soundEngine.resumeIfNeeded()
                case .inactive, .background:
                    appState.saveActiveRunSnapshot()
                    soundEngine.pauseForBackground()
                @unknown default:
                    break
                }
            }
            .onReceive(
                NotificationCenter.default.publisher(for: .NSCalendarDayChanged)
                    .receive(on: RunLoop.main)
            ) { _ in
                appState.refreshTodayKey()
            }
    }

    #if DEBUG && !os(macOS)
    @MainActor
    private static func makeDebugUITestStateIfRequested() -> AppState? {
        let args = CommandLine.arguments
        guard let idx = args.firstIndex(of: "-uitest-preset") else {
            return nil
        }
        guard idx + 1 < args.count, !args[idx + 1].isEmpty, !args[idx + 1].hasPrefix("-") else {
            preconditionFailure("Invalid or missing -uitest-preset value")
        }
        let preset = args[idx + 1]
        let suiteName = "local.whiskersandwings.uitest"
        guard let defaults = UserDefaults(suiteName: suiteName) else {
            preconditionFailure("Unable to initialize UserDefaults suite \(suiteName)")
        }
        defaults.removePersistentDomain(forName: suiteName)
        let state = AppState(userDefaults: defaults, initialScreen: .home)
        state.enableVoiceOverAnnouncements = false
        state.preferences.soundEnabled = false
        state.preferences.ambientEnabled = false
        state.preferences.hapticsEnabled = false
        state.reduceMotionEnabled = true
        state.savePreferences()

        func makeStage30Win(milestoneChoice: PackMilestoneChoice) {
            state.preferences.unlockAllStages = true
            state.preferences.packMilestoneChoice = milestoneChoice
            state.savePreferences()
            state.startPuzzle(stageId: 30)
            state.skipOpeningPan()
            state.activeMechanicTip = nil
            let winGrid = HexGrid(
                parityOffset: 0,
                ceilingDropOffset: 0,
                cells: [
                    HexCoord(row: 0, col: 4): .color(.red),
                    HexCoord(row: 0, col: 5): .color(.red),
                ]
            )
            let winSnap = SavedRunSnapshot(
                mode: .puzzle(stageId: 30),
                endlessWorld: .songbirdCanopy,
                companionTrait: nil,
                grid: winGrid,
                rng: DeterministicRNG(seed: 1),
                currentBubble: .color(.red),
                nextBubble: .color(.red),
                upcomingBubble: .color(.red),
                aimAngleRadians: .pi * 0.5,
                score: 0,
                comboCount: 0,
                comboCharge: 0,
                shotsFired: 0,
                shotsUntilCeilingDrop: 12,
                missesUntilRowPush: 0,
                poppedCount: 0,
                droppedCount: 0,
                bankShotCount: 0,
                endlessRowsPushed: 0,
                remainingLanternCoords: [],
                cameraTopRow: 0.0,
                shotsRemaining: 10
            )
            state.engine = GameEngine(snapshot: winSnap)
            state.displayCameraTopRow = state.engine.cameraTopRow
            if let targetAngle = Ballistics.aimAngle(from: state.engine.worldLauncherOrigin, toward: state.engine.grid.center(for: HexCoord(row: 0, col: 4))) {
                state.engine.setAimAngle(targetAngle)
            }
            state.fireCurrentBubble()
            for _ in 0..<120 {
                state.stepSimulation(dt: 1.0 / 60.0)
                if state.engine.status == .won { break }
            }
            state.skipWinFinale()
        }

        switch preset {
        case "home-clean":
            state.screen = .home
        case "home-with-resume":
            state.startPuzzle(stageId: 1)
            state.skipOpeningPan()
            state.activeMechanicTip = nil
            state.fireCurrentBubble()
            for _ in 0..<120 {
                state.stepSimulation(dt: 1.0 / 60.0)
                if state.engine.status == .ready { break }
            }
            state.saveActiveRunSnapshot()
            state.screen = .home
        case "sanctuary-unlocked":
            state.preferences.unlockAllStages = true
            state.savePreferences()
            if let domino = SanctuaryCatalog.animal(id: "domino") {
                state.selectCompanion(domino)
            }
            state.selectedWorld = .sunlitCatLoft
            state.screen = .sanctuary
        case "sanctuary-mixed":
            state.selectedWorld = .redPandaGrove
            state.screen = .sanctuary
        case "worlds-infinite":
            state.preferences.unlockAllStages = true
            state.savePreferences()
            state.selectedWorld = .redPandaGrove
            state.screen = .worldSelect
        case "play-stage1-boosters":
            state.startPuzzle(stageId: 1)
            state.skipOpeningPan()
            state.activeMechanicTip = nil
            let snap = SavedRunSnapshot(
                mode: state.engine.mode,
                endlessWorld: state.engine.worldTheme,
                companionTrait: state.engine.companionTrait,
                grid: state.engine.grid,
                rng: state.engine.rng,
                currentBubble: state.engine.currentBubble,
                nextBubble: state.engine.nextBubble,
                upcomingBubble: state.engine.upcomingBubble,
                aimAngleRadians: state.engine.aimAngleRadians,
                score: state.engine.score,
                comboCount: state.engine.comboCount,
                comboCharge: GameEngine.beamChargeThreshold,
                shotsFired: state.engine.shotsFired,
                shotsUntilCeilingDrop: state.engine.shotsUntilCeilingDrop,
                missesUntilRowPush: state.engine.missesUntilRowPush,
                poppedCount: state.engine.poppedCount,
                droppedCount: state.engine.droppedCount,
                bankShotCount: state.engine.bankShotCount,
                endlessRowsPushed: state.engine.endlessRowsPushed,
                remainingLanternCoords: Array(state.engine.remainingLanternCoords),
                cameraTopRow: state.engine.cameraTopRow,
                shotsRemaining: state.engine.remainingShotBudget,
                popStreakCharge: GameEngine.beamChargeThreshold,
                freeBeamReady: true
            )
            state.engine = GameEngine(snapshot: snap)
            state.displayCameraTopRow = state.engine.cameraTopRow
        case "play-in-progress-endless":
            state.startEndless(seed: 42)
            state.activeMechanicTip = nil
            state.engine.setAimAngle(90.0 * .pi / 180.0)
            state.fireCurrentBubble()
            for _ in 0..<120 {
                state.stepSimulation(dt: 1.0 / 60.0)
                if state.engine.status == .ready { break }
            }
        case "win-stage30":
            makeStage30Win(milestoneChoice: .unasked)
        case "win-stage30-always":
            makeStage30Win(milestoneChoice: .alwaysAskOnPackEnd)
        case "loss-care-package":
            state.preferences.adaptiveAssistsEnabled = true
            state.savePreferences()
            state.progress.recordStageLoss(stageId: 1)
            state.progress.recordStageLoss(stageId: 1)
            state.saveProgress()
            state.startPuzzle(stageId: 1)
            state.skipOpeningPan()
            state.activeMechanicTip = nil
            let lossGrid = HexGrid(
                parityOffset: 0,
                ceilingDropOffset: 0,
                cells: [
                    HexCoord(row: 0, col: 0): .color(.blue),
                    HexCoord(row: 0, col: 1): .color(.green),
                ]
            )
            let lossSnap = SavedRunSnapshot(
                mode: .puzzle(stageId: 1),
                endlessWorld: .redPandaGrove,
                companionTrait: nil,
                grid: lossGrid,
                rng: DeterministicRNG(seed: 1),
                currentBubble: .color(.red),
                nextBubble: .color(.blue),
                upcomingBubble: .color(.green),
                aimAngleRadians: .pi * 0.5,
                score: 0,
                comboCount: 0,
                comboCharge: 0,
                shotsFired: 0,
                shotsUntilCeilingDrop: 12,
                missesUntilRowPush: 0,
                poppedCount: 0,
                droppedCount: 0,
                bankShotCount: 0,
                endlessRowsPushed: 0,
                remainingLanternCoords: [],
                cameraTopRow: 0.0,
                shotsRemaining: 1
            )
            state.engine = GameEngine(snapshot: lossSnap)
            state.displayCameraTopRow = state.engine.cameraTopRow
            state.engine.setAimAngle(90.0 * .pi / 180.0)
            state.fireCurrentBubble()
            for _ in 0..<120 {
                state.stepSimulation(dt: 1.0 / 60.0)
                if state.engine.status == .lost { break }
            }
        case "loss-endless":
            state.startEndless(seed: 42)
            state.activeMechanicTip = nil
            var cells: [HexCoord: BubbleKind] = [HexCoord(row: 0, col: 0): .color(.blue)]
            for r in 0..<HexGrid.dangerRow {
                cells[HexCoord(row: r, col: 5)] = .stone
            }
            let lossGrid = HexGrid(parityOffset: 0, ceilingDropOffset: 0, cells: cells)
            let lossSnap = SavedRunSnapshot(
                mode: .endless(seed: 42),
                endlessWorld: .redPandaGrove,
                companionTrait: nil,
                grid: lossGrid,
                rng: DeterministicRNG(seed: 42),
                currentBubble: .color(.red),
                nextBubble: .color(.blue),
                upcomingBubble: .color(.green),
                aimAngleRadians: .pi * 0.5,
                score: 120,
                comboCount: 0,
                comboCharge: 0,
                shotsFired: 1,
                shotsUntilCeilingDrop: 12,
                missesUntilRowPush: 1,
                poppedCount: 0,
                droppedCount: 0,
                bankShotCount: 0,
                endlessRowsPushed: 0,
                remainingLanternCoords: [],
                cameraTopRow: 0.0
            )
            state.engine = GameEngine(snapshot: lossSnap)
            state.displayCameraTopRow = state.engine.cameraTopRow
            state.engine.setAimAngle(90.0 * .pi / 180.0)
            state.fireCurrentBubble()
            for _ in 0..<120 {
                state.stepSimulation(dt: 1.0 / 60.0)
                if state.engine.status == .lost { break }
            }
        default:
            preconditionFailure("Unknown -uitest-preset value: \(preset)")
        }
        return state
    }

    @MainActor
    private static func makeDebugScreenshotStateIfRequested() -> AppState? {
        let args = CommandLine.arguments
        guard let idx = args.firstIndex(of: "-screenshot-preset"), idx + 1 < args.count else {
            return nil
        }
        let preset = args[idx + 1]
        let suiteName = "local.whiskersandwings.simshot.\(preset)"
        guard let defaults = UserDefaults(suiteName: suiteName) else {
            preconditionFailure("Unable to initialize UserDefaults suite \(suiteName)")
        }
        defaults.removePersistentDomain(forName: suiteName)
        let state = AppState(userDefaults: defaults, initialScreen: .home)
        state.enableVoiceOverAnnouncements = false
        state.preferences.soundEnabled = false
        state.preferences.ambientEnabled = false
        state.progress.seenMechanicTips = Set(MechanicTip.allCases)

        switch preset {
        case "home":
            state.progress.recordStageWin(stageId: 1, score: 1650, stars: 3)
            state.progress.recordStageWin(stageId: 2, score: 1920, stars: 3)
            state.progress.recordStageWin(stageId: 3, score: 2150, stars: 3)
            state.progress.recordDailyWin(dateKey: "2026-12-03", score: 2400)
            state.progress.recordDailyWin(dateKey: "2026-12-04", score: 2650)
            state.progress.recordDailyWin(dateKey: "2026-12-05", score: 2890)
            state.screen = .home
        case "play-stage1":
            state.startPuzzle(stageId: 1)
            state.activeMechanicTip = nil
            state.engine.setAimAngle(126.0 * .pi / 180.0)
        case "play-stage2-rescue":
            state.startPuzzle(stageId: 2)
            state.activeMechanicTip = nil
            state.engine.setAimAngle(124.0 * .pi / 180.0)
        case "play-stage18-cat-loft":
            state.preferences.unlockAllStages = true
            state.startPuzzle(stageId: 18)
            state.activeMechanicTip = nil
            state.engine.setAimAngle(54.0 * .pi / 180.0)
        case "play-stage30-songbird":
            state.preferences.unlockAllStages = true
            state.startPuzzle(stageId: 30)
            state.activeMechanicTip = nil
            state.engine.setAimAngle(118.0 * .pi / 180.0)
        case "play-super-beam":
            state.progress.stageWinStreak = GameEngine.superBeamStreakThreshold
            state.startPuzzle(stageId: 5)
            state.activeMechanicTip = nil
            state.equipSuperBeam()
            state.engine.setAimAngle(90.0 * .pi / 180.0)
        case "sanctuary":
            state.preferences.unlockAllStages = true
            state.selectedWorld = .redPandaGrove
            state.screen = .sanctuary
        case "field-guide":
            state.progress.recordStageWin(stageId: 1, score: 1500, stars: 3)
            state.progress.recordStageWin(stageId: 2, score: 1800, stars: 3)
            state.progress.recordStageWin(stageId: 3, score: 2100, stars: 3)
            state.progress.recordStageWin(stageId: 4, score: 2250, stars: 3)
            state.selectedWorld = .redPandaGrove
            state.screen = .fieldGuide
        default:
            return nil
        }
        return state
    }
    #endif

    #if os(macOS)
    @MainActor
    private static func handleScreenshotIfRequested() {
        let args = CommandLine.arguments
        guard let flagIndex = args.firstIndex(of: "--screenshot") else { return }
        guard flagIndex + 1 < args.count, !args[flagIndex + 1].isEmpty, !args[flagIndex + 1].hasPrefix("--") else {
            fputs("Usage: WhiskersAndWings --screenshot <file.png> [--screen home|worlds|guide|play|settings]\n", stderr)
            Foundation.exit(2)
        }
        let destination = URL(fileURLWithPath: args[flagIndex + 1])

        let screenArg: String
        if let screenIdx = args.firstIndex(of: "--screen"), screenIdx + 1 < args.count {
            screenArg = args[screenIdx + 1]
        } else {
            screenArg = "play"
        }

        let code = renderScreenshot(destination: destination, screenArg: screenArg)
        Foundation.exit(code)
    }

    @MainActor
    private static func renderScreenshot(destination: URL, screenArg: String) -> Int32 {
        _ = NSApplication.shared
        NSApp.setActivationPolicy(.prohibited)

        // Pure in-memory UserDefaults so --screenshot never writes a plist to ~/Library/Preferences/.
        let defaults = EphemeralUserDefaults()

        let state = AppState(userDefaults: defaults, initialScreen: .home)
        state.enableVoiceOverAnnouncements = false
        switch screenArg {
        case "home": state.screen = .home
        case "worlds": state.screen = .worldSelect
        case "guide":
            state.progress.recordStageWin(stageId: 1, score: 1500, stars: 3)
            state.progress.recordStageWin(stageId: 2, score: 1800, stars: 3)
            state.screen = .fieldGuide
        case "settings": state.screen = .settings
        default: state.startPuzzle(stageId: 1)
        }

        let host = NSHostingView(rootView: ContentView(appState: state))
        let window = NSWindow(
            contentRect: NSRect(x: -20000, y: -20000, width: 480, height: 880),
            styleMask: .borderless,
            backing: .buffered,
            defer: false
        )
        window.isReleasedWhenClosed = false
        window.backgroundColor = .windowBackgroundColor
        window.contentView = host
        window.orderFront(nil)
        defer { window.close() }

        for _ in 0..<60 {
            host.layoutSubtreeIfNeeded()
            host.displayIfNeeded()
            RunLoop.main.run(until: Date().addingTimeInterval(0.002))
        }

        guard let bitmap = host.bitmapImageRepForCachingDisplay(in: host.bounds) else {
            fputs("Failed to capture UI bitmap.\n", stderr)
            return 1
        }
        host.cacheDisplay(in: host.bounds, to: bitmap)
        guard let png = bitmap.representation(using: .png, properties: [:]) else {
            fputs("Failed to encode PNG screenshot.\n", stderr)
            return 1
        }

        do {
            try FileManager.default.createDirectory(
                at: destination.deletingLastPathComponent(),
                withIntermediateDirectories: true
            )
            try png.write(to: destination)
            return 0
        } catch {
            fputs("Failed to write screenshot: \(error)\n", stderr)
            return 1
        }
    }
    #endif
}
