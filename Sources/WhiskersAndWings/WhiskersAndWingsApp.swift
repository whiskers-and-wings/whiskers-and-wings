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

    init() {
        #if os(macOS)
        Self.handleScreenshotIfRequested()
        #endif
        #if DEBUG && !os(macOS)
        if let state = Self.makeDebugScreenshotStateIfRequested() {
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
                soundEngine.pauseForBackground()
            }
            .onChange(of: scenePhase) { _, phase in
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
    private static func makeDebugScreenshotStateIfRequested() -> AppState? {
        let args = CommandLine.arguments
        guard let idx = args.firstIndex(of: "-screenshot-preset"), idx + 1 < args.count else {
            return nil
        }
        let preset = args[idx + 1]
        let suiteName = "local.whiskersandwings.simshot.\(preset)"
        let defaults = UserDefaults(suiteName: suiteName)!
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
