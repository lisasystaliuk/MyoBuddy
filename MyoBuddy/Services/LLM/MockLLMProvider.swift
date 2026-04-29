import Foundation

nonisolated struct MockLLMProvider: LLMProvider {
    let response: String
    let delay: Duration

    init(
        response: String = "Hi, I'm Myo. Ready when you are — what are we working on?",
        delay: Duration = .milliseconds(30)
    ) {
        self.response = response
        self.delay = delay
    }

    func send(messages: [ChatMessage]) -> AsyncThrowingStream<MessageChunk, any Error> {
        let response = self.response
        let delay = self.delay
        return AsyncThrowingStream { continuation in
            let task = Task {
                let tokens = Self.tokenize(response)
                for token in tokens {
                    try? await Task.sleep(for: delay)
                    if Task.isCancelled {
                        continuation.finish()
                        return
                    }
                    continuation.yield(MessageChunk(delta: token, isFinal: false))
                }
                continuation.yield(MessageChunk(delta: "", isFinal: true))
                continuation.finish()
            }
            continuation.onTermination = { _ in task.cancel() }
        }
    }

    private static func tokenize(_ text: String) -> [String] {
        let words = text.split(separator: " ", omittingEmptySubsequences: false)
        return words.enumerated().map { idx, word in
            idx == words.count - 1 ? String(word) : "\(word) "
        }
    }
}
