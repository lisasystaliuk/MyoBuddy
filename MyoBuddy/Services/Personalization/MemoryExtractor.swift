import Foundation
import OSLog

@MainActor
final class MemoryExtractor {
    private let llmProvider: any LLMProvider
    private let memoryStore: MemoryStore

    init(llmProvider: any LLMProvider, memoryStore: MemoryStore) {
        self.llmProvider = llmProvider
        self.memoryStore = memoryStore
    }

    /// Extract up to 3 facts from a completed session and persist them via
    /// MemoryStore (which runs the PII filter and capacity cap). Best-effort —
    /// failures are logged and swallowed so a flaky LLM never crashes the
    /// session-end UX.
    func extractMemories(from session: Session) async {
        let transcript = session.messages
            .sorted { $0.createdAt < $1.createdAt }
            .map { "\($0.role == "user" ? "User" : "Myo"): \($0.content)" }
            .joined(separator: "\n")
        guard !transcript.isEmpty else { return }

        let systemPrompt = """
        Read this body-doubling session. Extract up to 3 short facts that would help a friend remember context for next time. Categories: recurringTask, preference, whatWorked, whatDidnt. Output JSON array of {category, content}. Skip anything containing names, contact info, or identifying details. If nothing memorable, return [].
        """

        let context: [ChatMessage] = [
            ChatMessage(role: .system, content: systemPrompt),
            ChatMessage(role: .user, content: "Session task: \(session.task)\n\nTranscript:\n\(transcript)")
        ]

        var raw = ""
        do {
            for try await chunk in llmProvider.send(messages: context) {
                raw += chunk.delta
                if chunk.isFinal { break }
            }
        } catch {
            Self.logger.error("Memory extraction call failed: \(String(describing: error), privacy: .public)")
            return
        }

        let json = stripCodeFences(raw)
        guard let data = json.data(using: .utf8) else {
            Self.logger.error("Memory extraction: empty payload")
            return
        }

        struct Fact: Decodable {
            let category: String
            let content: String
        }

        let facts: [Fact]
        do {
            facts = try JSONDecoder().decode([Fact].self, from: data)
        } catch {
            Self.logger.error("Memory extraction: JSON parse failed")
            return
        }

        for fact in facts {
            guard let category = MemoryCategory(rawValue: fact.category) else { continue }
            // addMemory runs PII filter, capacity enforcement, length cap.
            _ = memoryStore.addMemory(category: category, content: fact.content)
        }
    }

    /// LLMs sometimes wrap JSON in ```json ... ``` markdown fences.
    private func stripCodeFences(_ text: String) -> String {
        var s = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if s.hasPrefix("```json") {
            s = String(s.dropFirst("```json".count))
        } else if s.hasPrefix("```") {
            s = String(s.dropFirst(3))
        }
        if s.hasSuffix("```") {
            s = String(s.dropLast(3))
        }
        return s.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private static let logger = Logger(subsystem: "MyoBuddy", category: "Memory")
}
