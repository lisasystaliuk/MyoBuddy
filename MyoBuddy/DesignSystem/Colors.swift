import SwiftUI
import UIKit

extension Color {
    // MARK: - Surfaces and text
    // Dynamic so light/dark mode both look intentional. The light palette is
    // a near-white with a warm tint (per spec) and a near-black text that
    // never hits pure #000.

    static let appBackground = Color(uiColor: UIColor { trait in
        trait.userInterfaceStyle == .dark
            ? UIColor(red: 0.10, green: 0.09, blue: 0.11, alpha: 1.0)
            : UIColor(red: 0.99, green: 0.97, blue: 0.95, alpha: 1.0)
    })

    static let appSurface = Color(uiColor: UIColor { trait in
        trait.userInterfaceStyle == .dark
            ? UIColor(red: 0.16, green: 0.14, blue: 0.18, alpha: 1.0)
            : UIColor(red: 0.96, green: 0.93, blue: 0.93, alpha: 1.0)
    })

    static let appText = Color(uiColor: UIColor { trait in
        trait.userInterfaceStyle == .dark
            ? UIColor(red: 0.94, green: 0.92, blue: 0.95, alpha: 1.0)
            : UIColor(red: 0.16, green: 0.14, blue: 0.20, alpha: 1.0)
    })

    static let appTextMuted = Color(uiColor: UIColor { trait in
        trait.userInterfaceStyle == .dark
            ? UIColor(red: 0.65, green: 0.63, blue: 0.68, alpha: 1.0)
            : UIColor(red: 0.45, green: 0.43, blue: 0.50, alpha: 1.0)
    })

    // MARK: - Pastel palette
    // Static — these are decorative accents, not surface tones.

    static let palettePink = Color(red: 0.98, green: 0.82, blue: 0.85)
    static let paletteLavender = Color(red: 0.85, green: 0.82, blue: 0.95)
    static let paletteButter = Color(red: 1.00, green: 0.93, blue: 0.75)
    static let paletteSage = Color(red: 0.78, green: 0.88, blue: 0.78)

    // MARK: - Semantic

    static let userBubble = Color.palettePink
    static let botBubble = Color.paletteLavender.opacity(0.35)
    static let appAccent = Color.palettePink
}
