import Foundation
import SwiftData

enum MemoryCategory: String, Codable, CaseIterable, Sendable {
    case recurringTask
    case preference
    case contextFact
    case whatWorked
    case whatDidnt
}

@Model
final class UserMemory {
    var id: UUID
    var category: MemoryCategory
    var content: String
    var createdAt: Date
    var lastReferencedAt: Date?
    var referenceCount: Int

    init(
        id: UUID = UUID(),
        category: MemoryCategory,
        content: String,
        createdAt: Date = Date(),
        lastReferencedAt: Date? = nil,
        referenceCount: Int = 0
    ) {
        self.id = id
        self.category = category
        self.content = content
        self.createdAt = createdAt
        self.lastReferencedAt = lastReferencedAt
        self.referenceCount = referenceCount
    }
}
