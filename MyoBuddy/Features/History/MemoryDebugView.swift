import SwiftData
import SwiftUI

struct MemoryDebugView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \UserMemory.createdAt, order: .reverse) private var memories: [UserMemory]

    var body: some View {
        NavigationStack {
            Group {
                if memories.isEmpty {
                    ContentUnavailableView(
                        "Nothing remembered yet",
                        systemImage: "brain",
                        description: Text("Memories appear after a session ends.")
                    )
                } else {
                    List {
                        ForEach(memories) { memory in
                            MemoryRow(memory: memory)
                        }
                        .onDelete(perform: delete)
                    }
                    .listStyle(.plain)
                }
            }
            .navigationTitle("What I remember")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
            .background(Color.appBackground)
        }
    }

    private func delete(at offsets: IndexSet) {
        for index in offsets {
            modelContext.delete(memories[index])
        }
    }
}

private struct MemoryRow: View {
    let memory: UserMemory

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.xxsmall) {
            Text(memory.content)
                .font(.appBody)
                .foregroundStyle(Color.appText)
            HStack(spacing: Spacing.xsmall) {
                Text(memory.category.rawValue)
                if memory.referenceCount > 0 {
                    Text("·")
                    Text("referenced \(memory.referenceCount)x")
                }
            }
            .font(.caption)
            .foregroundStyle(Color.appTextMuted)
        }
        .padding(.vertical, Spacing.xxsmall)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(memory.content), category \(memory.category.rawValue)")
    }
}

#Preview {
    MemoryDebugView()
        .modelContainer(for: [UserMemory.self, Session.self, Message.self, UserProfile.self], inMemory: true)
}
