import Foundation
import SwiftData

@Model
final class Message {
    var id: UUID
    var sessionID: UUID
    var role: String
    var content: String
    var createdAt: Date

    init(
        id: UUID = UUID(),
        sessionID: UUID,
        role: String,
        content: String,
        createdAt: Date = Date()
    ) {
        self.id = id
        self.sessionID = sessionID
        self.role = role
        self.content = content
        self.createdAt = createdAt
    }
}
