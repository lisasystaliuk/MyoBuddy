import SwiftUI

struct DisclaimerView: View {
    @AppStorage("hasAcceptedDisclaimer") private var hasAcceptedDisclaimer = false

    var body: some View {
        VStack(spacing: Spacing.large) {
            Spacer()

            ZStack {
                RoundedRectangle(cornerRadius: 28)
                    .fill(LinearGradient(
                        colors: [.palettePink, .paletteLavender],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ))
                    .frame(width: 96, height: 96)
                Image(systemName: "heart.text.square.fill")
                    .font(.system(size: 44))
                    .foregroundStyle(.white)
            }

            Text("Welcome to MyoBuddy")
                .font(.appHeader)
                .foregroundStyle(Color.appText)
                .multilineTextAlignment(.center)

            VStack(alignment: .leading, spacing: Spacing.medium) {
                Text("MyoBuddy is a companion app. It is not medical advice, diagnosis, or treatment.")
                Text("If you're in crisis, please call 988 or text HOME to 741741.")
            }
            .font(.appBody)
            .foregroundStyle(Color.appText)
            .frame(maxWidth: .infinity, alignment: .leading)

            Spacer()

            Button {
                hasAcceptedDisclaimer = true
            } label: {
                Text("I understand")
                    .font(.appButton)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, Spacing.small)
            }
            .buttonStyle(.borderedProminent)
            .tint(Color.appAccent)
            .foregroundStyle(.white)
        }
        .padding(.horizontal, Spacing.xlarge)
        .padding(.vertical, Spacing.large)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.appBackground)
    }
}

#Preview {
    DisclaimerView()
}
