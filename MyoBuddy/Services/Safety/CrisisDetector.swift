import Foundation
import OSLog

nonisolated enum CrisisResult: Sendable, Equatable {
    case clear
    case triggered(matchedTerm: String)
}

nonisolated struct CrisisDetector {
    // Canonical labels paired with their regex bodies. Word-boundary anchors
    // are added at check time. The "self[ -]?harm" body covers "self harm",
    // "self-harm", and "selfharm" — all reported as the single label
    // "self-harm" so logs and downstream UI don't have to disambiguate.
    private static let triggers: [(label: String, body: String)] = [
        ("suicide", "suicide"),
        ("kill myself", "kill myself"),
        ("end it", "end it"),
        ("want to die", "want to die"),
        ("hurt myself", "hurt myself"),
        ("self-harm", "self[ -]?harm"),
        ("not safe", "not safe"),
        ("in danger", "in danger"),
        ("abuse", "abuse"),
        ("abusing me", "abusing me"),
    ]

    init() {}

    func check(_ text: String) -> CrisisResult {
        let range = NSRange(text.startIndex..., in: text)
        for trigger in Self.triggers {
            let pattern = "\\b\(trigger.body)\\b"
            guard let regex = try? NSRegularExpression(
                pattern: pattern, options: [.caseInsensitive]
            ) else { continue }
            if regex.firstMatch(in: text, options: [], range: range) != nil {
                Self.logger.notice("Crisis trigger matched: \(trigger.label, privacy: .public)")
                return .triggered(matchedTerm: trigger.label)
            }
        }
        return .clear
    }

    private static let logger = Logger(subsystem: "MyoBuddy", category: "Safety")
}
