import Foundation
import WidgetKit

/// App Group-backed UserDefaults bridge between the main app and the widget
/// extension. Sendable so it can be read from the widget's TimelineProvider
/// off the main actor. Add this file to BOTH the MyoBuddy and MyoBuddyWidget
/// target memberships in Xcode.
final class SharedState: Sendable {
    static let shared = SharedState()

    static let appGroupID = "group.l.MyoBuddy"

    enum SessionState: String, Sendable {
        case idle
        case running
        case paused
    }

    struct Snapshot: Sendable, Equatable {
        let state: SessionState
        let sessionID: UUID?
        let endsAt: Date?
        let pausedRemainingSeconds: Int?
        let task: String?
    }

    private enum Key {
        static let state = "currentSessionState"
        static let sessionID = "currentSessionID"
        static let endsAt = "currentSessionEndsAt"
        static let task = "currentSessionTask"
        static let pausedRemaining = "currentSessionPausedRemaining"
    }

    private var defaults: UserDefaults? {
        UserDefaults(suiteName: Self.appGroupID)
    }

    func saveIdle() {
        guard let d = defaults else { return }
        d.set(SessionState.idle.rawValue, forKey: Key.state)
        d.removeObject(forKey: Key.sessionID)
        d.removeObject(forKey: Key.endsAt)
        d.removeObject(forKey: Key.task)
        d.removeObject(forKey: Key.pausedRemaining)
        reloadWidget()
    }

    func saveRunning(sessionID: UUID, endsAt: Date, task: String) {
        guard let d = defaults else { return }
        d.set(SessionState.running.rawValue, forKey: Key.state)
        d.set(sessionID.uuidString, forKey: Key.sessionID)
        d.set(endsAt, forKey: Key.endsAt)
        d.set(task, forKey: Key.task)
        d.removeObject(forKey: Key.pausedRemaining)
        reloadWidget()
    }

    func savePaused(sessionID: UUID, remainingSeconds: Int, task: String) {
        guard let d = defaults else { return }
        d.set(SessionState.paused.rawValue, forKey: Key.state)
        d.set(sessionID.uuidString, forKey: Key.sessionID)
        d.set(remainingSeconds, forKey: Key.pausedRemaining)
        d.set(task, forKey: Key.task)
        d.removeObject(forKey: Key.endsAt)
        reloadWidget()
    }

    /// Nudge iOS to ask the widget for a fresh timeline now, instead of
    /// waiting up to ~15 minutes for the next scheduled reload. Without
    /// this the widget shows stale state long after the session changes.
    private func reloadWidget() {
        WidgetCenter.shared.reloadAllTimelines()
    }

    func read() -> Snapshot {
        guard let d = defaults else {
            return Snapshot(state: .idle, sessionID: nil, endsAt: nil, pausedRemainingSeconds: nil, task: nil)
        }
        let stateRaw = d.string(forKey: Key.state) ?? SessionState.idle.rawValue
        let state = SessionState(rawValue: stateRaw) ?? .idle
        let sessionID = (d.string(forKey: Key.sessionID)).flatMap(UUID.init(uuidString:))
        let endsAt = d.object(forKey: Key.endsAt) as? Date
        let task = d.string(forKey: Key.task)
        let pausedRemaining: Int? = d.object(forKey: Key.pausedRemaining) as? Int
        return Snapshot(
            state: state,
            sessionID: sessionID,
            endsAt: endsAt,
            pausedRemainingSeconds: pausedRemaining,
            task: task
        )
    }
}
