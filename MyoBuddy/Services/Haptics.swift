import UIKit

@MainActor
enum Haptics {
    static func sessionStart() {
        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
    }

    static func timerEnd() {
        UINotificationFeedbackGenerator().notificationOccurred(.success)
    }

    static func crisis() {
        UINotificationFeedbackGenerator().notificationOccurred(.warning)
    }
}
