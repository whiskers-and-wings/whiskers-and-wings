import AppKit
import SwiftUI
import Vision

// Standalone offscreen macOS snapshot + Vision OCR check across Home, Field Guide, Worlds,
// Gameplay (Red Panda Grove, Sunlit Cat Loft, Songbird Canopy iPad, Daily), Settings, and Large Text (.accessibility3).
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

        let suiteName = "local.whiskersandwings.productui.ephemeral"
        let defaults = UserDefaults(suiteName: suiteName)!
        defaults.removePersistentDomain(forName: suiteName)
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let cases: [UICase] = [
            UICase(
                name: "home-portrait-light",
                width: 393, height: 820, large: false, dark: false,
                setup: { state in state.screen = .home },
                expectedLabels: ["Whiskers & Wings", "Play Stage 1", "Daily Challenge", "Field Guide", "Worlds & Stages", "Endless Arcade", "Settings"]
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
                    state.engine.setAimAngle(126.0 * .pi / 180.0)
                },
                expectedLabels: ["Stage 1", "Bamboo Sprouts", "Score", "Swap", "250"]
            ),
            UICase(
                name: "play-stage2-lantern-rescue-light",
                width: 393, height: 820, large: false, dark: false,
                setup: { state in
                    state.startPuzzle(stageId: 2)
                    state.engine.setAimAngle(124.0 * .pi / 180.0)
                },
                expectedLabels: ["Stage 2", "Mossy Fork", "Lanterns", "Firefly Lantern Rescue", "Swap"]
            ),
            UICase(
                name: "play-stage18-cat-loft-dark",
                width: 393, height: 820, large: false, dark: true,
                setup: { state in
                    state.startPuzzle(stageId: 18)
                    state.engine.setAimAngle(54.0 * .pi / 180.0)
                },
                expectedLabels: ["Stage 18", "Feather Toy", "Score", "Swap", "250"]
            ),
            UICase(
                name: "play-stage30-songbird-ipad",
                width: 1024, height: 768, large: false, dark: true,
                setup: { state in
                    state.startPuzzle(stageId: 30)
                    state.engine.setAimAngle(118.0 * .pi / 180.0)
                },
                expectedLabels: ["Stage 30", "Grand Aviary", "STAGE GOAL", "SANCTUARY QUEST", "Score", "Swap", "250"]
            ),
            UICase(
                name: "play-daily-dark",
                width: 393, height: 820, large: false, dark: true,
                setup: { state in
                    state.startDailyChallenge(dateKey: "2026-12-05")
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
        ]

        for item in cases {
            defaults.removePersistentDomain(forName: suiteName)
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
    }
}
