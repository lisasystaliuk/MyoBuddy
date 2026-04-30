import Foundation
import WidgetKit

struct SessionTimelineProvider: TimelineProvider {
    func placeholder(in context: Context) -> SessionEntry {
        .placeholder
    }

    func getSnapshot(in context: Context, completion: @escaping (SessionEntry) -> Void) {
        let snap = SharedState.shared.read()
        completion(SessionEntry.fromSnapshot(snap))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<SessionEntry>) -> Void) {
        let now = Date()
        let snap = SharedState.shared.read()

        switch snap.state {
        case .idle:
            // Single entry; iOS will refresh in 1 hour or sooner if the app
            // requests a reload via WidgetCenter.shared.reloadAllTimelines().
            let entry = SessionEntry.fromSnapshot(snap, at: now)
            let timeline = Timeline(entries: [entry], policy: .after(now.addingTimeInterval(3600)))
            completion(timeline)

        case .paused:
            // Single entry; refresh sooner since pause might end soon.
            let entry = SessionEntry.fromSnapshot(snap, at: now)
            let timeline = Timeline(entries: [entry], policy: .after(now.addingTimeInterval(300)))
            completion(timeline)

        case .running:
            // One entry per minute until endsAt, then a final idle entry so the
            // widget transitions back to "ready when you are" without waiting
            // for the next reload.
            var entries: [SessionEntry] = []
            if let endsAt = snap.endsAt, endsAt > now {
                var t = now
                while t < endsAt {
                    entries.append(SessionEntry.fromSnapshot(snap, at: t))
                    t = t.addingTimeInterval(60)
                }
                entries.append(SessionEntry(
                    date: endsAt,
                    state: .idle,
                    endsAt: nil,
                    pausedRemainingSeconds: nil,
                    task: nil,
                    sessionID: nil
                ))
            } else {
                entries.append(SessionEntry(
                    date: now,
                    state: .idle,
                    endsAt: nil,
                    pausedRemainingSeconds: nil,
                    task: nil,
                    sessionID: nil
                ))
            }
            completion(Timeline(entries: entries, policy: .atEnd))
        }
    }
}
