import AppKit
import SwiftUI
import Vision

// Standalone offscreen macOS snapshot + Vision OCR check across Light/Dark,
// narrow/wide windows, and Accessibility Large Text (adapted from still-soundscapes).
@main
struct ProductUI {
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

        let cases: [(name: String, width: Double, height: Double, large: Bool, dark: Bool)] = [
            ("393-portrait-light", 393, 752, false, false),
            ("393-portrait-dark", 393, 752, false, true),
            ("1024-wide-light", 1024, 768, false, false),
            ("393-large-text", 393, 900, true, false),
        ]

        for item in cases {
            let host = NSHostingView(
                rootView: ContentView()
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

            for expected in ["Bubble Pop", "Classic Bubble Shooter"] {
                if !labels.localizedCaseInsensitiveContains(expected) {
                    throw NSError(
                        domain: "BubblePop.UI",
                        code: 1,
                        userInfo: [NSLocalizedDescriptionKey: "Missing expected label '\(expected)' in \(item.name)"]
                    )
                }
            }

            window.close()
            print("PASS \(item.name) (\(item.dark ? "Dark" : "Light"))")
        }
    }
}
