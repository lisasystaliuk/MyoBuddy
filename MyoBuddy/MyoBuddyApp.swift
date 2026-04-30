import OSLog
import SwiftData
import SwiftUI

@main
struct MyoBuddyApp: App {
    let modelContainer: ModelContainer
    let llmProvider: any LLMProvider
    let crisisDetector = CrisisDetector()
    let systemPrompt: String

    init() {
        do {
            modelContainer = try ModelContainer(
                for: Session.self, Message.self, UserProfile.self, UserMemory.self
            )
        } catch {
            fatalError("Failed to create ModelContainer: \(error)")
        }

        if let groq = try? GroqProvider.fromBundle() {
            llmProvider = groq
        } else {
            llmProvider = MockLLMProvider()
        }

        let prompt = Self.loadSystemPrompt()
        systemPrompt = prompt
        Self.logger.notice("System prompt loaded: \(prompt.count, privacy: .public) chars")
    }

    private static func loadSystemPrompt() -> String {
        guard let url = Bundle.main.url(forResource: "SystemPrompt", withExtension: "txt"),
              let content = try? String(contentsOf: url, encoding: .utf8) else {
            return ""
        }
        // The prompt declares [APP_NAME] and [BOT_NAME] as runtime variables;
        // fill them here so the LLM doesn't see literal placeholders. The
        // per-session ones (DURATION, TASK, MOOD, MODE, TURN) are injected
        // into the first user message by SessionViewModel, not here.
        return content
            .replacingOccurrences(of: "[APP_NAME]", with: "MyoBuddy")
            .replacingOccurrences(of: "[BOT_NAME]", with: "Myo")
    }

    private static let logger = Logger(subsystem: "MyoBuddy", category: "App")

    var body: some Scene {
        WindowGroup {
            RootView(
                llmProvider: llmProvider,
                crisisDetector: crisisDetector,
                systemPrompt: systemPrompt
            )
            .onOpenURL { url in
                // v1: bring the app to foreground; if backgrounded mid-session
                // the SessionView will already be on top. Cold-launch session
                // resumption is out of v1 scope — flagged as known gap.
                Self.logger.notice("Deep link received: \(url.absoluteString, privacy: .public)")
            }
        }
        .modelContainer(modelContainer)
    }
}

private struct RootView: View {
    let llmProvider: any LLMProvider
    let crisisDetector: CrisisDetector
    let systemPrompt: String

    @AppStorage("hasAcceptedDisclaimer") private var hasAcceptedDisclaimer = false

    var body: some View {
        if hasAcceptedDisclaimer {
            HomeView(
                llmProvider: llmProvider,
                crisisDetector: crisisDetector,
                systemPrompt: systemPrompt
            )
        } else {
            DisclaimerView()
        }
    }
}
