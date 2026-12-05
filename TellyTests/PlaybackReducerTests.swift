import Testing
@testable import Telly

/// The reconnect state machine: lifecycle transitions, backoff schedule, budget
/// exhaustion and reset semantics — all without a live VLC player.
struct PlaybackReducerTests {
    @Test func startsIdle() {
        let reducer = PlaybackReducer()
        #expect(reducer.state == .idle)
    }

    @Test func loadBuffers() {
        var reducer = PlaybackReducer()
        reducer.onLoad()
        #expect(reducer.state == .buffering)
    }

    @Test func bufferingEvent() {
        var reducer = PlaybackReducer()
        reducer.onBuffering()
        #expect(reducer.state == .buffering)
    }

    @Test func playingTransitions() {
        var reducer = PlaybackReducer()
        reducer.onPlaying()
        #expect(reducer.state == .playing)
    }

    @Test func endedTransitions() {
        var reducer = PlaybackReducer()
        reducer.onEnded()
        #expect(reducer.state == .ended)
    }

    @Test func finiteEndedFinishes() {
        var reducer = PlaybackReducer()
        reducer.onLoad()
        let effect = reducer.onVlcState(.ended)
        #expect(effect == nil)
        #expect(reducer.state == .ended)
    }

    @Test func liveEndedReconnects() {
        var reducer = PlaybackReducer()
        reducer.isLive = true
        reducer.onLoad()
        let effect = reducer.onVlcState(.ended)
        #expect(effect == .reconnect(delayMs: 1_000))
        #expect(reducer.state == .reconnecting(ReconnectAttempt(number: 1, total: 4)))
    }

    @Test func liveEndedFailsWhenBudgetSpent() {
        var reducer = PlaybackReducer()
        reducer.isLive = true
        reducer.onLoad()
        for _ in 0..<4 { _ = reducer.onVlcState(.ended) }
        let effect = reducer.onVlcState(.ended)
        #expect(effect == .fail)
        #expect(reducer.state == .error(PlaybackReducer.connectionLostMessage))
    }

    @Test func stoppedReturnsToIdle() {
        var reducer = PlaybackReducer()
        reducer.onPlaying()
        reducer.onStopped()
        #expect(reducer.state == .idle)
    }

    @Test func firstErrorReconnectsAfterOneSecond() {
        var reducer = PlaybackReducer()
        reducer.onLoad()
        let effect = reducer.onError("drop")
        #expect(effect == .reconnect(delayMs: 1_000))
        #expect(reducer.state == .reconnecting(ReconnectAttempt(number: 1, total: 4)))
    }

    @Test func successiveErrorsDoubleAndCap() {
        var reducer = PlaybackReducer()
        reducer.onLoad()
        let delays = (0..<4).map { _ -> Int in
            if case let .reconnect(d) = reducer.onError("drop") { return d }
            return -1
        }
        #expect(delays == [1_000, 2_000, 4_000, 8_000])
    }

    @Test func budgetSpentFails() {
        var reducer = PlaybackReducer()
        reducer.onLoad()
        for _ in 0..<4 { _ = reducer.onError("drop") }
        let effect = reducer.onError("fatal")
        #expect(effect == .fail)
        #expect(reducer.state == .error("fatal"))
    }

    @Test func liveBudgetSpentAlwaysReadsConnectionLost() {
        var reducer = PlaybackReducer()
        reducer.isLive = true
        reducer.onLoad()
        for _ in 0..<4 { _ = reducer.onVlcState(.error) }
        #expect(reducer.onVlcState(.error) == .fail)
        #expect(reducer.state == .error(PlaybackReducer.connectionLostMessage))
    }

    @Test func playingAloneDoesNotRestartBudget() {
        // C13: a stream that flaps every few seconds must run out of budget, so the
        // first frame of a reconnect attempt is not a reset — 30 s of stability is.
        var reducer = PlaybackReducer()
        reducer.onLoad()
        _ = reducer.onError("drop")
        _ = reducer.onError("drop")
        reducer.onPlaying()
        let effect = reducer.onError("drop")
        #expect(effect == .reconnect(delayMs: 4_000))
    }

    @Test func stablePlaybackRestartsBudget() {
        var reducer = PlaybackReducer()
        reducer.onLoad()
        _ = reducer.onError("drop")
        _ = reducer.onError("drop")
        reducer.onPlaying()
        reducer.onStable()
        let effect = reducer.onError("drop")
        #expect(effect == .reconnect(delayMs: 1_000))
    }

    @Test func stallIsADropWithTheConnectionLostMessage() {
        var reducer = PlaybackReducer()
        reducer.onLoad()
        #expect(reducer.onStall() == .reconnect(delayMs: 1_000))
        for _ in 0..<3 { _ = reducer.onStall() }
        #expect(reducer.onStall() == .fail)
        #expect(reducer.state == .error(PlaybackReducer.connectionLostMessage))
    }

    @Test func bufferingDuringAnAttemptKeepsTheReconnectingPill() {
        var reducer = PlaybackReducer()
        reducer.isLive = true
        reducer.onLoad()
        _ = reducer.onVlcState(.ended)
        reducer.onVlcState(.opening)
        reducer.onVlcState(.buffering)
        #expect(reducer.state == .reconnecting(ReconnectAttempt(number: 1, total: 4)))
        reducer.onVlcState(.esAdded)       // demux-time events do not end the attempt
        reducer.onVlcState(.playing)
        #expect(reducer.state == .reconnecting(ReconnectAttempt(number: 1, total: 4)))
        reducer.onProgress()               // the clock advancing does
        #expect(reducer.state == .playing)
        reducer.onVlcState(.buffering)
        #expect(reducer.state == .buffering)
        reducer.onVlcState(.esAdded)
        #expect(reducer.state == .playing)
    }

    @Test func vlcStoppedDuringAnAttemptIsNotAUserStop() {
        // libVLC posts .stopped for the input it tore down after .error; while the
        // retry is pending that must not reset the budget or drop the pill.
        var reducer = PlaybackReducer()
        reducer.onLoad()
        _ = reducer.onVlcState(.error)
        reducer.onVlcState(.stopped)
        #expect(reducer.state == .reconnecting(ReconnectAttempt(number: 1, total: 4)))
        reducer.onVlcState(.buffering)
        #expect(reducer.state == .reconnecting(ReconnectAttempt(number: 1, total: 4)))
        #expect(reducer.onVlcState(.error) == .reconnect(delayMs: 2_000))
        reducer.onProgress()
        reducer.onVlcState(.stopped)          // a real stop once healthy still idles
        #expect(reducer.state == .idle)
    }

    @Test func attemptNumbersCountUpToTheTotal() {
        var reducer = PlaybackReducer()
        reducer.onLoad()
        let numbers = (0..<4).map { _ -> Int in
            _ = reducer.onError("drop")
            if case let .reconnecting(attempt) = reducer.state { return attempt.number }
            return -1
        }
        #expect(numbers == [1, 2, 3, 4])
    }

    @Test func stoppedRestartsBudget() {
        var reducer = PlaybackReducer()
        reducer.onLoad()
        _ = reducer.onError("drop")
        reducer.onStopped()
        reducer.onLoad()
        let effect = reducer.onError("drop")
        #expect(effect == .reconnect(delayMs: 1_000))
    }
}
