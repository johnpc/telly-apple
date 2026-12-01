import Testing
import Foundation
@testable import Telly

/// The shared fetch → inspect → parse path: a good body loads, an HTTP error /
/// transport error / timeout fails with the typed cause (elapsed from the
/// injected clock), and a rejected body keeps its response + probe facts.
struct PlaylistLoaderTests {
    private let m3u = "#EXTM3U\n#EXTINF:-1 group-title=\"G\",A\nhttp://x/a.ts\n"

    private func loader(now: @escaping () -> Int64 = { 0 },
                        _ fetch: @escaping PlaylistFetch) -> PlaylistLoader {
        PlaylistLoader(fetch: fetch, now: now)
    }

    @Test func goodBodyLoadsWithResponseProbeAndPlaylist() async {
        let response = PlaylistFetchResponse(text: m3u, status: 200, contentType: "audio/x-mpegurl",
                                             finalUrl: "http://x/final.m3u", elapsedMs: 12)
        let outcome = await loader { _ in response }.load("http://x/list.m3u")
        guard case let .loaded(loaded) = outcome else { Issue.record("expected loaded"); return }
        #expect(loaded.response == response)
        #expect(loaded.probe.channelCount == 1 && loaded.playlist.channels.count == 1)
        #expect(outcome.failure == nil && outcome.playlist == loaded.playlist)
        #expect(outcome.response == response && outcome.probe == loaded.probe)
    }

    @Test func non2xxStatusFailsWithHttpStatus() async {
        let outcome = await loader { _ in PlaylistFetchResponse(text: "denied", status: 403) }.load("u")
        #expect(outcome == .failed(.httpStatus(403)))
        #expect(outcome.response == nil && outcome.probe == nil && outcome.playlist == nil)
    }

    @Test func transportErrorsMapWithElapsedFromTheClock() async {
        var clock: Int64 = 1_000
        let outcome = await loader(now: { clock += 500; return clock }) { _ in throw URLError(.timedOut) }.load("u")
        #expect(outcome == .failed(.timedOut(elapsedMs: 500, bytesReceived: 0)))
    }

    @Test func rejectedBodyKeepsResponseAndProbe() async {
        let html = PlaylistFetchResponse(text: "<html>login</html>", status: 200, contentType: "text/html")
        let outcome = await loader { _ in html }.load("u")
        #expect(outcome.failure == .notAPlaylist(contentType: "text/html", firstLine: "<html>login</html>"))
        #expect(outcome.response == html && outcome.probe?.extinfCount == 0 && outcome.playlist == nil)
    }

    @Test func stalledFetchTimesOutViaTheInjectedSleep() async {
        var loader = PlaylistLoader(fetch: { _ in
            try await Task.sleep(nanoseconds: 5_000_000_000); return PlaylistFetchResponse(text: "")
        }, now: { 7 })
        loader.sleep = { _ in }
        #expect(await loader.load("u") == .failed(.timedOut(elapsedMs: 0, bytesReceived: 0)))
    }

    @Test func demoPlaylistLoadsInProcessThroughTheRealFetcher() async {
        let outcome = await loader { try await HttpPlaylistFetcher.fetchResponse($0) }.load(DemoContent.playlistUrl)
        #expect(outcome.failure == nil)
        #expect(outcome.response?.status == nil && outcome.response?.contentType == "in-process demo")
        #expect(outcome.probe?.channelCount == DemoContent.channels.count)
    }
}
