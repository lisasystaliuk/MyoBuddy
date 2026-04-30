import Foundation

@MainActor
@Observable
final class HomeViewModel {
    var isConfigSheetShowing: Bool = false
    var pendingSession: PendingSession?

    var duration: Int = 25
    var task: String = ""
    var mood: String = ""

    struct PendingSession: Identifiable, Equatable {
        let id = UUID()
        let durationMinutes: Int
        let task: String
        let mood: String?
    }

    func openConfigSheet() {
        duration = 25
        task = ""
        mood = ""
        isConfigSheetShowing = true
    }

    var canBegin: Bool {
        !task.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    func begin() {
        guard canBegin else { return }
        let trimmedTask = task.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedMood = mood.trimmingCharacters(in: .whitespacesAndNewlines)
        pendingSession = PendingSession(
            durationMinutes: duration,
            task: trimmedTask,
            mood: trimmedMood.isEmpty ? nil : trimmedMood
        )
        isConfigSheetShowing = false
    }

    func clearPendingSession() {
        pendingSession = nil
    }
}
