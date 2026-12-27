import Testing
import GRDB
@testable import Telly

/// Issue #17: a playlist imported from a home server that is now OFF, with
/// auto-refresh off. Launch / foreground never fetch, a failed fetch never
/// empties the playlist, and losing the local database (tvOS purge) restores
/// the last good channels even though the re-fetch fails. In-memory GRDB, an
/// in-memory key-value store, an injected clock and a fetcher that fails.
@MainActor
struct PlaylistServerOffTests {
    private static let url = "http://127.0.0.1:8717/list.m3u"
    private static let body = "#EXTM3U\n#EXTINF:-1,One\nhttp://127.0.0.1:8717/one.ts\n"
        + "#EXTINF:-1,Two\nhttp://127.0.0.1:8717/two.ts\n"
    private static let farFuture = 400 * RefreshScheduler.dayMs

    private struct ServerOff: Error {}

    private func env(_ kv: InMemoryKeyValueStore, _ synced: InMemorySyncedConfigStore) throws -> AppEnvironment {
        AppEnvironment(database: try AppDatabase.makeInMemory(), settings: SettingsStore(backing: kv),
                       syncedConfig: synced, now: { Self.farFuture })
    }

    private func failingUpdater(_ env: AppEnvironment, fetched: @escaping () -> Void = {}) -> PlaylistUpdater {
        let fetch = env.playlistSnapshots.recording { _ in fetched(); throw ServerOff() }
        return PlaylistUpdater(loader: PlaylistLoader(fetch: fetch, now: { 1 }), store: env.playlistStore, now: { 1 })
    }

    /// Imports `body` the way the wizard does: through the snapshotting fetch.
    private func importWhileServerOn(_ env: AppEnvironment) async throws {
        let fetch = env.playlistSnapshots.recording { _ in PlaylistFetchResponse(text: Self.body) }
        let playlist = M3uParser.parse(try await fetch(Self.url).text)
        _ = try env.playlistStore.add(sourceUrl: Self.url, playlist: playlist, name: "Home", nowMs: 1)
        env.mirrorSyncedConfig()
    }

    private func titles(_ env: AppEnvironment) throws -> [String] {
        try env.channelStore.visibleChannels().map(\.source.name)
    }

    @Test func refreshOffNeverFetchesOnLaunchOrForeground() async throws {
        let kv = InMemoryKeyValueStore()
        let env = try env(kv, InMemorySyncedConfigStore())
        try await importWhileServerOn(env)
        var fetches = 0
        let updater = failingUpdater(env) { fetches += 1 }
        let refresher = PlaylistRefresher(
            playlists: { try env.playlistStore.all() }, update: { await updater.update($0).succeeded },
            intervalHours: { env.settings.updateInterval(url: $0) },
            updateOnStart: { env.settings.updateOnStart(url: $0) }, clock: env.clock)
        #expect(await refresher.refreshOnStart().isEmpty)
        #expect(await refresher.refreshDue().isEmpty)
        #expect(fetches == 0)
        // The real launch / foreground seam records no refresh attempt either.
        await env.reloadChannels()
        #expect(PlaylistHealthStore(store: kv).health(Self.url) == PlaylistHealth())
        #expect(try titles(env) == ["One", "Two"])
    }

    @Test func failedFetchNeverEmptiesTheChannels() async throws {
        let env = try env(InMemoryKeyValueStore(), InMemorySyncedConfigStore())
        try await importWhileServerOn(env)
        #expect(await failingUpdater(env).update(Self.url).succeeded == false)
        #expect(try titles(env) == ["One", "Two"])
        #expect(env.playlistSnapshots.playlist(Self.url)?.channels.count == 2)
    }

    @Test func restoreAfterPurgeKeepsTheLastGoodChannels() async throws {
        let kv = InMemoryKeyValueStore()
        let synced = InMemorySyncedConfigStore()
        try await importWhileServerOn(try env(kv, synced))
        // The local database is gone (a fresh, empty store); defaults + Keychain survive.
        let purged = try env(kv, synced)
        let updater = failingUpdater(purged)
        let restorer = SyncedConfigRestorer(
            load: { synced.load() }, localPlaylistCount: { (try? purged.playlistStore.all())?.count ?? 0 },
            recreate: { purged.recreate(from: $0) }, reimport: { _ = await updater.updateAll($0) })
        #expect(await restorer.restore())
        #expect(try purged.playlistStore.all().map(\.name) == ["Home"])
        #expect(try titles(purged) == ["One", "Two"])
    }
}
