import Foundation

nonisolated struct GroqProvider: LLMProvider {
    private static let endpoint = URL(string: "https://api.groq.com/openai/v1/chat/completions")!
    private static let model = "llama-3.3-70b-versatile"
    private static let timeout: TimeInterval = 30
    static let defaultBackoff: [Duration] = [.seconds(1), .seconds(2), .seconds(4)]

    let apiKey: String
    let session: URLSession
    let backoff: [Duration]

    init(
        apiKey: String,
        session: URLSession = .shared,
        backoff: [Duration] = GroqProvider.defaultBackoff
    ) throws {
        // Reject empty AND unexpanded `$(...)` placeholder — the latter happens
        // when Secrets.xcconfig is missing entirely, so the build setting never
        // resolved.
        guard !apiKey.isEmpty, !apiKey.contains("$(") else {
            throw LLMError.missingAPIKey
        }
        self.apiKey = apiKey
        self.session = session
        self.backoff = backoff
    }

    static func fromBundle(
        session: URLSession = .shared,
        backoff: [Duration] = GroqProvider.defaultBackoff
    ) throws -> GroqProvider {
        let key = (Bundle.main.infoDictionary?["GROQ_API_KEY"] as? String) ?? ""
        return try GroqProvider(apiKey: key, session: session, backoff: backoff)
    }

    func send(messages: [ChatMessage]) -> AsyncThrowingStream<MessageChunk, any Error> {
        let request: URLRequest
        do {
            request = try makeRequest(messages: messages)
        } catch {
            return AsyncThrowingStream { $0.finish(throwing: error) }
        }

        return AsyncThrowingStream { continuation in
            let task = Task {
                do {
                    try await stream(request: request, into: continuation)
                    continuation.finish()
                } catch is CancellationError {
                    continuation.finish()
                } catch {
                    continuation.finish(throwing: error)
                }
            }
            continuation.onTermination = { _ in task.cancel() }
        }
    }

    private func stream(
        request: URLRequest,
        into continuation: AsyncThrowingStream<MessageChunk, any Error>.Continuation
    ) async throws {
        let (bytes, response) = try await sendWithRetry(request: request)
        try Self.validate(response: response)

        for try await line in bytes.lines {
            try Task.checkCancellation()
            guard let chunk = try Self.parseSSELine(line) else { continue }
            continuation.yield(chunk)
            if chunk.isFinal { return }
        }
    }

    private func sendWithRetry(
        request: URLRequest
    ) async throws -> (URLSession.AsyncBytes, URLResponse) {
        var attempt = 0
        while true {
            if attempt > 0 {
                try await Task.sleep(for: backoff[attempt - 1])
            }
            let result: (URLSession.AsyncBytes, URLResponse)
            do {
                result = try await session.bytes(for: request)
            } catch {
                throw LLMError.network(error)
            }
            if let http = result.1 as? HTTPURLResponse, http.statusCode == 429 {
                attempt += 1
                if attempt > backoff.count {
                    throw LLMError.rateLimited
                }
                continue
            }
            return result
        }
    }

    private static func validate(response: URLResponse) throws {
        guard let http = response as? HTTPURLResponse else {
            throw LLMError.network(URLError(.badServerResponse))
        }
        guard (200...299).contains(http.statusCode) else {
            if http.statusCode == 429 { throw LLMError.rateLimited }
            throw LLMError.network(URLError(.badServerResponse))
        }
    }

    private func makeRequest(messages: [ChatMessage]) throws -> URLRequest {
        var request = URLRequest(url: Self.endpoint)
        request.httpMethod = "POST"
        request.timeoutInterval = Self.timeout
        request.setValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("text/event-stream", forHTTPHeaderField: "Accept")

        struct Body: Encodable {
            let model: String
            let messages: [ChatMessage]
            let stream: Bool
        }
        let body = Body(model: Self.model, messages: messages, stream: true)
        do {
            request.httpBody = try JSONEncoder().encode(body)
        } catch {
            throw LLMError.decode(error)
        }
        return request
    }

    private static func parseSSELine(_ line: String) throws -> MessageChunk? {
        guard line.hasPrefix("data: ") else { return nil }
        let payload = String(line.dropFirst("data: ".count))
        if payload == "[DONE]" {
            return MessageChunk(delta: "", isFinal: true)
        }
        struct StreamResponse: Decodable {
            struct Choice: Decodable {
                struct Delta: Decodable { let content: String? }
                let delta: Delta
                let finish_reason: String?
            }
            let choices: [Choice]
        }
        guard let data = payload.data(using: .utf8) else { return nil }
        do {
            let response = try JSONDecoder().decode(StreamResponse.self, from: data)
            let delta = response.choices.first?.delta.content ?? ""
            let isFinal = response.choices.first?.finish_reason != nil
            return MessageChunk(delta: delta, isFinal: isFinal)
        } catch {
            throw LLMError.decode(error)
        }
    }
}
