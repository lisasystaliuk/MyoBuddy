import SwiftUI
import UIKit

struct VoiceInputButton: View {
    @Binding var transcript: String
    @Binding var isRecording: Bool
    let isDisabled: Bool

    @State private var recognizer = SpeechRecognizer()
    @State private var showPermissionAlert = false
    @State private var showUnavailableAlert = false
    /// What was in the text field at the moment the user tapped the mic. Voice
    /// transcription appends to this so existing typed text isn't overwritten.
    @State private var preRecordSnapshot: String = ""

    init(transcript: Binding<String>, isRecording: Binding<Bool>? = nil, isDisabled: Bool) {
        self._transcript = transcript
        // Optional binding so callers that don't care about isRecording state
        // can pass nil and we route to a private @State internally.
        self._isRecording = isRecording ?? .constant(false)
        self.isDisabled = isDisabled
    }

    var body: some View {
        Button {
            toggleRecording()
        } label: {
            icon
                .frame(width: 56, height: 56)
                .contentShape(Rectangle())
        }
        // .borderless is required when this Button lives inside a Form —
        // without it Form's row-tap handling can swallow the action and the
        // Button's closure never runs. .borderless behaves identically to
        // .plain visually but registers the right hit-test priority.
        .buttonStyle(.borderless)
        .disabled(isDisabled)
        .accessibilityLabel(isCurrentlyRecording ? "Stop recording" : "Start voice recording")
        .accessibilityAddTraits(.isButton)
        .alert("Allow microphone & speech access", isPresented: $showPermissionAlert) {
            Button("Open Settings") { openSettings() }
            Button("Not now", role: .cancel) {}
        } message: {
            Text("MyoBuddy uses speech recognition on your device so you can talk instead of type. Audio never leaves your phone.")
        }
        .alert("Voice input unavailable", isPresented: $showUnavailableAlert) {
            Button("OK", role: .cancel) {}
        } message: {
            Text("Your device doesn't have an on-device speech model ready. You can still type as normal.")
        }
        .onChange(of: recognizer.state) { _, newState in
            handleStateChange(newState)
        }
        .onDisappear { recognizer.cancel() }
    }

    // MARK: - Icon

    @ViewBuilder
    private var icon: some View {
        if isCurrentlyRecording {
            // Recording: filled red mic on a soft red ring, pulsing.
            ZStack {
                Circle()
                    .fill(Color.red.opacity(0.15))
                    .frame(width: 56, height: 56)
                Image(systemName: "mic.fill")
                    .font(.system(size: 26, weight: .semibold))
                    .foregroundStyle(.red)
                    .symbolEffect(.pulse, options: .repeating)
            }
        } else {
            Image(systemName: "mic")
                .font(.system(size: 26, weight: .medium))
                .foregroundStyle(isDisabled ? Color.appTextMuted.opacity(0.4) : Color.appAccent)
        }
    }

    private var isCurrentlyRecording: Bool {
        switch recognizer.state {
        case .listening, .transcribing, .requestingPermission: true
        default: false
        }
    }

    // MARK: - Toggle

    private func toggleRecording() {
        switch recognizer.state {
        case .idle, .finished, .error:
            UIImpactFeedbackGenerator(style: .medium).impactOccurred()
            // Snapshot the text field's current value so we can append voice
            // output to it instead of replacing it.
            preRecordSnapshot = transcript
            isRecording = true
            Task { await recognizer.start() }
        case .listening, .transcribing:
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
            recognizer.stop()
        case .requestingPermission:
            // Mid-permission flow; ignore additional taps.
            break
        }
    }

    // MARK: - State handler

    private func handleStateChange(_ state: SpeechRecognizer.State) {
        switch state {
        case .transcribing(let partial):
            // Real-time: append voice partial to whatever the user had typed
            // before they tapped the mic. Only assign when voice actually
            // produced content — empty partials would clobber any text the
            // user has typed since tapping the mic on.
            if !partial.isEmpty {
                transcript = combine(existing: preRecordSnapshot, voice: partial)
            }
        case .finished(let final):
            // Same guard: if the user toggled the mic without speaking, leave
            // their existing text alone instead of resetting to the snapshot.
            if !final.isEmpty {
                transcript = combine(existing: preRecordSnapshot, voice: final)
            }
            preRecordSnapshot = ""
            isRecording = false
            recognizer.cancel()
        case .error(.notAuthorized):
            isRecording = false
            preRecordSnapshot = ""
            showPermissionAlert = true
            recognizer.cancel()
        case .error(.unavailable):
            isRecording = false
            preRecordSnapshot = ""
            showUnavailableAlert = true
            recognizer.cancel()
        case .error:
            isRecording = false
            preRecordSnapshot = ""
            recognizer.cancel()
        case .listening, .requestingPermission, .idle:
            break
        }
    }

    private func combine(existing: String, voice: String) -> String {
        if existing.isEmpty { return voice }
        if voice.isEmpty { return existing }
        return existing + " " + voice
    }

    private func openSettings() {
        if let url = URL(string: UIApplication.openSettingsURLString) {
            UIApplication.shared.open(url)
        }
    }
}

#Preview {
    @Previewable @State var transcript = ""
    @Previewable @State var recording = false
    return HStack {
        TextField("type or tap mic", text: $transcript)
            .textFieldStyle(.roundedBorder)
        VoiceInputButton(transcript: $transcript, isRecording: $recording, isDisabled: false)
    }
    .padding()
}
