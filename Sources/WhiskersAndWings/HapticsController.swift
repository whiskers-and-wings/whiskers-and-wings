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

    public init() {
        #if os(iOS)
        prepareAll()
        #endif
    }

    #if os(iOS)
    private func prepareAll() {
        lightImpact.prepare()
        mediumImpact.prepare()
        heavyImpact.prepare()
        rigidImpact.prepare()
        softImpact.prepare()
        notificationGenerator.prepare()
    }
    #endif

    public func play(_ event: HapticEvent) {
        #if os(iOS)
        switch event {
        case .launch:
            lightImpact.impactOccurred()
            lightImpact.prepare()
            rigidImpact.prepare()
        case .bounce:
            rigidImpact.impactOccurred(intensity: 0.55)
            rigidImpact.prepare()
        case let .pop(combo):
            if combo >= 3 {
                mediumImpact.impactOccurred()
                mediumImpact.prepare()
            } else {
                lightImpact.impactOccurred()
                lightImpact.prepare()
            }
        case .bomb, .fireball:
            heavyImpact.impactOccurred()
            heavyImpact.prepare()
        case .beam:
            heavyImpact.impactOccurred(intensity: 0.9)
            heavyImpact.prepare()
        case .superBeam:
            heavyImpact.impactOccurred(intensity: 1.0)
            rigidImpact.impactOccurred(intensity: 0.85)
            heavyImpact.prepare()
            rigidImpact.prepare()
        case .beamReady:
            notificationGenerator.notificationOccurred(.success)
            notificationGenerator.prepare()
        case .lightning, .ceilingDrop:
            mediumImpact.impactOccurred()
            mediumImpact.prepare()
        case .bucket:
            softImpact.impactOccurred(intensity: 0.7)
            softImpact.prepare()
        case .win:
            notificationGenerator.notificationOccurred(.success)
            notificationGenerator.prepare()
        case .lose:
            notificationGenerator.notificationOccurred(.error)
            notificationGenerator.prepare()
        case .swap, .boosterEquip:
            softImpact.impactOccurred(intensity: 0.55)
            softImpact.prepare()
        case .woodCrack, .blackHole, .minusMoves:
            rigidImpact.impactOccurred(intensity: 0.72)
            rigidImpact.prepare()
        case .paintSplash, .plusMoves:
            lightImpact.impactOccurred(intensity: 0.85)
            lightImpact.prepare()
        case .finaleLaunch:
            lightImpact.impactOccurred(intensity: 0.50)
            lightImpact.prepare()
        }
        #else
        _ = event
        #endif
    }
}
