import Foundation
import OSLog
import SwiftData

@MainActor
final class MemoryStore {
    static let maxEntries = 30
    static let maxContentLength = 200

    private let modelContext: ModelContext

    init(modelContext: ModelContext) {
        self.modelContext = modelContext
    }

    @discardableResult
    func addMemory(category: MemoryCategory, content: String) -> UserMemory? {
        let trimmed = content.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, trimmed.count <= Self.maxContentLength else {
            return nil
        }
        guard !PIIFilter.shouldReject(trimmed) else {
            Self.logger.notice("Rejecting memory due to PII filter")
            return nil
        }

        enforceCapacity()
        let memory = UserMemory(category: category, content: trimmed)
        modelContext.insert(memory)
        return memory
    }

    func fetchRelevant(for sessionTask: String, limit: Int = 5) -> [UserMemory] {
        let descriptor = FetchDescriptor<UserMemory>()
        guard let all = try? modelContext.fetch(descriptor) else { return [] }

        let taskWords = sessionTask
            .lowercased()
            .split(whereSeparator: { !$0.isLetter })
            .map(String.init)
            .filter { $0.count >= 3 }

        let scored = all.map { memory -> (UserMemory, Int) in
            let lower = memory.content.lowercased()
            let matches = taskWords.reduce(0) { acc, word in
                acc + (lower.contains(word) ? 1 : 0)
            }
            return (memory, matches)
        }
        // More matches first, then most-recently-referenced.
        let sorted = scored.sorted { lhs, rhs in
            if lhs.1 != rhs.1 { return lhs.1 > rhs.1 }
            let lhsRef = lhs.0.lastReferencedAt ?? Date.distantPast
            let rhsRef = rhs.0.lastReferencedAt ?? Date.distantPast
            return lhsRef > rhsRef
        }
        return Array(sorted.prefix(limit).map(\.0))
    }

    func markReferenced(_ memory: UserMemory) {
        memory.lastReferencedAt = Date()
        memory.referenceCount += 1
    }

    private func enforceCapacity() {
        let descriptor = FetchDescriptor<UserMemory>()
        guard let all = try? modelContext.fetch(descriptor) else { return }
        guard all.count >= Self.maxEntries else { return }

        // Prefer pruning the oldest UNreferenced entry; fall back to oldest by createdAt.
        let unreferenced = all.filter { $0.referenceCount == 0 }
        if let toDelete = unreferenced.min(by: { $0.createdAt < $1.createdAt }) {
            modelContext.delete(toDelete)
            return
        }
        if let toDelete = all.min(by: { $0.createdAt < $1.createdAt }) {
            modelContext.delete(toDelete)
        }
    }

    private static let logger = Logger(subsystem: "MyoBuddy", category: "Memory")
}

// MARK: - PII filter

enum PIIFilter {
    static func shouldReject(_ text: String) -> Bool {
        if matchesPhone(text) { return true }
        if matchesEmail(text) { return true }
        if matchesAddress(text) { return true }
        if matchesFullName(text) { return true }
        return false
    }

    private static func matchesPhone(_ text: String) -> Bool {
        let pattern = #"\b(?:\+?1[\s-]?)?\(?\d{3}\)?[\s-]?\d{3}[\s-]?\d{4}\b"#
        return matches(pattern: pattern, in: text)
    }

    private static func matchesEmail(_ text: String) -> Bool {
        let pattern = #"[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}"#
        return matches(pattern: pattern, in: text)
    }

    private static func matchesAddress(_ text: String) -> Bool {
        let pattern = #"\b\d+\s+[A-Za-z]+\s+(?:St|Street|Ave|Avenue|Rd|Road|Blvd|Boulevard|Dr|Drive|Ln|Lane|Way|Court|Ct)\b"#
        return matches(pattern: pattern, in: text, caseInsensitive: true)
    }

    private static func matchesFullName(_ text: String) -> Bool {
        // Two consecutive Capital-Lowercase words. Crude — also catches
        // "Google Docs," "Project Manager," etc. Per spec we err on rejection.
        let pattern = #"\b[A-Z][a-z]+\s[A-Z][a-z]+\b"#
        return matches(pattern: pattern, in: text)
    }

    private static func matches(pattern: String, in text: String, caseInsensitive: Bool = false) -> Bool {
        var options: NSRegularExpression.Options = []
        if caseInsensitive { options.insert(.caseInsensitive) }
        guard let regex = try? NSRegularExpression(pattern: pattern, options: options) else {
            return false
        }
        let range = NSRange(text.startIndex..., in: text)
        return regex.firstMatch(in: text, options: [], range: range) != nil
    }
}
