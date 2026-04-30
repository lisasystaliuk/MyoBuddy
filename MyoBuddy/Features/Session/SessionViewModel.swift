import Foundation
import OSLog
import SwiftData

@MainActor
@Observable
final class SessionViewModel {
    enum CrisisOverlay: Sendable, Equatable {
        case hidden
        case shown
    }

    enum SessionError: Sendable, Equatable {
        case rateLimited
        case other
    }

    private(set) var session: Session?
    private(set) var messages: [Message] = []
    private(set) var timerState: SessionTimer.Tick = .notStarted
    private(set) var isStreaming: Bool = false
    private(set) var streamingDraft: String = ""
    private(set) var crisisOverlay: CrisisOverlay = .hidden
    private(set) var lastError: SessionError?

    private let llmProvider: any LLMProvider
    private let detector: CrisisDetector
    private let modelContext: ModelContext
    private let systemPrompt: String
    private let memoryStore: MemoryStore
    private let memoryExtractor: MemoryExtractor
    private let sharedState = SharedState.shared

    private var timer: SessionTimer?
    private var timerTask: Task<Void, Never>?
    private var streamTask: Task<Void, Never>?
    private var lastUserText: String?

    init(
        llmProvider: any LLMProvider,
        detector: CrisisDetector,
        modelContext: ModelContext,
        systemPrompt: String
    ) {
        self.llmProvider = llmProvider
        self.detector = detector
        self.modelContext = modelContext
        self.systemPrompt = systemPrompt
        let store = MemoryStore(modelContext: modelContext)
        self.memoryStore = store
        self.memoryExtractor = MemoryExtractor(llmProvider: llmProvider, memoryStore: store)
    }

    // MARK: - Lifecycle

    func startSession(duration: Int, task: String, mood: String?) {
        guard session == nil else { return }
        let new = Session(durationMinutes: duration, task: task, moodNote: mood)
        modelContext.insert(new)
        session = new
        messages = []

        let timer = SessionTimer(durationMinutes: duration)
        self.timer = timer
        timer.start()
        Haptics.sessionStart()

        let endsAt = Date().addingTimeInterval(TimeInterval(duration * 60))
        sharedState.saveRunning(sessionID: new.id, endsAt: endsAt, task: task)

        timerTask = Task { [weak self] in
            guard let self else { return }
            for await tick in timer.ticks {
                self.timerState = tick
                if case .finished = tick {
                    await self.onTimerEnd()
                    return
                }
            }
        }
    }

    func endEarly() {
        streamTask?.cancel()
        timerTask?.cancel()
        timer?.cancel()
        session?.state = .abandoned
        isStreaming = false
        streamingDraft = ""
        sharedState.saveIdle()
    }

    func pause() {
        guard let session, case .running(let remaining) = timerState else { return }
        timer?.pause()
        sharedState.savePaused(sessionID: session.id, remainingSeconds: remaining, task: session.task)
    }

    func resume() {
        guard let session, case .running(let remaining) = timerState else { return }
        timer?.resume()
        let endsAt = Date().addingTimeInterval(TimeInterval(remaining))
        sharedState.saveRunning(sessionID: session.id, endsAt: endsAt, task: session.task)
    }

    func dismissCrisisOverlay() { crisisOverlay = .hidden }
    func dismissError() { lastError = nil }

    // MARK: - Messages

    func sendUserMessage(_ text: String) {
        guard let session, !isStreaming else { return }
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }

        if case .triggered = detector.check(trimmed) {
            crisisOverlay = .shown
            Haptics.crisis()
            return
        }

        lastUserText = trimmed
        let userMsg = Message(sessionID: session.id, role: "user", content: trimmed)
        session.messages.append(userMsg)
        modelContext.insert(userMsg)
        messages.append(userMsg)

