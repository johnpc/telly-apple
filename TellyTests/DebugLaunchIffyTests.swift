#if DEBUG
import Testing
@testable import Telly

/// The stream-resilience seed: `-tellySeedIffy <base>` + `-tellyIffyProfile`
/// become one playlist whose channels stream through the fixture server's fault
/// catalog at the contract's canonical paths.
struct DebugLaunchIffyTests {
    @Test func seedReadsBaseAndProfile() {
        let args = ["Telly", "-tellySeedIffy", "http://127.0.0.1:4321/", "-tellyIffyProfile", "stall;at=8;for=30"]
        #expect(DebugLaunch.iffySeed(in: args) == DebugLaunch.IffySeed(base: "http://127.0.0.1:4321/",
                                                                      profile: "stall;at=8;for=30"))
    }

    @Test func profileDefaultsToCleanAndNoBaseMeansNoSeed() {
        #expect(DebugLaunch.iffySeed(in: ["Telly", "-tellySeedIffy", "http://127.0.0.1:1/"])?.profile == "clean")
        #expect(DebugLaunch.iffySeed(in: ["Telly", "-tellyIffyProfile", "dead"]) == nil)
    }

    @Test func playlistStreamsBothContainersThroughTheProfile() {
        let seed = DebugLaunch.IffySeed(base: "http://127.0.0.1:4321/", profile: "redirect+wrong-type+realtime")
        let playlist = seed.playlist
        #expect(playlist.channels.map(\.title) == ["News One", "HLS One"])
        #expect(playlist.channels.map(\.streamURL) == [
            "http://127.0.0.1:4321/iffy/redirect+wrong-type+realtime/stream.ts",
            "http://127.0.0.1:4321/iffy/redirect+wrong-type+realtime/index.m3u8",
        ])
        #expect(playlist.channels.allSatisfy { $0.groupTitle == "Iffy" })
    }

    @Test func seedAddsThePlaylistOnlyWhenRequested() throws {
        let store = PlaylistStore(db: try AppDatabase.makeInMemory())
        DebugLaunch.seedIffyIfRequested(into: store, args: ["Telly"], now: { 1 })
        #expect(try store.all().isEmpty)
        DebugLaunch.seedIffyIfRequested(into: store, args: ["Telly", "-tellySeedIffy", "http://127.0.0.1:9/"], now: { 1 })
        #expect(try store.all().map(\.name) == ["Iffy"])
    }
}
#endif
