import SwiftUI

struct VoiceTutorialOverlay: View {
    let onDismiss: () -> Void

    @State private var pulse1 = false
    @State private var pulse2 = false

    var body: some View {
        ZStack {
            // Soft dimmed backdrop. Tap-through is intentionally blocked so
            // the user can't dismiss accidentally — they have to use the
            // explicit "Got it" button.
            Color.black.opacity(0.4)
                .ignoresSafeArea()

            VStack(spacing: Spacing.large) {
                animatedMic
                    .padding(.top, Spacing.small)

                Text("Hold to talk")
                    .font(.appHeader)
                    .foregroundStyle(Color.appText)

                VStack(alignment: .leading, spacing: Spacing.medium) {
                    bullet(
                        icon: "hand.point.up.left.fill",
                        text: "Press and hold the mic. Keep holding while you speak."
                    )
                    bullet(
                        icon: "text.bubble.fill",
                        text: "Your words appear above the mic as you talk."
                    )
                    bullet(
                        icon: "arrow.up.left",
                        text: "Slide your finger off to cancel without sending."
                    )
                    bullet(
                        icon: "lock.shield.fill",
                        text: "Audio stays on your device. Only the words leave."
                    )
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, Spacing.xsmall)

                Button {
                    onDismiss()
                } label: {
                    Text("Got it")
                        .font(.appButton)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, Spacing.xsmall)
                }
                .buttonStyle(.borderedProminent)
                .tint(Color.appAccent)
                .foregroundStyle(.white)
                .padding(.top, Spacing.xsmall)
            }
            .padding(Spacing.large)
            .frame(maxWidth: 360)
            .background(.thickMaterial, in: RoundedRectangle(cornerRadius: 24))
            .shadow(color: .black.opacity(0.18), radius: 28, y: 10)
            .padding(.horizontal, Spacing.large)
        }
    }

    // MARK: - Animated mic

    /// Two concentric pulse rings, offset in timing, expand out from the mic
    /// for a continuous "active microphone" feel — same idiom Apple uses for
    /// AirDrop / Handoff / SharePlay invitations.
    private var animatedMic: some View {
        ZStack {
            pulseRing(color: .palettePink, active: pulse1)
            pulseRing(color: .paletteLavender, active: pulse2)

            Circle()
                .fill(LinearGradient(
                    colors: [.palettePink, .paletteLavender],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                ))
                .frame(width: 96, height: 96)
                .shadow(color: Color.palettePink.opacity(0.5), radius: 18, y: 6)

            Image(systemName: "mic.fill")
                .font(.system(size: 38, weight: .semibold))
                .foregroundStyle(.white)
        }
        .frame(width: 180, height: 180)
        .onAppear {
            withAnimation(.easeOut(duration: 1.8).repeatForever(autoreverses: false)) {
                pulse1 = true
            }
            // Second ring offset by half a cycle so the pulse feels continuous.
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.9) {
                withAnimation(.easeOut(duration: 1.8).repeatForever(autoreverses: false)) {
                    pulse2 = true
                }
            }
        }
    }

    private func pulseRing(color: Color, active: Bool) -> some View {
        Circle()
            .stroke(color.opacity(0.5), lineWidth: 2)
            .frame(
                width: active ? 170 : 100,
                height: active ? 170 : 100
            )
            .opacity(active ? 0 : 1)
    }

    // MARK: - Bullet row

    private func bullet(icon: String, text: String) -> some View {
        HStack(alignment: .top, spacing: Spacing.medium) {
            Image(systemName: icon)
                .font(.title3)
                .foregroundStyle(Color.appAccent)
                .frame(width: 28, height: 28, alignment: .center)
            Text(text)
                .font(.appBody)
                .foregroundStyle(Color.appText)
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
    }
}

#Preview {
    ZStack {
        Color.appBackground.ignoresSafeArea()
        VoiceTutorialOverlay(onDismiss: {})
    }
}
