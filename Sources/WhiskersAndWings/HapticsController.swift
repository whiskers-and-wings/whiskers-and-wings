import Foundation
#if os(iOS)
import UIKit
#endif

@MainActor
public final class HapticsController {
    #if os(iOS)
    private let lightImpact = UIImpactFeedbackGenerator(style: .light)
    private let mediumImpact = UIImpactFeedbackGenerator(style: .medium)
    private let heavyImpact = UIImpactFeedbackGenerator(style: .heavy)
    private let rigidImpact = UIImpactFeedbackGenerator(style: .rigid)
    private let softImpact = UIImpactFeedbackGenerator(style: .soft)
    private let notificationGenerator = UINotificationFeedbackGenerator()
    #endif

    public init() {}

    public func play(_ event: HapticEvent) {
        #if os(iOS)
        switch event {
        case .launch:
            lightImpact.impactOccurred()
        case .bounce:
            rigidImpact.impactOccurred(intensity: 0.55)
        case let .pop(combo):
            if combo >= 3 {
                mediumImpact.impactOccurred()
            } else {
                lightImpact.impactOccurred()
            }
        case .bomb, .fireball:
            heavyImpact.impactOccurred()
        case .lightning, .ceilingDrop:
            mediumImpact.impactOccurred()
        case .bucket:
            softImpact.impactOccurred(intensity: 0.7)
        case .win:
            notificationGenerator.notificationOccurred(.success)
        case .lose:
            notificationGenerator.notificationOccurred(.error)
        }
        #else
        _ = event
        #endif
    }
}
