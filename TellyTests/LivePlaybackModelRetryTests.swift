import Testing
@testable import Telly

/// The error card's Retry: a fresh tune of the current channel, reached by OK on
/// Apple TV (the stage's key layer owns focus, so the model routes it) and by the
/// button on touch; OK keeps its normal meaning while the stream is healthy.
@MainActor
struct LivePlaybackModelRetryTests {
    private func ch(_ id: Int, _ number: Int) -> ChannelEntity {
        ChannelEntity(id: id, playlistId: 1, number: number, sortIndex: number,
                      source: ChannelSource(name: "Ch\(id)", groupTitle: "Live",
                                            streamUrl: "http://127.0.0.1/\(id).ts"))
    }

    private func makeModel(_ engine: FakePlayerEngine) -> LivePlaybackModel {
        LivePlaybackModel(engine: engine, channels: [ch(10, 1), ch(20, 2)], now: { 0 },
                          persistLastChannel: { _ in }, loadLastChannel: { nil }, onExitToGuide: {})
    }

    @Test func retryReloadsTheCurrentChannelLive() {
        let engine = FakePlayerEngine()
        let model = makeModel(engine)
        model.start()
        engine.state = .error(PlaybackReducer.connectionLostMessage)
        model.retryPlayback()
        #expect(engine.loaded == ["http://127.0.0.1/10.ts", "http://127.0.0.1/10.ts"])
        #expect(engine.loadedLive == [true, true])
    }

    @Test func okOnTheErrorCardRetriesInsteadOfShowingInfo() {
        let engine = FakePlayerEngine()
        let model = makeModel(engine)
        model.start()
        engine.state = .error("Playback failed")
        #expect(model.onKey(.ok) == true)
        #expect(engine.loaded.count == 2)
        #expect(model.overlay == .none)
    }

    @Test func okWhileHealthyStillShowsInfo() {
        let engine = FakePlayerEngine()
        let model = makeModel(engine)
        model.start()
        engine.state = .playing
        _ = model.onKey(.ok)
        #expect(engine.loaded.count == 1)
        #expect(model.overlay == .info)
    }

    @Test func retryWithoutAChannelIsInert() {
        let engine = FakePlayerEngine()
        let model = makeModel(engine)
        model.retryPlayback()
        #expect(engine.loaded.isEmpty)
    }
}
