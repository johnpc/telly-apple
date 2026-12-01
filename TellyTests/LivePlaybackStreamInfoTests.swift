import Testing
@testable import Telly

/// The stream-info slice of the live model: the card opens from the quick-bar
/// slot and refreshes its stats on the tick only while up; a session is begun
/// on start / tune and recorded (with the engine's stats) on tune and close.
@MainActor
struct LivePlaybackStreamInfoTests {
    private func ch(_ id: Int) -> ChannelEntity {
        ChannelEntity(id: id, playlistId: 1, number: id, sortIndex: id,
                      source: ChannelSource(name: "Ch\(id)", groupTitle: "Live", streamUrl: "http://h/live/u/p/\(id).ts"))
    }

    private func rig() -> (LivePlaybackModel, FakePlayerEngine, () -> [PlaybackSessionSummary]) {
        let engine = FakePlayerEngine()
        final class Log { var sessions: [PlaybackSessionSummary] = [] }
        let log = Log()
        var clock = 100
        let model = LivePlaybackModel(engine: engine, channels: [ch(1), ch(2)], now: { clock += 10; return clock },
                                      persistLastChannel: { _ in }, loadLastChannel: { nil }, onExitToGuide: {})
        model.recordSession = { log.sessions.append($0) }
        return (model, engine, { log.sessions })
    }

    @Test func quickBarSlotOpensTheCardWithTheEngineStats() {
        let (model, engine, _) = rig()
        model.start()
        engine.stats.videoCodec = "H264"
        model.onQuickBarAction(.streamInfo)
        #expect(model.streamInfoActive && model.overlay == .pushed(.streamInfo, back: .quickBar))
        #expect(model.liveStats.videoCodec == "H264")
        engine.stats.stallCount = 3
        model.tick()
        #expect(model.liveStats.stallCount == 3)
        _ = model.onKey(.back)
        #expect(!model.streamInfoActive && model.overlay == .quickBar)
        engine.stats.stallCount = 4
        model.tick()
        #expect(model.liveStats.stallCount == 3)         // not refreshed while the card is down
    }

    @Test func sessionsAreRecordedOnTuneAndClose() {
        let (model, engine, sessions) = rig()
        model.start()
        #expect(model.currentSession?.channelName == "Ch1" && sessions().isEmpty)
        engine.stats.timeToFirstFrameMs = 700
        model.tune(ch(2))
        #expect(sessions().map(\.channelName) == ["Ch1"])
        #expect(sessions()[0].stats.timeToFirstFrameMs == 700)
        #expect(sessions()[0].streamUrl == "http://h/live/u/p/1.ts" && sessions()[0].startedAtMs == 110)
        engine.stats.stallCount = 2
        model.close()
        #expect(sessions().map(\.channelName) == ["Ch1", "Ch2"] && sessions()[1].stats.stallCount == 2)
        #expect(model.currentSession == nil)
        model.close()                                     // nothing open: no duplicate record
        #expect(sessions().count == 2)
    }

    @Test func enginesWithoutStatsReportTheEmptyDefault() {
        #if DEBUG
        #expect(DebugVodEngine(positionMs: 0, durationMs: 1).stats == PlaybackStats())
        #endif
    }
}
