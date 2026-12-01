import Testing
@testable import Telly

/// The pure merge of libVLC track descriptions + media statistics into
/// ``PlaybackStats``: first video / audio track win, zero readings keep prior
/// values, bytes/ms become kb/s, lost pictures become dropped frames.
struct VlcStatsReaderTests {
    @Test func mergesTracksBitrateAndDrops() {
        var stats = PlaybackStats()
        let tracks = [VlcTrackInfo(type: "audio", codecName: "MPEG AAC Audio"),
                      VlcTrackInfo(type: "video", codecName: "H264 - MPEG-4 AVC", width: 1920, height: 1080),
                      VlcTrackInfo(type: "video", codecName: "ignored", width: 640, height: 360)]
        VlcStatsReader.merge(tracks: tracks, demuxBitrate: 0.52, lostPictures: 4, into: &stats)
        #expect(stats.videoCodec == "H264 - MPEG-4 AVC" && stats.width == 1920 && stats.height == 1080)
        #expect(stats.audioCodec == "MPEG AAC Audio")
        #expect(stats.bitrateKbps == 4_160)
        #expect(stats.droppedFrames == 4)
    }

    @Test func zeroReadingsKeepPreviousValuesButSeedDrops() {
        var stats = PlaybackStats()
        stats.bitrateKbps = 900; stats.width = 1280; stats.height = 720; stats.droppedFrames = 2
        VlcStatsReader.merge(tracks: [VlcTrackInfo(type: "video", codecName: "hevc")],
                             demuxBitrate: 0, lostPictures: 0, into: &stats)
        #expect(stats.bitrateKbps == 900 && stats.width == 1280 && stats.videoCodec == "hevc")
        #expect(stats.droppedFrames == 2)
        var fresh = PlaybackStats()
        VlcStatsReader.merge(tracks: [], demuxBitrate: 0, lostPictures: 0, into: &fresh)
        #expect(fresh.droppedFrames == 0 && fresh.videoCodec == nil && fresh.audioCodec == nil)
    }
}
