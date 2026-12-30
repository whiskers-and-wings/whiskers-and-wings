import SwiftUI
#if os(macOS)
import AppKit
#else
import UIKit
#endif

/// Loads and caches custom Wingspan-inspired PNG illustrations from `Resources/Art/`
/// (bundled in `Contents/Resources/Art/` on macOS and in the app bundle on iOS),
/// falling back cleanly to the built-in live-animated SwiftUI Canvas artwork if absent.
@MainActor
enum ArtAssets {
    private static var cache: [String: Image?] = [:]

    static func image(named name: String) -> Image? {
        if let cached = cache[name] {
            return cached
        }
        let loaded = loadFromBundleOrDisk(named: name)
        cache[name] = loaded
        return loaded
    }

    private static func loadFromBundleOrDisk(named name: String) -> Image? {
        if let url = Bundle.main.url(forResource: name, withExtension: "png", subdirectory: "Art")
            ?? Bundle.main.url(forResource: name, withExtension: "png"),
           let img = loadImage(at: url) {
            return img
        }
        #if DEBUG
        let cwd = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
        for rel in ["Resources/Art/\(name).png", "Sources/WhiskersAndWings/Resources/Art/\(name).png"] {
            let localURL = cwd.appendingPathComponent(rel)
            if FileManager.default.fileExists(atPath: localURL.path),
               let img = loadImage(at: localURL) {
                return img
            }
        }
        #endif
        return nil
    }

    private static func loadImage(at url: URL) -> Image? {
        #if os(macOS)
        guard let ns = NSImage(contentsOf: url) else { return nil }
        return Image(nsImage: ns)
        #else
        guard let ui = UIImage(contentsOfFile: url.path) else { return nil }
        if ui.imageOrientation == .up, let cg = ui.cgImage {
            return Image(decorative: cg, scale: ui.scale)
        }
        return Image(uiImage: ui)
        #endif
    }
}
