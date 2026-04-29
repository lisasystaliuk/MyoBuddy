import SwiftUI

struct CrisisResourceCard: View {
    let onDismiss: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("If you're in crisis")
                .font(.title2.bold())

            Text("Please reach out — there's help available right now.")
                .foregroundStyle(.secondary)

            Divider()

            VStack(alignment: .leading, spacing: 12) {
                resourceRow(
                    title: "Call 988",
                    subtitle: "Suicide & Crisis Lifeline",
                    systemImage: "phone.fill",
                    urlString: "tel:988"
                )

                resourceRow(
                    title: "Text HOME to 741741",
                    subtitle: "Crisis Text Line",
                    systemImage: "message.fill",
                    urlString: "sms:741741&body=HOME"
                )
            }

            Button("Dismiss", action: onDismiss)
                .buttonStyle(.borderedProminent)
                .frame(maxWidth: .infinity)
                .padding(.top, 4)
        }
        .padding(20)
        .background(.regularMaterial)
        .clipShape(RoundedRectangle(cornerRadius: 16))
    }

    @ViewBuilder
    private func resourceRow(
        title: String,
        subtitle: String,
        systemImage: String,
        urlString: String
    ) -> some View {
        if let url = URL(string: urlString) {
            Link(destination: url) {
                Label {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(title).font(.body.bold())
                        Text(subtitle).font(.caption).foregroundStyle(.secondary)
                    }
                } icon: {
                    Image(systemName: systemImage)
                        .font(.title3)
                }
            }
            .foregroundStyle(.primary)
        }
    }
}

#Preview {
    CrisisResourceCard(onDismiss: {})
        .padding()
}
