import SwiftUI

struct TypingIndicator: View {
    @State private var phase = 0

    var body: some View {
        HStack(spacing: Spacing.xxsmall) {
            ForEach(0..<3, id: \.self) { i in
                Circle()
                    .fill(Color.appTextMuted)
                    .frame(width: 8, height: 8)
                    .opacity(phase == i ? 1.0 : 0.3)
                    .animation(.easeInOut(duration: 0.3), value: phase)
            }
        }
        .padding(.horizontal, Spacing.medium)
        .padding(.vertical, Spacing.small)
        .background(Color.botBubble)
        .clipShape(RoundedRectangle(cornerRadius: 16))
        .accessibilityLabel("Myo is typing")
        .task {
            while !Task.isCancelled {
                try? await Task.sleep(for: .milliseconds(400))
                phase = (phase + 1) % 3
            }
        }
    }
}

#Preview {
    TypingIndicator().padding().background(Color.appBackground)
}
