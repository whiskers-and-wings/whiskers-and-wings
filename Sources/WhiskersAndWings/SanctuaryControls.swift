import SwiftUI

/// Tactile interactive button style that preserves custom botanical fills while adding
/// crisp hover feedback on macOS/iPadOS and gentle press physics (respecting Reduce Motion).
struct SanctuaryInteractiveButtonStyle: ButtonStyle {
    var pressedScale: CGFloat = 0.985

    func makeBody(configuration: Configuration) -> some View {
        InteractiveButtonBody(configuration: configuration, pressedScale: pressedScale)
    }

    private struct InteractiveButtonBody: View {
        let configuration: Configuration
        let pressedScale: CGFloat
        @Environment(\.accessibilityReduceMotion) private var reduceMotion
        @State private var isHovered: Bool = false

        var body: some View {
            configuration.label
                .brightness(isHovered ? 0.03 : 0)
                .scaleEffect((configuration.isPressed && !reduceMotion) ? pressedScale : 1.0)
                .animation(reduceMotion ? nil : .easeOut(duration: 0.14), value: configuration.isPressed)
                .animation(reduceMotion ? nil : .easeOut(duration: 0.14), value: isHovered)
                .onHover { hovering in
                    isHovered = hovering
                }
        }
    }
}

enum NaturalDateDisplay {
    private static let monthNames = [
        "Jan", "Feb", "Mar", "Apr", "May", "Jun",
        "Jul", "Aug", "Sep", "Oct", "Nov", "Dec",
    ]

    /// Formats `"YYYY-MM-DD"` as warm human-readable `"Dec 6"` (falls back to raw key if malformed).
    static func shortMonthDay(from dateKey: String) -> String {
        let parts = dateKey.split(separator: "-").compactMap { Int($0) }
        guard parts.count == 3, parts[1] >= 1, parts[1] <= 12, parts[2] >= 1, parts[2] <= 31 else {
            return dateKey
        }
        return "\(monthNames[parts[1] - 1]) \(parts[2])"
    }
}
