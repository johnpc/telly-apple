import Testing
@testable import Telly

/// The last-good playlist snapshot (issue #17): only a usable, in-budget body
/// is kept, a bad body never replaces a good one, and the fetch wrapper keeps
/// what it returns without changing it. In-memory key-value store only.
struct PlaylistSnapshotStoreTests {
    private static let url = "http://127.0.0.1:8717/list.m3u"
    private static let good = "#EXTM3U\n#EXTINF:-1,One\nhttp://127.0.0.1:8717/one.ts\n"

    private struct FetchFailed: Error {}

    @Test func keepsAndParsesAUsablePlaylist() {
        let snapshots = PlaylistSnapshotStore(store: InMemoryKeyValueStore())
        snapshots.keep(Self.url, PlaylistFetchResponse(text: Self.good))
        #expect(snapshots.playlist(Self.url)?.channels.map(\.title) == ["One"])
    }

    @Test func nothingKeptReadsNil() {
        #expect(PlaylistSnapshotStore(store: InMemoryKeyValueStore()).playlist(Self.url) == nil)
    }

    @Test func badBodiesNeverReplaceAGoodSnapshot() {
        let snapshots = PlaylistSnapshotStore(store: InMemoryKeyValueStore())
        snapshots.keep(Self.url, PlaylistFetchResponse(text: Self.good))
        snapshots.keep(Self.url, PlaylistFetchResponse(text: "<html>down</html>"))
        snapshots.keep(Self.url, PlaylistFetchResponse(text: "", status: 200))
        snapshots.keep(Self.url, PlaylistFetchResponse(text: Self.good + "x", status: 503))
        #expect(snapshots.playlist(Self.url)?.channels.count == 1)
    }

    @Test func overBudgetBodyIsNotKept() {
        let snapshots = PlaylistSnapshotStore(store: InMemoryKeyValueStore(), maxBytes: 10)
        snapshots.keep(Self.url, PlaylistFetchResponse(text: Self.good))
        #expect(snapshots.playlist(Self.url) == nil)
    }

    @Test func recordingKeepsWhatTheFetchReturns() async throws {
        let snapshots = PlaylistSnapshotStore(store: InMemoryKeyValueStore())
        let fetch = snapshots.recording { _ in PlaylistFetchResponse(text: Self.good) }
        #expect(try await fetch(Self.url).text == Self.good)
        #expect(snapshots.playlist(Self.url)?.channels.count == 1)
    }

    @Test func recordingAFailedFetchRethrowsAndKeepsNothing() async {
        let snapshots = PlaylistSnapshotStore(store: InMemoryKeyValueStore())
        let fetch = snapshots.recording { _ in throw FetchFailed() }
        await #expect(throws: FetchFailed.self) { _ = try await fetch(Self.url) }
        #expect(snapshots.playlist(Self.url) == nil)
    }
}
