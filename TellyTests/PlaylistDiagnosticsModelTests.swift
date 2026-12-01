import Testing
@testable import Telly

/// The "Test playlist" phase machine (idle → running → done) over a fake probe,
/// plus the runner assembling the input from the loader, health and session seams.
@MainActor
struct PlaylistDiagnosticsModelTests {
    private let device = DeviceInfo(appVersion: "1", os: "tvOS 26", model: "AppleTV14,1")

    private func input(_ url: String) -> DiagnosticsInput {
        DiagnosticsInput(device: device, timestampMs: 0, sourceUrl: url, userAgent: "ua",
                         outcome: .failed(.noChannels), epg: .never, playback: nil)
    }

    @Test func startsIdleRunsThenHoldsTheResult() async {
        let model = PlaylistDiagnosticsModel(probe: { url in
            self.input(url)
        })
        #expect(model.phase == .idle && model.result == nil && model.report == "")
        await model.run("http://x")
        #expect(model.phase == .done(input("http://x")))
        #expect(model.isRunning == false)
        #expect(model.result?.sourceUrl == "http://x")
        #expect(model.report.contains("Failure: The playlist has no channels"))
    }

    @Test func runnerGathersLoaderHealthSessionAndUserAgent() async {
        let kv = InMemoryKeyValueStore()
        let health = PlaylistHealthStore(store: kv)
        health.recordEpg("http://x/list.m3u", .failed("boom", atMs: 3))
        let sessions = PlaybackSessionStore(store: kv)
        sessions.save(PlaybackSessionSummary(channelName: "A", streamUrl: "http://s/1.ts", startedAtMs: 1))
        let runner = PlaylistDiagnosticsRunner(
            loader: PlaylistLoader(fetch: { _ in PlaylistFetchResponse(text: "#EXTM3U\n#EXTINF:-1,A\nhttp://s/1.ts\n") },
                                   now: { 0 }),
            health: health, sessions: sessions, userAgent: { "UA for \($0)" }, device: device, now: { 99 })
        let result = await runner.run("http://x/list.m3u")
        #expect(result.timestampMs == 99 && result.device == device)
        #expect(result.userAgent == "UA for http://x/list.m3u")
        #expect(result.outcome.probe?.channelCount == 1)
        #expect(result.epg == .failed("boom", atMs: 3))
        #expect(result.playback?.channelName == "A")
    }
}
