import SwiftData
import SwiftUI

struct SessionDetailView: View {
    let session: Session

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Spacing.medium) {
                header
                ForEach(orderedMessages, id: \.id) { msg in
                    MessageBubble(message: msg)
                }
            }
            .padding(Spacing.large)
        }
        .background(Color.appBackground)
        .navigationTitle("Session")
        .navigationBarTitleDisplayMode(.inline)
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: Spacing.xsmall) {
            Text(session.task)
                .font(.appHeader)
                .foregroundStyle(Color.appText)
            Text(session.startedAt.formatted(date: .complete, time: .shortened))
                .font(.appBody)
                .foregroundStyle(Color.appTextMuted)
            if let mood = session.moodNote, !mood.isEmpty {
                Text("Mood: \(mood)")
                    .font(.appBody)
                    .foregroundStyle(Color.appTextMuted)
            }
        }
        .padding(.bottom, Spacing.small)
    }

    private var orderedMessages: [Message] {
        // SwiftData @Relationship arrays don't promise order; sort by createdAt
        // so the read-only replay matches the chronological transcript.
        session.messages.sorted { $0.createdAt < $1.createdAt }
    }
}

#Preview {
    NavigationStack {
        SessionDetailView(session: previewSession())
            .modelContainer(previewContainer())
    }
}

@MainActor
private func previewContainer() -> ModelContainer {
    do {
        return try ModelContainer(
            for: Session.self, Message.self, UserProfile.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true)
        )
    } catch {
        fatalError("preview container creation failed: \(error)")
    }
}

@MainActor
private func previewSession() -> Session {
    let s = Session(durationMinutes: 25, task: "Sample focus task", state: .completed)
    let m1 = Message(sessionID: s.id, role: "assistant", content: "Hi! What are we working on?")
    let m2 = Message(
        sessionID: s.id,
        role: "user",
        content: "Just trying to chip away at email backlog.",
        createdAt: m1.createdAt.addingTimeInterval(5)
    )
    let m3 = Message(
        sessionID: s.id,
        role: "assistant",
        content: "Got it — start with the most recent and work back.",
        createdAt: m2.createdAt.addingTimeInterval(3)
    )
    s.messages = [m1, m2, m3]
    return s
}
