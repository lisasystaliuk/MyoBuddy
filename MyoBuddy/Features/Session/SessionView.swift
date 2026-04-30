import SwiftData
import SwiftUI

struct SessionView: View {
    let durationMinutes: Int
    let task: String

    @State private var viewModel: SessionViewModel
    @State private var inputText: String = ""
    @State private var showEndConfirm = false
    @State private var isRecording = false
    @Environment(\.dismiss) private var dismiss

    init(
        llmProvider: any LLMProvider,
        crisisDetector: CrisisDetector,
        modelContext: ModelContext,
        systemPrompt: String,
        durationMinutes: Int,
        task: String
    ) {
        self.durationMinutes = durationMinutes
        self.task = task
        _viewModel = State(wrappedValue: SessionViewModel(
            llmProvider: llmProvider,
            detector: crisisDetector,
            modelContext: modelContext,
            systemPrompt: systemPrompt
        ))
    }

    var body: some View {
        // Wrap in NavigationStack so the toolbar renders — without one the
        // End early button has nowhere to live and never appears.
        NavigationStack {
            VStack(spacing: 0) {
                timerHeader
                messageList
                inputBar
            }
            .background(Color.appBackground)
            .navigationTitle("")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("End early") { showEndConfirm = true }
                        .accessibilityLabel("End session early")
                }
            }
        }
        .alert("End session early?", isPresented: $showEndConfirm) {
            Button("End", role: .destructive) {
                viewModel.endEarly()
                dismiss()
            }
            Button("Keep going", role: .cancel) {}
        } message: {
            Text("Your messages so far will be saved.")
        }
        .sheet(isPresented: Binding(
            get: { viewModel.crisisOverlay == .shown },
            set: { if !$0 { viewModel.dismissCrisisOverlay() } }
        )) {
            CrisisResourceCard { viewModel.dismissCrisisOverlay() }
                .padding()
                .presentationDetents([.medium])
        }
        .onAppear {
            if case .notStarted = viewModel.timerState {
                viewModel.startSession(duration: durationMinutes, task: task, mood: nil)
            }
        }
    }

    private var timerHeader: some View {
        VStack(spacing: Spacing.small) {
            Text(timerText)
                .font(.appTimer)
                .foregroundStyle(Color.appText)
                .accessibilityLabel(timerAccessibility)
            Text(task)
                .font(.appBodyLarge)
                .foregroundStyle(Color.appTextMuted)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, Spacing.large)
        .background(.thinMaterial)
    }

    private var timerText: String {
        switch viewModel.timerState {
        case .notStarted: "--:--"
        case .running(let r): String(format: "%02d:%02d", r / 60, r % 60)
        case .finished: "00:00"
        }
    }

    private var timerAccessibility: String {
        switch viewModel.timerState {
        case .notStarted: "Timer not started"
        case .running(let r): "\(r / 60) minutes \(r % 60) seconds remaining"
        case .finished: "Session complete"
        }
    }

    private var messageList: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(alignment: .leading, spacing: Spacing.small) {
                    ForEach(viewModel.messages, id: \.id) { msg in
                        MessageBubble(message: msg).id(msg.id)
                    }
                    streamingOrTyping
                    if let err = viewModel.lastError {
                        ErrorCard(
                            kind: err == .rateLimited ? .rateLimited : .other,
                            onRetry: { viewModel.retry() },
                            onDismiss: { viewModel.dismissError() }
                        )
                        .id("error")
                    }
                }
                .padding(.horizontal, Spacing.large)
                .padding(.vertical, Spacing.medium)
            }
            .onChange(of: viewModel.messages.count) { _, _ in
                if let last = viewModel.messages.last?.id {
                    withAnimation(.easeOut(duration: 0.2)) {
                        proxy.scrollTo(last, anchor: .bottom)
                    }
                }
            }
            .onChange(of: viewModel.streamingDraft) { _, _ in
                if viewModel.isStreaming {
                    proxy.scrollTo("streaming", anchor: .bottom)
                }
            }
            .onChange(of: viewModel.lastError) { _, new in
                if new != nil { proxy.scrollTo("error", anchor: .bottom) }
            }
        }
    }

    @ViewBuilder
    private var streamingOrTyping: some View {
        if viewModel.isStreaming {
            if viewModel.streamingDraft.isEmpty {
                HStack {
                    TypingIndicator()
                    Spacer(minLength: 40)
                }
                .id("typing")
            } else {
                // No outer .animation modifier here — the inner Text's
                // contentTransition(.opacity) handles the smooth crossfade,
                // and adding frame animation on top makes the bubble lag
                // behind the text content (visible as text being clipped to
                // the previous frame's width).
                MessageBubble(role: "assistant", content: viewModel.streamingDraft)
                    .id("streaming")
            }
        }
    }

    private var inputBar: some View {
        HStack(spacing: Spacing.small) {
            TextField("Type something…", text: $inputText, axis: .vertical)
                .textFieldStyle(.roundedBorder)
                .lineLimit(1...4)
                .disabled(viewModel.isStreaming)
                .accessibilityLabel("Message input")
            VoiceInputButton(transcript: $inputText, isRecording: $isRecording, isDisabled: viewModel.isStreaming)
            Button {
                let toSend = inputText
                inputText = ""
                viewModel.sendUserMessage(toSend)
            } label: {
                Image(systemName: "arrow.up.circle.fill").font(.title)
            }
            .disabled(
                inputText.trimmingCharacters(in: .whitespaces).isEmpty || viewModel.isStreaming || isRecording
            )
            .accessibilityLabel("Send message")
        }
        .padding(.horizontal, Spacing.large)
        .padding(.vertical, Spacing.medium)
        .background(.bar)
    }
}
