import SwiftUI

struct ErrorCard: View {
    enum Kind: Equatable {
        case rateLimited
        case other
    }

    let kind: Kind
    let onRetry: () -> Void
    let onDismiss: () -> Void

    private var title: String {
        switch kind {
        case .rateLimited: "We're being rate-limited"
        case .other: "Something went wrong"
        }
    }

    private var subtitle: String {
        switch kind {
        case .rateLimited:
            "Take a breath. Try again in a few seconds."
        case .other:
            "Let's give that another go."
        }
    }

    var body: some View {
        VStack(spacing: Spacing.small) {
            Text(title)
                .font(.appBodyLarge.bold())
                .foregroundStyle(Color.appText)
            Text(subtitle)
                .font(.appBody)
                .foregroundStyle(Color.appTextMuted)
                .multilineTextAlignment(.center)
            HStack(spacing: Spacing.medium) {
                Button("Retry", action: onRetry)
                    .buttonStyle(.borderedProminent)
                    .tint(Color.appAccent)
                Button("Dismiss", action: onDismiss)
                    .buttonStyle(.bordered)
            }
            .padding(.top, Spacing.xsmall)
        }
        .padding(Spacing.medium)
        .frame(maxWidth: .infinity)
        .background(Color.appSurface)
        .clipShape(RoundedRectangle(cornerRadius: 16))
    }
}

#Preview {
    VStack(spacing: Spacing.medium) {
        ErrorCard(kind: .rateLimited, onRetry: {}, onDismiss: {})
        ErrorCard(kind: .other, onRetry: {}, onDismiss: {})
    }
    .padding()
    .background(Color.appBackground)
}
