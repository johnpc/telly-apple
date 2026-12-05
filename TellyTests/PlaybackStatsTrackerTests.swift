import Testing
@testable import Telly

/// The pure lifecycle statistics: time to first frame from load → playing,
/// stalls counted only after playing, the last error remembered, a new load
/// resetting everything, and the digest / resolution formatting.
struct PlaybackStatsTrackerTests {
    @Test func firstFrameStallsAndErrorAreDerivedFromTransitions() {
        var tracker = PlaybackStatsTracker()
        tracker.onLoad("http://h/live/u/p/1.ts", atMs: 1_000)
        tracker.observe(.buffering, atMs: 1_100)          // pre-roll: not a stall
        tracker.observe(.playing, atMs: 1_850)
        tracker.observe(.playing, atMs: 2_000)            // repeated state: no-op
        tracker.observe(.buffering, atMs: 3_000)          // stall 1
        tracker.observe(.playing, atMs: 3_400)
        tracker.observe(.reconnecting(ReconnectAttempt(number: 1, total: 4)), atMs: 5_000)       // stall 2
        tracker.observe(.error("Connection lost"), atMs: 9_000)
        let stats = tracker.stats
        #expect(stats.container == "MPEG-TS")
        #expect(stats.timeToFirstFrameMs == 850)
        #expect(stats.stallCount == 2)
        #expect(stats.lastError == "Connection lost")
    }

    @Test func newLoadResetsEverything() {
        var tracker = PlaybackStatsTracker()
        tracker.onLoad("http://h/a.m3u8", atMs: 0)
        tracker.observe(.playing, atMs: 300)
        tracker.observe(.buffering, atMs: 400)
        tracker.onLoad("http://h/b.mp4", atMs: 1_000)
        #expect(tracker.stats == PlaybackStats(container: "MP4"))
        tracker.observe(.playing, atMs: 1_200)
        #expect(tracker.stats.timeToFirstFrameMs == 200 && tracker.stats.stallCount == 0)
    }

    @Test func idleAndEndedAreNeutral() {
        var tracker = PlaybackStatsTracker()
        tracker.onLoad("x", atMs: 0)
        tracker.observe(.idle, atMs: 1)
        tracker.observe(.ended, atMs: 2)
        #expect(tracker.stats == PlaybackStats())
    }

    @Test func resolutionAndSummaryFormat() {
        var stats = PlaybackStats()
        #expect(stats.resolution == nil)
        #expect(stats.summary == "container —; video — ; audio —; bitrate —; first frame —; stalls 0; dropped —; error —")
        stats.width = 1280; stats.height = 720; stats.bitrateKbps = 1_500; stats.droppedFrames = 0
        #expect(stats.resolution == "1280×720")
        #expect(stats.summary.contains("video — 1280×720; audio —; bitrate 1500 kb/s") && stats.summary.contains("dropped 0"))
    }
}
