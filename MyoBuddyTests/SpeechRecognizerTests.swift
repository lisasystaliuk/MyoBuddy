import XCTest
import Speech
@testable import MyoBuddy

@MainActor
final class SpeechRecognizerTests: XCTestCase {

    private func makeRecognizer(
        speechAuth: SFSpeechRecognizerAuthorizationStatus,
        micAuth: Bool,
        onDeviceAvailable: Bool
    ) -> SpeechRecognizer {
        let deps = SpeechRecognizer.Dependencies(
            requestSpeechAuth: { speechAuth },
            requestMicAuth: { micAuth },
            isOnDeviceAvailable: { onDeviceAvailable }
        )
        return SpeechRecognizer(dependencies: deps)
    }

    func test_initialState_isIdle() {
        let r = makeRecognizer(speechAuth: .authorized, micAuth: true, onDeviceAvailable: true)
        XCTAssertEqual(r.state, .idle)
    }

    func test_start_deniedSpeechAuth_yieldsNotAuthorizedError() async {
        let r = makeRecognizer(speechAuth: .denied, micAuth: true, onDeviceAvailable: true)
        await r.start()
        XCTAssertEqual(r.state, .error(.notAuthorized))
    }

    func test_start_restrictedSpeechAuth_yieldsNotAuthorizedError() async {
        let r = makeRecognizer(speechAuth: .restricted, micAuth: true, onDeviceAvailable: true)
        await r.start()
        XCTAssertEqual(r.state, .error(.notAuthorized))
    }

    func test_start_notDeterminedSpeechAuth_yieldsNotAuthorizedError() async {
        let r = makeRecognizer(speechAuth: .notDetermined, micAuth: true, onDeviceAvailable: true)
        await r.start()
        XCTAssertEqual(r.state, .error(.notAuthorized))
    }

    func test_start_deniedMicAuth_yieldsNotAuthorizedError() async {
        let r = makeRecognizer(speechAuth: .authorized, micAuth: false, onDeviceAvailable: true)
        await r.start()
        XCTAssertEqual(r.state, .error(.notAuthorized))
    }

    func test_start_onDeviceUnavailable_yieldsUnavailableError() async {
        let r = makeRecognizer(speechAuth: .authorized, micAuth: true, onDeviceAvailable: false)
        await r.start()
        XCTAssertEqual(r.state, .error(.unavailable))
    }

    func test_cancel_resetsToIdleFromError() async {
        let r = makeRecognizer(speechAuth: .denied, micAuth: true, onDeviceAvailable: true)
        await r.start()
        XCTAssertEqual(r.state, .error(.notAuthorized))
        r.cancel()
        XCTAssertEqual(r.state, .idle)
    }
}