        streamTask = Task { await self.streamReply(closing: false) }
    }

    func retry() {
        guard !isStreaming, lastError != nil else { return }
        lastError = nil
        streamTask = Task { await self.streamReply(closing: false) }
    }

    func onTimerEnd() async {
        streamTask?.cancel()
        isStreaming = false
        streamingDraft = ""
        Haptics.timerEnd()
        await streamReply(closing: true)
        if let session {
            session.state = .completed
            sharedState.saveIdle()
            let extractor = memoryExtractor
            Task { await extractor.extractMemories(from: session) }
        }
    }

    // MARK: - LLM streaming

    private func streamReply(closing: Bool) async {
        guard let session else { return }
        isStreaming = true
        streamingDraft = ""

        await ensureSummaryIfNeeded(session: session)
        let context = buildContext(for: session, closing: closing)

        do {
            for try await chunk in llmProvider.send(messages: context) {
                if Task.isCancelled {
                    isStreaming = false
                    streamingDraft = ""
                    return
                }
                streamingDraft += chunk.delta
                if chunk.isFinal { break }
            }
            let finalText = streamingDraft
            streamingDraft = ""
            isStreaming = false
            if !finalText.isEmpty {
                let botMsg = Message(sessionID: session.id, role: "assistant", content: finalText)
                session.messages.append(botMsg)
                modelContext.insert(botMsg)
                messages.append(botMsg)
            }
        } catch let error as LLMError {
            isStreaming = false
            streamingDraft = ""
            switch error {
            case .rateLimited: lastError = .rateLimited
            default: lastError = .other
            }
            Self.logger.error("LLM stream failed: \(String(describing: error), privacy: .public)")
        } catch is CancellationError {
            isStreaming = false
            streamingDraft = ""
        } catch {
            isStreaming = false
            streamingDraft = ""
            lastError = .other
            Self.logger.error("LLM stream failed: \(String(describing: error), privacy: .public)")
        }
    }

    // MARK: - Context window

    private func ensureSummaryIfNeeded(session: Session) async {
        let userTurns = messages.filter { $0.role == "user" }.count
        guard userTurns >= 16, session.summary == nil else { return }

        let firstHalf = Array(messages.prefix(30))
        var summarizeContext: [ChatMessage] = [
            ChatMessage(
                role: .system,
                content: "Summarize this body-doubling chat in two short lines. Capture the user's task and current emotional context. Be specific but compact."
            )
        ]
        for m in firstHalf {
            guard let role = ChatMessage.Role(rawValue: m.role) else { continue }
            summarizeContext.append(ChatMessage(role: role, content: m.content))
        }

        var summary = ""
        do {
            for try await chunk in llmProvider.send(messages: summarizeContext) {
                summary += chunk.delta
                if chunk.isFinal { break }
            }
            session.summary = summary.trimmingCharacters(in: .whitespacesAndNewlines)
        } catch {
            Self.logger.error("Summary failed: \(String(describing: error), privacy: .public)")
        }
    }

    private func buildContext(for session: Session, closing: Bool) -> [ChatMessage] {
        var context: [ChatMessage] = []

        var systemContent = systemPrompt
        let relevant = memoryStore.fetchRelevant(for: session.task, limit: 5)
        if !relevant.isEmpty {
            let lines = relevant.map { "- \($0.content)" }.joined(separator: "\n")
            let block = "[USER CONTEXT — use sparingly, do not parrot back]\n\(lines)"
            systemContent = systemContent.isEmpty ? block : systemContent + "\n\n" + block
            for m in relevant { memoryStore.markReferenced(m) }
        }
        if !systemContent.isEmpty {
            context.append(ChatMessage(role: .system, content: systemContent))
        }

        let messagesToInclude: [Message]
        if let summary = session.summary, !summary.isEmpty, messages.count > 30 {
            context.append(ChatMessage(
                role: .assistant,
                content: "[Earlier in this session: \(summary)]"
            ))
            messagesToInclude = Array(messages.dropFirst(30))
        } else {
            messagesToInclude = messages
        }

        var firstUserSeen = false
        for m in messagesToInclude {
            guard let role = ChatMessage.Role(rawValue: m.role) else { continue }
            var content = m.content
            if role == .user, !firstUserSeen {
                content = Self.tagged(
                    mode: "in_session",
                    duration: session.durationMinutes,
                    task: session.task,
                    turn: 1,
                    body: content
                )
                firstUserSeen = true
            }
            context.append(ChatMessage(role: role, content: content))
        }

        if closing {
            let userTurns = messages.filter { $0.role == "user" }.count
            let trigger = Self.tagged(
                mode: "closing",
                duration: session.durationMinutes,
                task: session.task,
                turn: userTurns + 1,
                body: ""
            )
            context.append(ChatMessage(role: .user, content: trigger))
        }
        return context
    }

    private static func tagged(
        mode: String, duration: Int, task: String, turn: Int, body: String
    ) -> String {
        let header = "[MODE: \(mode)] [DURATION: \(duration)] [TASK: \(task)] [TURN: \(turn)]"
        return body.isEmpty ? header : "\(header)\n\(body)"
    }

    private static let logger = Logger(subsystem: "MyoBuddy", category: "Session")
}
