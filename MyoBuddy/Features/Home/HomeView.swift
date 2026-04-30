import SwiftData
import SwiftUI

struct HomeView: View {
    let llmProvider: any LLMProvider
    let crisisDetector: CrisisDetector
    let systemPrompt: String

    @Environment(\.modelContext) private var modelContext
    @State private var viewModel = HomeViewModel()
    @State private var showAbout = false
    @State private var showVoiceTutorial = false
    @AppStorage("hasSeenVoiceTutorial") private var hasSeenVoiceTutorial = false

    var body: some View {
        NavigationStack {
            ZStack {
                Color.appBackground.ignoresSafeArea()

                VStack(spacing: Spacing.xlarge) {
                    Spacer()
                    mascot
                    Text("Hi. Ready when you are.")
                        .font(.appBodyLarge)
                        .foregroundStyle(Color.appTextMuted)
                    Spacer()
                    startButton
                    Spacer()
                    historyLink
                }
                .padding(.horizontal, Spacing.xlarge)
                .padding(.bottom, Spacing.large)
            }
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        showAbout = true
                    } label: {
                        Image(systemName: "info.circle")
                    }
                    .accessibilityLabel("About")
                }
            }
            .navigationDestination(for: HistoryRoute.self) { _ in HistoryView() }
            .sheet(isPresented: $viewModel.isConfigSheetShowing) {
                StartSessionSheet(viewModel: viewModel)
                    .presentationDetents([.medium])
            }
            .sheet(item: Binding(
                get: { viewModel.pendingSession },
                set: { if $0 == nil { viewModel.clearPendingSession() } }
            )) { pending in
                SessionView(
                    llmProvider: llmProvider,
                    crisisDetector: crisisDetector,
                    modelContext: modelContext,
                    systemPrompt: systemPrompt,
                    durationMinutes: pending.durationMinutes,
                    task: pending.task
                )
                .interactiveDismissDisabled()
            }
            .sheet(isPresented: $showAbout) { AboutSheet() }
        }
        .overlay {
            if showVoiceTutorial {
                VoiceTutorialOverlay {
                    withAnimation(.easeOut(duration: 0.25)) {
                        showVoiceTutorial = false
                    }
                    hasSeenVoiceTutorial = true
                }
                .transition(.opacity.combined(with: .scale(scale: 0.96)))
                .zIndex(1)
            }
        }
        .onAppear {
            if !hasSeenVoiceTutorial {
                // Slight delay so HomeView's mascot and copy are visible
                // behind the tutorial card — gives the user a sense of where
                // they are before the overlay arrives.
                Task { @MainActor in
                    try? await Task.sleep(for: .milliseconds(500))
                    withAnimation(.spring(response: 0.4, dampingFraction: 0.85)) {
                        showVoiceTutorial = true
                    }
                }
            }
        }
    }

    // MARK: - Pieces

    private var mascot: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 32)
                .fill(LinearGradient(
                    colors: [.palettePink, .paletteLavender, .paletteButter],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                ))
                .frame(width: 120, height: 120)
            Image(systemName: "sparkles")
                .font(.system(size: 48, weight: .semibold))
                .foregroundStyle(.white)
        }
        .shadow(color: Color.palettePink.opacity(0.4), radius: 12, y: 6)
        .accessibilityHidden(true)
    }

    private var startButton: some View {
        Button {
            viewModel.openConfigSheet()
        } label: {
            Text("Start a session")
                .font(.appButton)
                .frame(maxWidth: .infinity)
                .padding(.vertical, Spacing.medium)
        }
        .buttonStyle(.borderedProminent)
        .tint(Color.appAccent)
        .foregroundStyle(Color.appText)
        .accessibilityHint("Opens a sheet to configure a focus session")
    }

    private var historyLink: some View {
        HStack {
            Spacer()
            NavigationLink(value: HistoryRoute.history) {
                Image(systemName: "clock.arrow.circlepath")
                    .font(.title2)
                    .foregroundStyle(Color.appTextMuted)
                    .padding(Spacing.small)
            }
            .accessibilityLabel("View session history")
        }
    }

    enum HistoryRoute: Hashable {
        case history
    }
}

// MARK: - Configuration sheet

private struct StartSessionSheet: View {
    @Bindable var viewModel: HomeViewModel
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Form {
                Section("Duration") {
                    Picker("Length", selection: $viewModel.duration) {
                        Text("1 min").tag(1)
                        Text("15 min").tag(15)
                        Text("25 min").tag(25)
                        Text("45 min").tag(45)
                    }
                    .pickerStyle(.segmented)
                }
                Section("What are we focusing on?") {
                    HStack(spacing: Spacing.small) {
                        TextField("e.g. inbox, schoolwork…", text: $viewModel.task, axis: .vertical)
                            .lineLimit(1...3)
                        VoiceInputButton(transcript: $viewModel.task, isRecording: nil, isDisabled: false)
                    }
                }
                Section("How are you feeling? (optional)") {
                    TextField("anything goes", text: $viewModel.mood, axis: .vertical)
                        .lineLimit(1...3)
                }
            }
            .navigationTitle("New session")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Begin") { viewModel.begin() }
                        .disabled(!viewModel.canBegin)
                }
            }
        }
    }
}

#Preview {
    HomeView(
        llmProvider: MockLLMProvider(),
        crisisDetector: CrisisDetector(),
        systemPrompt: ""
    )
    .modelContainer(for: [Session.self, Message.self, UserProfile.self], inMemory: true)
}
