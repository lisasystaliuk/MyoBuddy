import XCTest
@testable import MyoBuddy

final class GroqProviderTests: XCTestCase {

    override func setUp() {
        super.setUp()
        MockURLProtocol.reset()
    }

    override func tearDown() {
        MockURLProtocol.reset()
        super.tearDown()
    }

    // MARK: - Helpers

    private func makeSession() -> URLSession {
        let config = URLSessionConfiguration.ephemeral
        config.protocolClasses = [MockURLProtocol.self]
        return URLSession(configuration: config)
    }

    private func makeProvider() throws -> GroqProvider {
        try GroqProvider(
            apiKey: "test-key",
            session: makeSession(),
            backoff: [.milliseconds(1), .milliseconds(1), .milliseconds(1)]
        )
    }

    private func ok(_ body: String, url: URL) -> (HTTPURLResponse, Data) {
        let r = HTTPURLResponse(
            url: url, statusCode: 200, httpVersion: "HTTP/1.1",
            headerFields: ["Content-Type": "text/event-stream"]
        )!
        return (r, Data(body.utf8))
    }

    private func tooMany(url: URL) -> (HTTPURLResponse, Data) {
        let r = HTTPURLResponse(url: url, statusCode: 429, httpVersion: nil, headerFields: nil)!
        return (r, Data())
    }

    // MARK: - Tests

    func test_missingAPIKey_throws() {
        XCTAssertThrowsError(try GroqProvider(apiKey: "")) { error in
            guard case LLMError.missingAPIKey = error else {
                return XCTFail("expected missingAPIKey, got \(error)")
            }
        }
    }

    func test_unexpandedPlaceholder_throwsMissingAPIKey() {
        XCTAssertThrowsError(try GroqProvider(apiKey: "$(GROQ_API_KEY)")) { error in
            guard case LLMError.missingAPIKey = error else {
                return XCTFail("expected missingAPIKey, got \(error)")
            }
        }
    }

    func test_send_streamsChunks() async throws {
        MockURLProtocol.requestHandler = { request in
            let body = """
            data: {"choices":[{"delta":{"content":"Hello"},"finish_reason":null}]}

            data: {"choices":[{"delta":{"content":" world"},"finish_reason":null}]}

            data: {"choices":[{"delta":{"content":""},"finish_reason":"stop"}]}

            data: [DONE]

            """
            let r = HTTPURLResponse(
                url: request.url!, statusCode: 200, httpVersion: "HTTP/1.1",
                headerFields: ["Content-Type": "text/event-stream"]
            )!
            return (r, Data(body.utf8))
        }
        let provider = try makeProvider()
        var deltas: [String] = []
        var sawFinal = false
        for try await chunk in provider.send(messages: [ChatMessage(role: .user, content: "hi")]) {
            if !chunk.delta.isEmpty { deltas.append(chunk.delta) }
            if chunk.isFinal { sawFinal = true }
        }
        XCTAssertEqual(deltas.joined(), "Hello world")
        XCTAssertTrue(sawFinal)
    }

    func test_send_429ThenSuccess() async throws {
        MockURLProtocol.requestHandler = { [self] request in
            MockURLProtocol.callCount += 1
            if MockURLProtocol.callCount == 1 {
                return tooMany(url: request.url!)
            }
            let body = """
            data: {"choices":[{"delta":{"content":"OK"},"finish_reason":"stop"}]}

            data: [DONE]

            """
            return ok(body, url: request.url!)
        }
        let provider = try makeProvider()
        var deltas: [String] = []
        for try await chunk in provider.send(messages: [ChatMessage(role: .user, content: "hi")]) {
            if !chunk.delta.isEmpty { deltas.append(chunk.delta) }
        }
        XCTAssertEqual(deltas.joined(), "OK")
        XCTAssertEqual(MockURLProtocol.callCount, 2)
    }

    func test_send_429Exhausted_throwsRateLimited() async throws {
        MockURLProtocol.requestHandler = { [self] request in
            MockURLProtocol.callCount += 1
            return tooMany(url: request.url!)
        }
        let provider = try makeProvider()
        do {
            for try await _ in provider.send(messages: [ChatMessage(role: .user, content: "hi")]) {}
            XCTFail("expected throw")
        } catch LLMError.rateLimited {
            // Initial attempt + 3 retries = 4 total calls.
            XCTAssertEqual(MockURLProtocol.callCount, 4)
        } catch {
            XCTFail("expected rateLimited, got \(error)")
        }
    }

    func test_send_malformedSSE_throwsDecode() async throws {
        MockURLProtocol.requestHandler = { [self] request in
            let body = "data: {not valid json\n\n"
            return ok(body, url: request.url!)
        }
        let provider = try makeProvider()
        do {
            for try await _ in provider.send(messages: [ChatMessage(role: .user, content: "hi")]) {}
            XCTFail("expected throw")
        } catch LLMError.decode {
            // expected
        } catch {
            XCTFail("expected decode error, got \(error)")
        }
    }
}

// MARK: - URLProtocol stub

final class MockURLProtocol: URLProtocol, @unchecked Sendable {
    nonisolated(unsafe) static var requestHandler: ((URLRequest) -> (HTTPURLResponse, Data))?
    nonisolated(unsafe) static var callCount: Int = 0

    static func reset() {
        requestHandler = nil
        callCount = 0
    }

    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }

    override func startLoading() {
        guard let handler = MockURLProtocol.requestHandler else {
            client?.urlProtocol(self, didFailWithError: URLError(.cannotLoadFromNetwork))
            return
        }
        let (response, data) = handler(request)
        client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
        client?.urlProtocol(self, didLoad: data)
        client?.urlProtocolDidFinishLoading(self)
    }

    override func stopLoading() {}
}
