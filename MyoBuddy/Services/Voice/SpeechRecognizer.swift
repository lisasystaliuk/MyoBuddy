import AVFoundation
import Foundation
import OSLog
import Speech

nonisolated enum SpeechError: Error, Sendable, Equatable {
    case notAuthorized
    case unavailable
    case audioEngineFailure
    case recognitionFailure
}

/// Carries a SFSpeechAudioBufferRecognitionRequest across the AVFoundation
/// audio-tap callback boundary, which runs on its own dispatch queue.
/// `nonisolated` is required because the project's default actor isolation is
/// MainActor — without it, the box's `request` property would inherit MainActor
/// and the @Sendable closure couldn't reference it.
nonisolated private struct SendableRequestBox: @unchecked Sendable {
    let request: SFSpeechAudioBufferRecognitionRequest
}

@MainActor
@Observable
final class SpeechRecognizer {
    nonisolated enum State: Sendable, Equatable {
        case idle
        case requestingPermission
        case listening
        case transcribing(partial: String)
        case finished(final: String)
        case error(SpeechError)
    }

    /// Injection seam so tests can drive the permission/availability paths
    /// without touching real Apple frameworks.
    struct Dependencies: Sendable {
        var requestSpeechAuth: @Sendable () async -> SFSpeechRecognizerAuthorizationStatus
        var requestMicAuth: @Sendable () async -> Bool
        var isOnDeviceAvailable: @Sendable () -> Bool

        static let live = Dependencies(
            requestSpeechAuth: {
                // Detach so the continuation-wrap doesn't run on the calling
                // actor's executor — Swift 6's runtime concurrency checker
                // hard-faults on iOS 18 when SFSpeechRecognizer's callback is
                // bridged through an inherited MainActor context.
                await Task.detached(priority: .userInitiated) {
                    await withCheckedContinuation { (cont: CheckedContinuation<SFSpeechRecognizerAuthorizationStatus, Never>) in
                        SFSpeechRecognizer.requestAuthorization { status in
                            cont.resume(returning: status)
                        }
                    }
                }.value
            },
            requestMicAuth: {
                await Task.detached(priority: .userInitiated) {
                    await withCheckedContinuation { (cont: CheckedContinuation<Bool, Never>) in
                        AVAudioApplication.requestRecordPermission { granted in
                            cont.resume(returning: granted)
                        }
                    }
                }.value
            },
            isOnDeviceAvailable: {
                guard let recognizer = SFSpeechRecognizer() else { return false }
                return recognizer.isAvailable && recognizer.supportsOnDeviceRecognition
            }
        )
    }

    private(set) var state: State = .idle

    private let deps: Dependencies
    private let audioSession: AudioSession
    private let recognizer = SFSpeechRecognizer()
    private let audioEngine = AVAudioEngine()
    private var request: SFSpeechAudioBufferRecognitionRequest?
    private var task: SFSpeechRecognitionTask?

    init(dependencies: Dependencies = .live, audioSession: AudioSession = AudioSession()) {
        self.deps = dependencies
        self.audioSession = audioSession
    }

    func start() async {
        state = .requestingPermission

        let speechAuth = await deps.requestSpeechAuth()
        guard speechAuth == .authorized else {
            state = .error(.notAuthorized)
            return
        }
        let micAuth = await deps.requestMicAuth()
        guard micAuth else {
            state = .error(.notAuthorized)
            return
        }
        guard deps.isOnDeviceAvailable(), let recognizer else {
            state = .error(.unavailable)
            return
        }

        do {
            try audioSession.configure()
            try audioSession.activate()
        } catch {
            Self.logger.error("Audio session setup failed: \(String(describing: error), privacy: .public)")
            state = .error(.audioEngineFailure)
            return
        }

        let request = SFSpeechAudioBufferRecognitionRequest()
        request.requiresOnDeviceRecognition = true
        request.shouldReportPartialResults = true
        self.request = request

        let inputNode = audioEngine.inputNode
        // Defensive removal: if a previous start/teardown left a stale tap
        // installed, AVFoundation will throw `nullptr == Tap()` when we try
        // to installTap again. removeTap is a no-op if nothing's there.
        inputNode.removeTap(onBus: 0)
        let format = inputNode.outputFormat(forBus: 0)
        // AVFoundation invokes this closure on its own real-time queue,
        // not on MainActor. Swift 6's runtime concurrency checker would
        // otherwise SIGTRAP because the closure inherits MainActor isolation
        // from this @MainActor class. Wrapping in @unchecked Sendable +
        // marking the closure @Sendable opts out of that inference.
        // append(_:) on SFSpeechAudioBufferRecognitionRequest is documented
        // to be thread-safe.
        let box = SendableRequestBox(request: request)
        inputNode.installTap(onBus: 0, bufferSize: 1024, format: format) { @Sendable buffer, _ in
            box.request.append(buffer)
        }

        audioEngine.prepare()
        do {
            try audioEngine.start()
        } catch {
            Self.logger.error("Audio engine start failed: \(String(describing: error), privacy: .public)")
            cleanup()
            state = .error(.audioEngineFailure)
            return
        }

        state = .listening

        task = recognizer.recognitionTask(with: request) { [weak self] result, error in
            // Pull Sendable primitives out of the result *before* crossing the
            // MainActor boundary — SFSpeechRecognitionResult itself isn't
            // Sendable, but its formatted string and isFinal flag are.
            let transcript = result?.bestTranscription.formattedString ?? ""
            let isFinal = result?.isFinal ?? false
            let hasError = error != nil

            Task { @MainActor [weak self] in
                guard let self else { return }
                if hasError {
                    self.cleanup()
                    self.state = .error(.recognitionFailure)
                    return
                }
                if isFinal {
                    self.cleanup()
                    self.state = .finished(final: transcript)
                } else if !transcript.isEmpty {
                    self.state = .transcribing(partial: transcript)
                }
            }
        }
    }

    /// Finalize: stop audio capture and let the recognizer's last partial
    /// transition us to .finished via the result handler.
    func stop() {
        audioEngine.stop()
        audioEngine.inputNode.removeTap(onBus: 0)
        request?.endAudio()
    }

    /// Discard transcript and reset to .idle. Safe to call repeatedly.
    func cancel() {
        cleanup()
        state = .idle
    }

    private func cleanup() {
        // Always remove the tap, regardless of engine state — AVFoundation
        // throws on a duplicate install if a stale tap is left behind.
        audioEngine.inputNode.removeTap(onBus: 0)
        if audioEngine.isRunning {
            audioEngine.stop()
        }
        task?.cancel()
        task = nil
        request?.endAudio()
        request = nil
        audioSession.deactivate()
    }

    private static let logger = Logger(subsystem: "MyoBuddy", category: "Speech")
}
