import XCTest
import SwiftData
@testable import MyoBuddy

@MainActor
final class MemoryStoreTests: XCTestCase {
    private var container: ModelContainer!
    private var store: MemoryStore!

    override func setUp() async throws {
        try await super.setUp()
        let config = ModelConfiguration(isStoredInMemoryOnly: true)
        container = try ModelContainer(
            for: UserMemory.self, Session.self, Message.self, UserProfile.self,
            configurations: config
        )
        store = MemoryStore(modelContext: container.mainContext)
    }

    // MARK: - PII filter rejects

    func test_pii_rejectsFullName() {
        XCTAssertNil(store.addMemory(category: .preference, content: "John Smith"))
    }

    func test_pii_rejectsPhoneNumber() {
        XCTAssertNil(store.addMemory(category: .preference, content: "(555) 123-4567"))
    }

    func test_pii_rejectsEmail() {
        XCTAssertNil(store.addMemory(category: .preference, content: "user@example.com"))
    }

    func test_pii_rejectsAddress() {
        XCTAssertNil(store.addMemory(category: .contextFact, content: "123 Main Street"))
    }

    // MARK: - PII filter accepts

    func test_pii_acceptsTaskMemory() {
        XCTAssertNotNil(store.addMemory(category: .recurringTask, content: "tends to procrastinate emails"))
    }

    func test_pii_acceptsDurationMemory() {
        XCTAssertNotNil(store.addMemory(category: .preference, content: "laundry takes 2 sessions"))
    }

    func test_pii_acceptsStrategyMemory() {
        XCTAssertNotNil(store.addMemory(category: .whatWorked, content: "5-min chunks help"))
    }

    // MARK: - Cap enforcement

    func test_cap_removesOldestUnreferenced() throws {
        for i in 0..<30 {
            _ = store.addMemory(category: .contextFact, content: "fact \(i)")
        }
        let descriptor = FetchDescriptor<UserMemory>(sortBy: [SortDescriptor(\.createdAt)])
        let preList = try container.mainContext.fetch(descriptor)
        XCTAssertEqual(preList.count, 30)

        // Adding the 31st should evict "fact 0" (oldest, none referenced).
        _ = store.addMemory(category: .contextFact, content: "newest")
        let postList = try container.mainContext.fetch(descriptor)
        XCTAssertEqual(postList.count, 30)
        XCTAssertFalse(postList.contains { $0.content == "fact 0" })
        XCTAssertTrue(postList.contains { $0.content == "newest" })
    }

    func test_cap_fallsBackToOldestWhenAllReferenced() throws {
        for i in 0..<30 {
            if let m = store.addMemory(category: .contextFact, content: "fact \(i)") {
                store.markReferenced(m)
            }
        }
        _ = store.addMemory(category: .contextFact, content: "newest")
        let all = try container.mainContext.fetch(FetchDescriptor<UserMemory>())
        XCTAssertEqual(all.count, 30)
        XCTAssertFalse(all.contains { $0.content == "fact 0" })
    }

    // MARK: - fetchRelevant

    func test_fetchRelevant_prioritizesTaskMatches() {
        _ = store.addMemory(category: .recurringTask, content: "email avoidance pattern")
        _ = store.addMemory(category: .recurringTask, content: "laundry takes 2 sessions")
        _ = store.addMemory(category: .preference, content: "5-min chunks help")

        let relevant = store.fetchRelevant(for: "email", limit: 5)
        XCTAssertEqual(relevant.first?.content, "email avoidance pattern")
    }

    func test_markReferenced_incrementsCounter() {
        guard let m = store.addMemory(category: .preference, content: "tends to focus mornings") else {
            return XCTFail("addMemory returned nil")
        }
        XCTAssertEqual(m.referenceCount, 0)
        XCTAssertNil(m.lastReferencedAt)
        store.markReferenced(m)
        XCTAssertEqual(m.referenceCount, 1)
        XCTAssertNotNil(m.lastReferencedAt)
    }
}
