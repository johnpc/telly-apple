import Testing
@testable import Telly

/// The pure stall detector over 1 s samples: a healthy stream is left alone, a
/// drained cushion with no bytes reconnects within `starved` ticks, a dead open
/// times out at `opening`, bytes still arriving are a legitimate fill, a user
/// pause is never a stall, and 30 s of flow reports `.stable` exactly once.
struct StallDetectorTests {
    private func sample(playing: Bool = true, paused: Bool = false, pos: Int, bytes: Int) -> StallSample {
        StallSample(playing: playing, paused: paused, positionMs: pos, demuxBytes: bytes)
    }

    /// Feeds `count` samples built by `make(i)`; returns every non-`.none` verdict.
    private func run(_ detector: inout StallDetector, _ count: Int,
                     _ make: (Int) -> StallSample) -> [StallDetector.Verdict] {
        (0..<count).compactMap { i in
            let verdict = detector.onSample(make(i))
            return verdict == .none ? nil : verdict
        }
    }

    @Test func healthyPlaybackNeverStalls() {
        var detector = StallDetector()
        let verdicts = run(&detector, 25) { sample(pos: $0 * 1_000, bytes: $0 * 30_000) }
        #expect(verdicts.isEmpty)
    }

    @Test func thirtySecondsOfFlowReportsStableOnce() {
        var detector = StallDetector()
        let verdicts = run(&detector, 45) { sample(pos: $0 * 1_000, bytes: $0 * 30_000) }
        #expect(verdicts == [.stable])
    }

    @Test func starvedBufferingAfterPlayingStallsAtTheStarvedLimit() {
        var detector = StallDetector()
        _ = run(&detector, 6) { sample(pos: $0 * 1_000, bytes: $0 * 30_000) }
        // The cushion drained: VLC buffers, the clock and the byte counter freeze.
        let verdicts = run(&detector, 4) { _ in sample(playing: false, pos: 5_000, bytes: 150_000) }
        #expect(verdicts == [.stalled(.starved)])
    }

    @Test func frozenClockWithBytesFlowingIsADecoderStall() {
        var detector = StallDetector(limits: .init(frozen: 3))
        _ = run(&detector, 3) { sample(pos: $0 * 1_000, bytes: $0 * 30_000) }
        let verdicts = run(&detector, 3) { sample(pos: 2_000, bytes: 90_000 + $0 * 30_000) }
        #expect(verdicts == [.stalled(.frozen)])
    }

    @Test func deadOpenTimesOutAtTheOpeningLimit() {
        var detector = StallDetector()
        let verdicts = run(&detector, 8) { _ in sample(playing: false, pos: 0, bytes: 0) }
        #expect(verdicts == [.stalled(.opening)])
        let later = run(&detector, 7) { _ in sample(playing: false, pos: 0, bytes: 0) }
        #expect(later.isEmpty)
    }

    @Test func slowFillWithBytesArrivingIsLeftAloneUntilTheFillingLimit() {
        var detector = StallDetector(limits: .init(filling: 5))
        let early = run(&detector, 4) { sample(playing: false, pos: 0, bytes: ($0 + 1) * 20_000) }
        #expect(early.isEmpty)
        let late = run(&detector, 1) { _ in sample(playing: false, pos: 0, bytes: 200_000) }
        #expect(late == [.stalled(.filling)])
    }

    @Test func playlistPollsBelowTheByteFloorDoNotCountAsFeeding() {
        var detector = StallDetector()
        _ = run(&detector, 3) { sample(pos: $0 * 1_000, bytes: $0 * 30_000) }
        // A stale HLS playlist: ~200 B per poll, no media.
        let verdicts = run(&detector, 4) { sample(playing: false, pos: 2_000, bytes: 60_000 + $0 * 200) }
        #expect(verdicts == [.stalled(.starved)])
    }

    @Test func userPauseIsNeverAStall() {
        var detector = StallDetector()
        _ = run(&detector, 3) { sample(pos: $0 * 1_000, bytes: $0 * 30_000) }
        let verdicts = run(&detector, 20) { _ in sample(paused: true, pos: 2_000, bytes: 60_000) }
        #expect(verdicts.isEmpty)
    }

    @Test func resetStartsFromTheBaselineAgain() {
        var detector = StallDetector()
        _ = run(&detector, 6) { sample(pos: $0 * 1_000, bytes: $0 * 30_000) }
        detector.reset()
        // After a reconnect: a fresh media that has not played is "opening", not "starved".
        let verdicts = run(&detector, 8) { _ in sample(playing: false, pos: 0, bytes: 0) }
        #expect(verdicts == [.stalled(.opening)])
    }

    @Test func recoveryInterruptsTheRunAndResetsStableReporting() {
        var detector = StallDetector(limits: .init(starved: 3, stable: 2))
        var verdicts = run(&detector, 3) { sample(pos: $0 * 1_000, bytes: $0 * 30_000) }
        #expect(verdicts == [.stable])
        verdicts = run(&detector, 2) { _ in sample(playing: false, pos: 2_000, bytes: 60_000) }
        #expect(verdicts.isEmpty)
        verdicts = run(&detector, 3) { sample(pos: 3_000 + $0 * 1_000, bytes: 100_000 + $0 * 30_000) }
        #expect(verdicts == [.stable])
    }
}
