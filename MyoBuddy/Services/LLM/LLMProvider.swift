import Foundation

nonisolated struct MessageChunk: Sendable, Equatable {
    let delta: String
    let isFinal: Bool
}

nonisolated enum LLMError: Error, Sendable {
    case missingAPIKey
    case rateLimited
    case network(any Error)
    case decode(any Error)
}

nonisolated protocol LLMProvider: Sendable {
    func send(messages: [ChatMessage]) -> AsyncThrowingStream<MessageChunk, any Error>
}
