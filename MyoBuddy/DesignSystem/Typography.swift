import SwiftUI

extension Font {
    // SF Rounded for headers — per spec, "one for headers".
    static let appHeader = Font.system(.largeTitle, design: .rounded, weight: .bold)

    // SF Pro for body — two sizes per spec.
    static let appBody = Font.system(.body)
    static let appBodyLarge = Font.system(.title3)

    // Specialty.
    static let appTimer = Font.system(size: 56, weight: .light, design: .rounded).monospacedDigit()
    static let appButton = Font.system(.body, design: .rounded, weight: .semibold)
}
