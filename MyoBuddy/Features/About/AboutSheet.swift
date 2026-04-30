import SwiftUI

struct AboutSheet: View {
    @Environment(\.dismiss) private var dismiss

    private var versionLabel: String {
        let info = Bundle.main.infoDictionary
        let v = info?["CFBundleShortVersionString"] as? String ?? "1.0"
        let b = info?["CFBundleVersion"] as? String ?? "1"
        return "Version \(v) (build \(b))"
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Spacing.large) {
                    Text("MyoBuddy is a companion app. It is not medical advice, diagnosis, or treatment.")
                        .font(.appBody)
                        .foregroundStyle(Color.appText)

                    Text("If you're in crisis, please call 988 or text HOME to 741741.")
                        .font(.appBody)
                        .foregroundStyle(Color.appText)

                    Divider()

                    Text(versionLabel)
                        .font(.appBody)
                        .foregroundStyle(Color.appTextMuted)

                    if let url = URL(string: "https://myobuddy.app/privacy") {
                        Link("Privacy policy", destination: url)
                            .font(.appBody)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(Spacing.large)
            }
            .background(Color.appBackground)
            .navigationTitle("About")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }
}

#Preview {
    AboutSheet()
}
