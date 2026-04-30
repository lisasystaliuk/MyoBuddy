import SwiftUI
import WidgetKit

struct MyoBuddyWidget: Widget {
    let kind: String = "l.MyoBuddy.SessionWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: SessionTimelineProvider()) { entry in
            SessionWidgetView(entry: entry)
                .widgetURL(deepLinkURL(for: entry))
        }
        .configurationDisplayName("Session")
        .description("See your active session at a glance.")
        .supportedFamilies([.systemSmall, .systemMedium])
    }

    private func deepLinkURL(for entry: SessionEntry) -> URL? {
        if let id = entry.sessionID, entry.state != .idle {
            return URL(string: "myobuddy://session/\(id.uuidString)")
        }
        return URL(string: "myobuddy://open")
    }
}
