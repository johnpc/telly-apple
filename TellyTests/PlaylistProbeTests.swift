import Testing
@testable import Telly

/// The pure body probe: header / `#EXTINF` / channel / group / `url-tvg` facts,
/// the first-lines sample, and the body-level failure rules (empty → not an
/// M3U → no channels → OK).
struct PlaylistProbeTests {
    private func probe(_ text: String) -> PlaylistProbe {
        PlaylistProbe.of(text, playlist: M3uParser.parse(text))
    }

    @Test func describesAWellFormedPlaylist() {
        let text = """
        #EXTM3U url-tvg="http://epg/guide.xml"

        #EXTINF:-1 group-title="News",A
        http://x/a.ts
        #EXTINF:-1 group-title="Sports",B
        http://x/b.ts
        """
        let p = probe(text)
        #expect(p.hasHeader && p.hasUrlTvg)
        #expect(p.extinfCount == 2 && p.channelCount == 2 && p.groupCount == 2)
        #expect(p.firstLines == ["#EXTM3U url-tvg=\"http://epg/guide.xml\"", "#EXTINF:-1 group-title=\"News\",A", "http://x/a.ts"])
        #expect(p.failure(contentType: nil) == nil)
    }

    @Test func emptyBodyFails() {
        #expect(probe("  \n\n").failure(contentType: "text/plain") == .emptyBody)
    }

    @Test func htmlBodyIsNotAPlaylistWithTheFirstLineTruncated() {
        let long = "<html>" + String(repeating: "x", count: 200)
        let failure = probe(long + "\n<body>").failure(contentType: "text/html; charset=utf-8")
        #expect(failure == .notAPlaylist(contentType: "text/html; charset=utf-8", firstLine: String(long.prefix(80))))
    }

    @Test func headerWithoutEntriesHasNoChannels() {
        #expect(probe("#EXTM3U\n").failure(contentType: nil) == .noChannels)
        #expect(probe("#EXTM3U\n").hasHeader)
    }

    @Test func extinfWithoutHeaderStillCountsAsAPlaylist() {
        let p = probe("#EXTINF:-1,A\nhttp://x/a.ts\n")
        #expect(!p.hasHeader && p.extinfCount == 1 && p.channelCount == 1)
        #expect(p.failure(contentType: nil) == nil)
    }
}
