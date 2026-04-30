import SwiftUI

struct MessageBubble: View {
    let role: String
    let content: String

    init(message: Message) {
        self.role = message.role
        self.content = message.content
    }

    init(role: String, content: String) {
        self.role = role
        self.content = content
    }

    private var isUser: Bool { role == "user" }

    private var accessibilityRoleLabel: String {
        isUser ? "You" : "Myo"
    }

    var body: some View {
        HStack {
            if isUser { Spacer(minLength: 40) }
            Text(content)
                .font(.appBody)
                // contentTransition crossfades when the underlying string
                // changes — smooths the streaming bubble's visible jumps as
                // chunks arrive.
                .contentTransition(.opacity)
                .padding(.horizontal, Spacing.medium)
                .padding(.vertical, Spacing.small)
                .background(isUser ? Color.userBubble : Color.botBubble)
                .foregroundStyle(Color.appText)
                .clipShape(RoundedRectangle(cornerRadius: 16))
            if !isUser { Spacer(minLength: 40) }
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(accessibilityRoleLabel): \(content)")
    }
}

#Preview {
    VStack(spacing: Spacing.small) {
        MessageBubble(role: "assistant", content: "Hi, I'm Myo. What are we working on?")
        MessageBubble(role: "user", content: "Just the inbox.")
        MessageBubble(role: "assistant", content: "Nice. Let's clear it together.")
    }
    .padding()
    .background(Color.appBackground)
}
