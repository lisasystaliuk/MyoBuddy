import Foundation
import WidgetKit

enum WidgetSessionState: String, Sendable {
    case idle
    case running
    case paused
}

struct SessionEntry: TimelineEntry {
    let date: Date
    let state: WidgetSessionState
    let endsAt: Date?
    let pausedRemainingSeconds: Int?
    let task: String?
    let sessionID: UUID?

    static let placeholder = SessionEntry(
        date: Date(),
        state: .idle,
        endsAt: nil,
        pausedRemainingSeconds: nil,
        task: nil,
        sessionID: nil
    )

    static func fromSnapshot(_ snap: SharedState.Snapshot, at date: Date = Date()) -> SessionEntry {
        let widgetState: WidgetSessionState = switch snap.state {
        case .idle: .idle
        case .running: .running
        case .paused: .paused
        }
        return SessionEntry(
            date: date,
            state: widgetState,
            endsAt: snap.endsAt,
            pausedRemainingSeconds: snap.pausedRemainingSeconds,
            task: snap.task,
            sessionID: snap.sessionID
        )
    }
}
