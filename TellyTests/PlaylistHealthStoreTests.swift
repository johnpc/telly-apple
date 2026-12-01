import Testing
@testable import Telly

/// The per-playlist health record over the in-memory store: defaults, the
/// refresh + EPG hooks writing independently, and the typed failure surviving
/// the JSON round-trip.
struct PlaylistHealthStoreTests {
    private let url = "http://127.0.0.1:8000/a/playlist.m3u"

    @Test func unknownPlaylistIsNever() {
        let store = PlaylistHealthStore(store: InMemoryKeyValueStore())
        #expect(store.health(url) == PlaylistHealth())
        #expect(store.health(url).playlist == .never && store.health(url).epg == .never)
    }

    @Test func refreshAndEpgOutcomesPersistIndependently() {
        let kv = InMemoryKeyValueStore()
        let store = PlaylistHealthStore(store: kv)
        store.recordPlaylist(url, .failed(.httpStatus(403)), atMs: 10)
        store.recordEpg(url, .updated(sources: 2, atMs: 20))
        #expect(store.health(url).playlist == .failed(.httpStatus(403), atMs: 10))
        #expect(store.health(url).epg == .updated(sources: 2, atMs: 20))
        store.recordPlaylist(url, .updated(channels: 9), atMs: 30)
        #expect(store.health(url) == PlaylistHealth(playlist: .updated(channels: 9, atMs: 30),
                                                    epg: .updated(sources: 2, atMs: 20)))
        #expect(kv.readString(PlaylistSettingsKeys.healthKey(url)) != nil)
    }

    @Test func corruptJsonReadsAsNever() {
        let kv = InMemoryKeyValueStore()
        kv.writeString("{not json", PlaylistSettingsKeys.healthKey(url))
        #expect(PlaylistHealthStore(store: kv).health(url) == PlaylistHealth())
    }
}
