import Foundation

/// One elementary-stream description as the VLC glue hands it over (plain Swift
/// values, so the merge below is pure and unit-tested without VLCKit).
struct VlcTrackInfo: Equatable {
    let type: String
    let codecName: String
    var width = 0
    var height = 0
}

/// Pure merge of libVLC's track list + media statistics into ``PlaybackStats``:
/// the first video track names the codec and picture size, the first audio
/// track the audio codec; the demux bitrate (bytes/ms) becomes kb/s and lost
/// pictures become dropped frames. Zero readings keep the previous values
/// (libVLC reports 0 while a buffer is full or empty).
enum VlcStatsReader {
    static let videoType = "video"
    static let audioType = "audio"

    static func merge(tracks: [VlcTrackInfo], demuxBitrate: Float, lostPictures: Int,
                      into stats: inout PlaybackStats) {
        if let video = tracks.first(where: { $0.type == videoType }) {
            stats.videoCodec = video.codecName
            if video.width > 0 { stats.width = video.width; stats.height = video.height }
        }
        if let audio = tracks.first(where: { $0.type == audioType }) { stats.audioCodec = audio.codecName }
        if demuxBitrate > 0 { stats.bitrateKbps = Int(demuxBitrate * 8_000) }
        if lostPictures > 0 || stats.droppedFrames == nil { stats.droppedFrames = lostPictures }
    }
}
