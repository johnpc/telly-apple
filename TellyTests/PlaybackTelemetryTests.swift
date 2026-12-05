import Testing
@testable import Telly

/// The health log's vocabulary (shared with Android's `PlaybackTelemetry`): state
/// changes with the previous state's duration, repeats ignored, stalls /
/// reconnects / budget lines, and a stream label that never leaks credentials.
struct PlaybackTelemetryTests {
    @Test func stateChangesLogThePreviousDurationAndIgnoreRepeats() {
        var lines: [String] = []
        var telemetry = PlaybackTelemetry(startedAtMs: 0) { lines.append($0) }
        telemetry.onState(.buffering, atMs: 500, positionMs: 0)
        telemetry.onState(.playing, atMs: 2_000, positionMs: 100)
        telemetry.onState(.playing, atMs: 2_500, positionMs: 200)
        telemetry.onState(.reconnecting(ReconnectAttempt(number: 1, total: 4)), atMs: 9_000, positionMs: 6_000)
        #expect(lines == [
            "state idle -> buffering after 500ms at 0ms",
            "state buffering -> playing after 1500ms at 100ms",
            "state playing -> reconnecting 1/4 after 7000ms at 6000ms",
        ])
    }

    @Test func tuneStallReconnectAndBudgetLines() {
        var lines: [String] = []
        let telemetry = PlaybackTelemetry { lines.append($0) }
        telemetry.onLoad("http://user:pw@iptv.example:8080/live/user/pw/12345.ts?token=abc")
        telemetry.onStall(.starved, positionMs: 6_000, demuxBytes: 180_000)
        telemetry.onReconnect(ReconnectAttempt(number: 2, total: 4), delayMs: 2_000)
        telemetry.onBudgetSpent()
        telemetry.onStable()
        #expect(lines == [
            "tune iptv.example:8080/…/12345.ts",
            "STALL starved: no progress at 6000ms, 180000 bytes demuxed",
            "reconnect 2/4 in 2000ms",
            "reconnect budget spent",
            "budget reset after stable playback",
        ])
    }

    @Test func streamLabelKeepsHostAndLastSegmentNeverCredentials() {
        #expect(PlaybackTelemetry.streamLabel("http://user:pw@iptv.example:8080/live/user/pw/12345.ts?token=abc")
                == "iptv.example:8080/…/12345.ts")
        #expect(PlaybackTelemetry.streamLabel("https://cdn.example") == "cdn.example")
        #expect(PlaybackTelemetry.streamLabel("https://cdn.example/") == "cdn.example")
        #expect(PlaybackTelemetry.streamLabel("http://127.0.0.1:8095/iffy/stall;at=8;for=30/stream.ts")
                == "127.0.0.1:8095/…/stream.ts")
        #expect(PlaybackTelemetry.streamLabel("").isEmpty)
    }
}
