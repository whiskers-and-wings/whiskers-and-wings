import SwiftUI

#if os(macOS)
import AppKit
#endif

@main
struct BubblePopApp: App {
    init() {
        #if os(macOS)
        Self.handleScreenshotIfRequested()
        #endif
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
        }
        #if os(macOS)
        .defaultSize(width: 480, height: 760)
        #endif
    }

    #if os(macOS)
    @MainActor
    private static func handleScreenshotIfRequested() {
        let args = CommandLine.arguments
        guard let flagIndex = args.firstIndex(of: "--screenshot") else { return }
        guard flagIndex + 1 < args.count, !args[flagIndex + 1].isEmpty, !args[flagIndex + 1].hasPrefix("--") else {
            fputs("Usage: BubblePop --screenshot <file.png>\n", stderr)
            Foundation.exit(2)
        }
        let destination = URL(fileURLWithPath: args[flagIndex + 1])

        _ = NSApplication.shared
        NSApp.setActivationPolicy(.prohibited)

        let host = NSHostingView(rootView: ContentView())
        let window = NSWindow(
            contentRect: NSRect(x: -20000, y: -20000, width: 480, height: 760),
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
