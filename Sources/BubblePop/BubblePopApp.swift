import SwiftUI
#if canImport(BubbleCore)
import BubbleCore
#endif

#if os(macOS)
import AppKit
#endif

@main
struct BubblePopApp: App {
    @StateObject private var appState = AppState()
    private let soundEngine = SoundEffectsEngine()
    private let haptics = HapticsController()

    init() {
        #if os(macOS)
        Self.handleScreenshotIfRequested()
        #endif
    }

    var body: some Scene {
        #if os(macOS)
        Window("Bubble Pop", id: "main") {
            rootView
        }
        .defaultSize(width: 480, height: 880)
        #else
        WindowGroup {
            rootView
        }
        #endif
    }

    private var rootView: some View {
        ContentView(appState: appState)
            .onAppear {
                appState.onSoundEvent = { [soundEngine] event in
                    soundEngine.play(event)
                }
                appState.onSoundEnabledChanged = { [soundEngine] enabled in
                    if !enabled {
                        soundEngine.stop()
                    }
                }
                appState.onHapticEvent = { [haptics] event in
                    haptics.play(event)
                }
            }
    }

    #if os(macOS)
    @MainActor
    private static func handleScreenshotIfRequested() {
        let args = CommandLine.arguments
        guard let flagIndex = args.firstIndex(of: "--screenshot") else { return }
        guard flagIndex + 1 < args.count, !args[flagIndex + 1].isEmpty, !args[flagIndex + 1].hasPrefix("--") else {
            fputs("Usage: BubblePop --screenshot <file.png> [--screen home|worlds|play|settings]\n", stderr)
            Foundation.exit(2)
        }
        let destination = URL(fileURLWithPath: args[flagIndex + 1])

        let screenArg: String
        if let screenIdx = args.firstIndex(of: "--screen"), screenIdx + 1 < args.count {
            screenArg = args[screenIdx + 1]
        } else {
            screenArg = "play"
        }

        _ = NSApplication.shared
        NSApp.setActivationPolicy(.prohibited)

        // Isolated ephemeral defaults so --screenshot is deterministic regardless of local player state.
        let suiteName = "local.bubblepop.screenshot.\(ProcessInfo.processInfo.processIdentifier)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defaults.removePersistentDomain(forName: suiteName)
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let state = AppState(userDefaults: defaults, initialScreen: .home)
        switch screenArg {
        case "home": state.screen = .home
        case "worlds": state.screen = .worldSelect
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

        for _ in 0..<60 {
            host.layoutSubtreeIfNeeded()
            host.displayIfNeeded()
            RunLoop.main.run(until: Date().addingTimeInterval(0.002))
        }

        guard let bitmap = host.bitmapImageRepForCachingDisplay(in: host.bounds) else {
            fputs("Failed to capture UI bitmap.\n", stderr)
            Foundation.exit(1)
        }
        host.cacheDisplay(in: host.bounds, to: bitmap)
        guard let png = bitmap.representation(using: .png, properties: [:]) else {
            fputs("Failed to encode PNG screenshot.\n", stderr)
            Foundation.exit(1)
        }

        do {
            try FileManager.default.createDirectory(
                at: destination.deletingLastPathComponent(),
                withIntermediateDirectories: true
            )
            try png.write(to: destination)
            window.close()
            Foundation.exit(0)
        } catch {
            fputs("Failed to write screenshot: \(error)\n", stderr)
            Foundation.exit(1)
        }
    }
    #endif
}
