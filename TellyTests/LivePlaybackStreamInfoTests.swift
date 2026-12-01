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

    // MARK: - Touch input (the long press that opens the quick-bar)

    @Test func longPressOpensTheQuickBarAndItsOwnReleaseIsNotATap() {
        let engine = FakePlayerEngine()
        var clock = 0
        let model = LivePlaybackModel(engine: engine, channels: [ch(1)], now: { clock },
                                      persistLastChannel: { _ in }, loadLastChannel: { nil },
                                      onExitToGuide: {})
        model.start()
        model.onTouchLongPress()                      // finger held: long-OK
        #expect(model.overlay == .quickBar)
        clock += 400
        model.onTouch(.tap)                           // the same press lifting off
        #expect(model.overlay == .quickBar)           // swallowed, the bar stays
        clock += 400
        model.onTouch(.tap)                           // a real tap afterwards
        #expect(model.overlay == .none)               // dismisses the bar
    }

    @Test func aTapLongAfterAPressIsNeverSwallowed() {
        let engine = FakePlayerEngine()
        var clock = 0
        let model = LivePlaybackModel(engine: engine, channels: [ch(1)], now: { clock },
                                      persistLastChannel: { _ in }, loadLastChannel: { nil },
                                      onExitToGuide: {})
        model.start()
        model.onTouchLongPress()
        clock += LivePlaybackModel.longPressGraceMs + 1
        model.onTouch(.tap)
        #expect(model.overlay == .none)               // the grace expired: a plain tap
    }

    @Test func swipesAreNeverTakenForThePressRelease() {
        let model = LivePlaybackModel(engine: FakePlayerEngine(), channels: [ch(1), ch(2)], now: { 0 },
                                      persistLastChannel: { _ in }, loadLastChannel: { nil },
                                      onExitToGuide: {})
        model.start()
        model.onTouchLongPress()
        // CH± is inert while the quick-bar is up, so the swipe's delivery shows in
        // what it does to the pending release: it consumes it, and the NEXT tap is
        // therefore read as a real tap (it dismisses the bar) rather than swallowed.
        model.onTouch(.swipeUp)
        #expect(model.overlay == .quickBar)
        model.onTouch(.tap)
        #expect(model.overlay == .none)
    }

    @Test func aTapOnBarePlaybackRaisesInfoThroughTheTouchMap() {
        let model = LivePlaybackModel(engine: FakePlayerEngine(), channels: [ch(1)], now: { 0 },
                                      persistLastChannel: { _ in }, loadLastChannel: { nil },
                                      onExitToGuide: {})
        model.start()
        model.onTouch(.tap)
        #expect(model.overlay == .info)
    }
}
