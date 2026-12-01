import Testing
@testable import Telly

/// The container guess from the stream URL's extension; query strings and
/// case are ignored, unknown or extension-less paths yield nil.
struct StreamContainerTests {
    @Test func guessesFromTheExtension() {
        #expect(StreamContainer.guess("http://h/live/u/p/1.ts") == "MPEG-TS")
        #expect(StreamContainer.guess("https://h/x/prog_index.M3U8?token=1") == "HLS")
        #expect(StreamContainer.guess("http://h/movie/u/p/5.mkv") == "Matroska")
        #expect(StreamContainer.guess("http://h/clip.mp4") == "MP4")
        #expect(StreamContainer.guess("http://h/manifest.mpd") == "DASH")
    }

    @Test func unknownShapesYieldNil() {
        #expect(StreamContainer.guess("http://h/live/u/p/1") == nil)
        #expect(StreamContainer.guess("http://h/a.xyz") == nil)
        #expect(StreamContainer.guess("::not a url::") == nil)
    }
}
