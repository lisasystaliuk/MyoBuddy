import OSLog
import SwiftData
import SwiftUI

@main
struct MyoBuddyApp: App {
    let modelContainer: ModelContainer
    let llmProvider: any LLMProvider
    let systemPrompt: String

    init() {
        do {
            modelContainer = try ModelContainer(
                for: Session.self, Message.self, UserProfile.self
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
        return content
    }

    private static let logger = Logger(subsystem: "MyoBuddy", category: "App")

    var body: some Scene {
        WindowGroup {
            HomeView()
        }
        .modelContainer(modelContainer)
    }
}
