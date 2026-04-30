import Foundation
import SwiftData

enum SessionState: String, Codable, CaseIterable, Sendable {
    case active
    case completed
    case abandoned
}

@Model
final class Session {
    var id: UUID
    var startedAt: Date
    var durationMinutes: Int
    var task: String
    var moodNote: String?
    var state: SessionState
    // Cached two-line recap of turns 1-15 once a session crosses that
    // threshold; nil while the conversation is still short. See
    // SessionViewModel.ensureSummaryIfNeeded for how it's populated.
    var summary: String?

    @Relationship(deleteRule: .cascade)
    var messages: [Message] = []

    init(
        id: UUID = UUID(),
        startedAt: Date = Date(),
        durationMinutes: Int,
        task: String,
        moodNote: String? = nil,
        state: SessionState = .active,
        summary: String? = nil
    ) {
        self.id = id
        self.startedAt = startedAt
        self.durationMinutes = durationMinutes
        self.task = task
        self.moodNote = moodNote
        self.state = state
        self.summary = summary
    }
}
