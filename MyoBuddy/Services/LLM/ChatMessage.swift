import Foundation

nonisolated struct ChatMessage: Codable, Sendable, Equatable {
    nonisolated enum Role: String, Codable, Sendable {
        case system
        case user
        case assistant
    }

    let role: Role
    let content: String
}
