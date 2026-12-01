import Testing
import GRDB
@testable import Telly

/// The composition-root wiring for playlist updates: `makePlaylistUpdater` must
/// build an updater over the environment's real `PlaylistStore` (so re-importing
/// through it lands channels in the env's database) AND record every result in
/// the per-playlist health record the Settings detail pane reads.
@MainActor
struct AppEnvironmentPlaylistWiringTests {
    @Test func makePlaylistUpdaterReimportsThroughEnvironmentStore() async throws {
        let db = try AppDatabase.makeInMemory()
        let env = AppEnvironment(database: db)
        let url = "http://127.0.0.1:8000/a/playlist.m3u"
        _ = try env.playlistStore.add(sourceUrl: url, playlist: M3uParser.parse("#EXTM3U\n"),
                                      name: nil, nowMs: 0)
        // Re-import through the factory-produced updater's store with a fake fetch,
        // proving the factory wires the environment's real PlaylistStore.
        let store = env.makePlaylistUpdater().store
        let loader = PlaylistLoader(
            fetch: { _ in PlaylistFetchResponse(text: "#EXTM3U\n#EXTINF:-1 tvg-id=\"A\",A\nhttp://127.0.0.1:8000/A\n") },
            now: { 1 })
        let updater = PlaylistUpdater(loader: loader, store: store, now: { 1 })
        #expect(await updater.update(url).succeeded)
        #expect(try env.channelStore.visibleChannels().map(\.source.name) == ["A"])
    }

    @Test func factoryUpdaterRecordsTheTypedFailureInTheHealthRecord() async throws {
        let db = try AppDatabase.makeInMemory()
        let env = AppEnvironment(database: db, settings: SettingsStore(backing: InMemoryKeyValueStore()))
        // A malformed URL is rejected inside `HttpPlaylistFetcher` with no network
        // at all, so the factory's real fetch → record seam is exercised offline.
        let url = "not a playlist url"
        #expect(await env.makePlaylistUpdater().update(url) == .failed(.invalidURL))
        guard case let .failed(failure, atMs) = PlaylistHealthStore(store: env.settings.backing).health(url).playlist else {
            Issue.record("the factory's updater should record the failure"); return
        }
        #expect(failure == .invalidURL && atMs > 0)
    }
}
