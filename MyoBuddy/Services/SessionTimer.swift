import Foundation

@MainActor
final class SessionTimer {
    nonisolated enum Tick: Sendable, Equatable {
        case notStarted
        case running(remainingSeconds: Int)
        case finished
    }

    nonisolated let ticks: AsyncStream<Tick>

    private let totalDuration: TimeInterval
    private let tickInterval: Duration
    private let continuation: AsyncStream<Tick>.Continuation
    private var endTime: Date?
    private var pausedRemaining: TimeInterval?
    private var tickTask: Task<Void, Never>?

    init(durationSeconds: Int, tickInterval: Duration = .seconds(1)) {
        self.totalDuration = TimeInterval(durationSeconds)
        self.tickInterval = tickInterval
        let (stream, continuation) = AsyncStream.makeStream(of: Tick.self)
        self.ticks = stream
        self.continuation = continuation
        continuation.yield(.notStarted)
    }

    convenience init(durationMinutes: Int, tickInterval: Duration = .seconds(1)) {
        self.init(durationSeconds: durationMinutes * 60, tickInterval: tickInterval)
    }

    func start() {
        guard endTime == nil, pausedRemaining == nil else { return }
        endTime = Date().addingTimeInterval(totalDuration)
        startTickLoop()
    }

    func pause() {
        guard let end = endTime, pausedRemaining == nil else { return }
        // Snapshot remaining wall-clock time at the pause moment.
        // Combined with rebuilding endTime on resume, this means a paused
        // timer doesn't drift even if the app spends time backgrounded.
        pausedRemaining = end.timeIntervalSince(Date())
        tickTask?.cancel()
        tickTask = nil
    }

    func resume() {
        guard let remaining = pausedRemaining, remaining > 0 else { return }
        endTime = Date().addingTimeInterval(remaining)
        pausedRemaining = nil
        startTickLoop()
    }

    func cancel() {
        tickTask?.cancel()
        tickTask = nil
        endTime = nil
        pausedRemaining = nil
        continuation.finish()
    }

    private func startTickLoop() {
        tickTask?.cancel()
        let interval = tickInterval
        tickTask = Task { [weak self] in
            while !Task.isCancelled {
                guard let self else { return }
                let done = self.emitTick()
                if done { return }
                try? await Task.sleep(for: interval)
            }
        }
    }

    private func emitTick() -> Bool {
        guard let end = endTime else { return true }
        // Date math means a tick correctly reflects wall-clock remaining,
        // even after Task.sleep was suspended during backgrounding.
        let remaining = end.timeIntervalSince(Date())
        if remaining <= 0 {
            continuation.yield(.finished)
            continuation.finish()
            endTime = nil
            return true
        }
        let secs = Int(remaining.rounded(.up))
        continuation.yield(.running(remainingSeconds: secs))
        return false
    }
}
