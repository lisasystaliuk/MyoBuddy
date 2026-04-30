import SwiftData
import SwiftUI

struct HistoryView: View {
    @Query(sort: \Session.startedAt, order: .reverse) private var sessions: [Session]
    @State private var showMemoryDebug = false

    var body: some View {
        Group {
            if sessions.isEmpty {
                ContentUnavailableView(
                    "No sessions yet",
                    systemImage: "clock",
                    description: Text("Start one when you're ready.")
                )
            } else {
                List(sessions) { session in
                    NavigationLink(value: session) {
                        SessionRow(session: session)
                    }
                    .onLongPressGesture(minimumDuration: 0.5) {
                        showMemoryDebug = true
                    }
                }
                .listStyle(.plain)
            }
        }
        .navigationTitle("History")
        .navigationDestination(for: Session.self) { session in
            SessionDetailView(session: session)
        }
        .background(Color.appBackground)
        .sheet(isPresented: $showMemoryDebug) {
            MemoryDebugView()
        }
    }
}

private struct SessionRow: View {
    let session: Session

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.xxsmall) {
            Text(session.task)
                .font(.appBodyLarge)
                .foregroundStyle(Color.appText)
                .lineLimit(1)
            HStack(spacing: Spacing.small) {
                Text(session.startedAt.formatted(date: .abbreviated, time: .shortened))
                Text("·")
                Text("\(session.durationMinutes) min")
                Text("·")
                Text(label(for: session.state))
            }
            .font(.appBody)
            .foregroundStyle(Color.appTextMuted)
        }
        .padding(.vertical, Spacing.xxsmall)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(session.task), \(session.durationMinutes) minutes, \(label(for: session.state))")
    }

    private func label(for state: SessionState) -> String {
        switch state {
        case .active: "in progress"
        case .completed: "completed"
        case .abandoned: "ended early"
        }
    }
}

#Preview("Empty") {
    NavigationStack {
        HistoryView()
            .modelContainer(for: [Session.self, Message.self, UserProfile.self, UserMemory.self], inMemory: true)
    }
}

#Preview("With sessions") {
    NavigationStack {
        HistoryView()
            .modelContainer(populatedPreviewContainer())
    }
}

@MainActor
private func populatedPreviewContainer() -> ModelContainer {
    do {
        let container = try ModelContainer(
            for: Session.self, Message.self, UserProfile.self, UserMemory.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true)
        )
        let context = container.mainContext
        let one = Session(durationMinutes: 25, task: "Inbox cleanup", state: .completed)
        let two = Session(
            startedAt: Date().addingTimeInterval(-86400),
            durationMinutes: 15,
            task: "Outline blog post",
            state: .abandoned
        )
        context.insert(one)
        context.insert(two)
        return container
    } catch {
        fatalError("preview container creation failed: \(error)")
    }
}
