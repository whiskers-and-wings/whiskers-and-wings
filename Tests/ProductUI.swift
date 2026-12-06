import AppKit
import SwiftUI
import Vision

// Standalone offscreen macOS snapshot + Vision OCR check across Home, Worlds,
// Gameplay (Light, Dark, Stone/World 2, iPad Landscape), Settings, and Large Text.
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

        let suiteName = "local.bubblepop.productui.ephemeral"
        let defaults = UserDefaults(suiteName: suiteName)!
        defaults.removePersistentDomain(forName: suiteName)
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let cases: [UICase] = [
            UICase(
                name: "home-portrait-light",
                width: 393, height: 780, large: false, dark: false,
                setup: { state in state.screen = .home },
                expectedLabels: ["Bubble Pop", "Play Stage 1", "Worlds", "Endless Arcade", "Settings"]
            ),
            UICase(
                name: "worlds-portrait-dark",
                width: 393, height: 780, large: false, dark: true,
                setup: { state in
                    state.selectedWorld = .coastalGlass
                    state.screen = .worldSelect
                },
                expectedLabels: ["Coastal Glass", "Stage 1", "First Ripple"]
            ),
            UICase(
                name: "play-stage1-light",
                width: 393, height: 780, large: false, dark: false,
                setup: { state in
                    state.startPuzzle(stageId: 1)
                    state.engine.setAimAngle(126.0 * .pi / 180.0)
                },
                expectedLabels: ["Stage 1", "First Ripple", "Score", "Swap"]
            ),
            UICase(
                name: "play-stage11-stone-dark",
                width: 393, height: 780, large: false, dark: true,
                setup: { state in
                    state.startPuzzle(stageId: 11)
                    state.engine.setAimAngle(54.0 * .pi / 180.0)
                },
                expectedLabels: ["Stage 11", "First Iron", "Score", "Swap"]
            ),
            UICase(
                name: "play-ipad-cosmos-dark",
                width: 1024, height: 768, large: false, dark: true,
                setup: { state in
                    state.startPuzzle(stageId: 21)
                    state.engine.setAimAngle(118.0 * .pi / 180.0)
                },
                expectedLabels: ["Stage 21", "Orbit Ring", "Score", "Swap"]
            ),
            UICase(
                name: "settings-light",
                width: 393, height: 780, large: false, dark: false,
                setup: { state in state.screen = .settings },
                expectedLabels: ["Settings", "Sound Effects", "Colorblind Symbols", "Unlock All Stages"]
            ),
            UICase(
                name: "home-large-text",
                width: 393, height: 960, large: true, dark: false,
                setup: { state in state.screen = .home },
                expectedLabels: ["Bubble Pop", "Play Stage 1", "Endless Arcade"]
            ),
        ]

        for item in cases {
            let state = AppState(userDefaults: defaults, initialScreen: .home)
            item.setup(state)

            let host = NSHostingView(
                rootView: ContentView(appState: state)
                    .preferredColorScheme(item.dark ? .dark : .light)
                    .dynamicTypeSize(item.large ? .accessibility2 : .large)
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
                        domain: "BubblePop.UI",
                        code: 1,
                        userInfo: [NSLocalizedDescriptionKey: "Missing expected label '\(expected)' in \(item.name). Visible:\n\(labels)"]
                    )
                }
            }

            window.close()
            print("PASS \(item.name) (\(item.dark ? "Dark" : "Light"))")
        }
    }
}
