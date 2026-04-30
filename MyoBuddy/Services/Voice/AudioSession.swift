import AVFoundation

@MainActor
final class AudioSession {
    private let session = AVAudioSession.sharedInstance()

    func configure() throws {
        // .record + .measurement is the standard combo for speech-to-text:
        // disables built-in audio processing so SFSpeechRecognizer gets a
        // clean signal.
        try session.setCategory(.record, mode: .measurement, options: [])
    }

    func activate() throws {
        try session.setActive(true, options: .notifyOthersOnDeactivation)
    }

    func deactivate() {
        // Best-effort during teardown; an error here would only cause noise.
        try? session.setActive(false, options: .notifyOthersOnDeactivation)
    }
}
