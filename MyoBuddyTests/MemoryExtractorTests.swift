import XCTest
import SwiftData
@testable import MyoBuddy

@MainActor
final class MemoryExtractorTests: XCTestCase {
    private var container: ModelContainer!
    private var store: MemoryStore!

    override func setUp() async throws {
        try await super.setUp()
        container = try ModelContainer(
            for: UserMemory.self, Session.self, Message.self, UserProfile.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true)
        )
        store = MemoryStore(modelContext: container.mainContext)
    }

    private func makeSession(task: String = "emails") -> Session {
        let s = Session(durationMinutes: 25, task: task)
        container.mainContext.insert(s)
        let m1 = Message(sessionID: s.id, role: "user", content: "ok focusing on emails")
        let m2 = Message(sessionID: s.id, role: "assistant", content: "got it. start with the latest?")
        s.messages = [m1, m2]
        container.mainContext.insert(m1)
        container.mainContext.insert(m2)
        return s
    }

    private func extractor(canned: String) -> MemoryExtractor {
        MemoryExtractor(
            llmProvider: MockLLMProvider(response: canned, delay: .zero),
            memoryStore: store
        )
    }

    func test_extract_parsesValidJSON() async throws {
        let canned = """
        [{"category":"recurringTask","content":"emails are recurring"},{"category":"whatWorked","content":"starting from latest helps"}]
        """
        await extractor(canned: canned).extractMemories(from: makeSession())
        let all = try container.mainContext.fetch(FetchDescriptor<UserMemory>())
        XCTAssertEqual(all.count, 2)
    }

    func test_extract_emptyArrayPersistsNothing() async throws {
        await extractor(canned: "[]").extractMemories(from: makeSession())
        let all = try container.mainContext.fetch(FetchDescriptor<UserMemory>())
        XCTAssertEqual(all.count, 0)
    }

    func test_extract_malformedJSONFailsSilently() async throws {
        await extractor(canned: "not json {").extractMemories(from: makeSession())
        let all = try container.mainContext.fetch(FetchDescriptor<UserMemory>())
        XCTAssertEqual(all.count, 0)
    }

    func test_extract_filtersPIIFactsButKeepsCleanOnes() async throws {
        let canned = """
        [{"category":"recurringTask","content":"works on emails"},{"category":"contextFact","content":"name is John Smith"}]
        """
        await extractor(canned: canned).extractMemories(from: makeSession())
        let all = try container.mainContext.fetch(FetchDescriptor<UserMemory>())
        XCTAssertEqual(all.count, 1)
        XCTAssertEqual(all.first?.content, "works on emails")
    }

    func test_extract_handlesMarkdownCodeFences() async throws {
        let canned = """
        ```json
        [{"category":"preference","content":"prefers 25 min sessions"}]
        ```
        """
        await extractor(canned: canned).extractMemories(from: makeSession())
        let all = try container.mainContext.fetch(FetchDescriptor<UserMemory>())
        XCTAssertEqual(all.count, 1)
    }
}
