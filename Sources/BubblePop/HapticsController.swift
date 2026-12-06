import Foundation
#if os(iOS)
import UIKit
#endif

@MainActor
public final class HapticsController {
    public init() {}

    public func play(_ event: HapticEvent) {
        #if os(iOS)
        switch event {
        case .launch:
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
        case .bounce:
            UIImpactFeedbackGenerator(style: .rigid).impactOccurred(intensity: 0.55)
        case let .pop(combo):
            let style: UIImpactFeedbackGenerator.FeedbackStyle = combo >= 3 ? .medium : .light
            UIImpactFeedbackGenerator(style: style).impactOccurred()
        case .bomb:
            UIImpactFeedbackGenerator(style: .heavy).impactOccurred()
        case .ceilingDrop:
            UIImpactFeedbackGenerator(style: .medium).impactOccurred()
        case .win:
            UINotificationFeedbackGenerator().notificationOccurred(.success)
        case .lose:
            UINotificationFeedbackGenerator().notificationOccurred(.error)
        }
        #else
        _ = event
        #endif
    }
}
