import Testing
@testable import Telly

/// The last-session record: save / last round-trip over the in-memory store,
/// nil when absent or corrupt.
struct PlaybackSessionStoreTests {
    @Test func roundTripsTheLastSession() {
        let kv = InMemoryKeyValueStore()
        let store = PlaybackSessionStore(store: kv)
        #expect(store.last() == nil)
        var stats = PlaybackStats(container: "HLS")
        stats.stallCount = 1
        let session = PlaybackSessionSummary(channelName: "News One", streamUrl: "http://s/a.m3u8",
                                             startedAtMs: 42, stats: stats)
        store.save(session)
        #expect(store.last() == session)
        #expect(kv.readString(PlaybackSessionStore.key) != nil)
    }

    @Test func corruptJsonReadsAsNil() {
        let kv = InMemoryKeyValueStore()
        kv.writeString("nope", PlaybackSessionStore.key)
        #expect(PlaybackSessionStore(store: kv).last() == nil)
    }
}
