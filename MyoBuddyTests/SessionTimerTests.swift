import XCTest
@testable import MyoBuddy

@MainActor
final class SessionTimerTests: XCTestCase {

    /// Drains the AsyncStream up to the first matching predicate or until the
    /// stream finishes, with a generous timeout so tests don't hang indefinitely.
    private func collect(
        from timer: SessionTimer,
        until predicate: @Sendable @escaping (SessionTimer.Tick) -> Bool,
        timeout: Duration = .seconds(3)
    ) async -> [SessionTimer.Tick] {
        await withTaskGroup(of: [SessionTimer.Tick]?.self) { group in
            group.addTask {
                var collected: [SessionTimer.Tick] = []
                for await tick in timer.ticks {
                    collected.append(tick)
                    if predicate(tick) { return collected }
                }
                return collected
            }
            group.addTask {
                try? await Task.sleep(for: timeout)
                return nil
            }
            for await result in group {
                if let result {
                    group.cancelAll()
                    return result
                }
            }
            return []
        }
    }

    // MARK: - Initial state

    func test_initialState_isNotStarted() async {
        let timer = SessionTimer(durationSeconds: 1, tickInterval: .milliseconds(20))
        var iter = timer.ticks.makeAsyncIterator()
        let first = await iter.next()
        XCTAssertEqual(first, .notStarted)
    }

    // MARK: - Start emits running

    func test_start_emitsRunning() async {
        let timer = SessionTimer(durationSeconds: 2, tickInterval: .milliseconds(20))
        timer.start()
        let ticks = await collect(from: timer) { tick in
            if case .running = tick { return true }
            return false
        }
        let foundRunning = ticks.contains {
            if case .running = $0 { return true }
            return false
        }
        XCTAssertTrue(foundRunning, "expected at least one .running tick, got: \(ticks)")
    }

    // MARK: - Reaches finished

    func test_completes_emitsFinished() async {
        let timer = SessionTimer(durationSeconds: 1, tickInterval: .milliseconds(20))
        timer.start()
        let ticks = await collect(from: timer) { $0 == .finished }
        XCTAssertEqual(ticks.last, .finished, "stream tail: \(ticks.suffix(5))")
    }

    // MARK: - Remaining seconds decreases

    func test_running_remainingSecondsDecreases() async {
        let timer = SessionTimer(durationSeconds: 2, tickInterval: .milliseconds(20))
        timer.start()
        let ticks = await collect(from: timer) { $0 == .finished }
        let remainings = ticks.compactMap { tick -> Int? in
            if case .running(let r) = tick { return r }
            return nil
        }
        // The seconds-remaining trace should be monotonically non-increasing.
        XCTAssertFalse(remainings.isEmpty)
        for (a, b) in zip(remainings, remainings.dropFirst()) {
            XCTAssertLessThanOrEqual(b, a, "remainings: \(remainings)")
        }
    }

    // MARK: - Pause prevents finish

    func test_pause_preventsFinish() async throws {
        // Total duration 1s. If we pause early and wait well past it, the
        // timer must NOT have emitted .finished — proving pause halted the
        // count-down rather than just suppressing tick emissions.
        let timer = SessionTimer(durationSeconds: 1, tickInterval: .milliseconds(20))
        timer.start()
        try await Task.sleep(for: .milliseconds(80))
        timer.pause()
        try await Task.sleep(for: .milliseconds(1500))

        // Race the stream against a short timeout. If .finished arrives,
        // pause failed; if the timeout wins, the timer is correctly stalled.
        let sawFinished = await withTaskGroup(of: Bool.self) { group in
            group.addTask {
                for await tick in timer.ticks {
                    if tick == .finished { return true }
                }
                return false
            }
            group.addTask {
                try? await Task.sleep(for: .milliseconds(200))
                return false
            }
            let result = await group.next() ?? false
            group.cancelAll()
            return result
        }
        XCTAssertFalse(sawFinished, "pause should prevent the .finished tick")
    }

    // MARK: - Resume continues

    func test_resume_continuesAfterPause() async throws {
        let timer = SessionTimer(durationSeconds: 2, tickInterval: .milliseconds(20))
        timer.start()
        try await Task.sleep(for: .milliseconds(80))
        timer.pause()
        try await Task.sleep(for: .milliseconds(150))
        timer.resume()
        let ticks = await collect(from: timer) { $0 == .finished }
        XCTAssertEqual(ticks.last, .finished)
    }

    // MARK: - Pause preserves remaining (Date math)

    func test_pause_preservesRemaining_throughElapsedWallClock() async throws {
        // Simulates app being backgrounded during a pause: the remaining
        // duration should still match what was banked at pause time, not
        // continue counting down.
        let timer = SessionTimer(durationSeconds: 3, tickInterval: .milliseconds(20))
        timer.start()
        try await Task.sleep(for: .milliseconds(80))
        timer.pause()

        let beforeWait = Date()
        try await Task.sleep(for: .milliseconds(500))
        let waitedMS = Int(Date().timeIntervalSince(beforeWait) * 1000)

        timer.resume()
        // Capture the first running tick after resume.
        var iter = timer.ticks.makeAsyncIterator()
        var firstRunning: Int?
        for _ in 0..<20 {
            guard let tick = await iter.next() else { break }
            if case .running(let r) = tick {
                firstRunning = r
                break
            }
        }
        XCTAssertNotNil(firstRunning)
        // Should still be ~2 (we used 80ms of 3s before pause; on resume
        // there are ~2.92s left → ceil = 3). Allow ±1s slack for scheduling.
        if let r = firstRunning {
            XCTAssertGreaterThanOrEqual(r, 2, "remaining=\(r), waited=\(waitedMS)ms")
            XCTAssertLessThanOrEqual(r, 3)
        }
    }

    // MARK: - Cancel ends the stream

    func test_cancel_finishesStream() async throws {
        let timer = SessionTimer(durationSeconds: 5, tickInterval: .milliseconds(20))
        timer.start()
        try await Task.sleep(for: .milliseconds(60))
        timer.cancel()

        // After cancel(), iterating should terminate.
        let ended = await withTaskGroup(of: Bool.self) { group in
            group.addTask {
                for await _ in timer.ticks {}
                return true
            }
            group.addTask {
                try? await Task.sleep(for: .seconds(1))
                return false
            }
            let result = await group.next() ?? false
            group.cancelAll()
            return result
        }
        XCTAssertTrue(ended, "stream should finish after cancel()")
    }
}
