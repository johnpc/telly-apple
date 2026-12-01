import Foundation
import VLCKitSPM

/// The stream-statistics glue for the real engine: the pure
/// ``PlaybackStatsTracker`` (fed from the state handler in the adapter) merged
/// with libVLC's track list and media statistics via the pure ``VlcStatsReader``.
/// Every libVLC read is skipped while a stop is in flight (`vlcQuiescent`).
extension VLCKitPlayerEngine {
    var stats: PlaybackStats {
        var stats = tracker.stats
        guard vlcQuiescent, let media = player.media else { return stats }
        let readings = media.statistics
        VlcStatsReader.merge(tracks: Self.tracks(media), demuxBitrate: readings.demuxBitrate,
                             lostPictures: Int(readings.lostPictures), into: &stats)
        return stats
    }

    /// The bridged track descriptions (`[String: Any]` dictionaries → plain values).
    private static func tracks(_ media: VLCMedia) -> [VlcTrackInfo] {
        (media.tracksInformation as? [[String: Any]] ?? []).compactMap { info in
            guard let type = info[VLCMediaTracksInformationType] as? String,
                  let fourcc = info[VLCMediaTracksInformationCodec] as? NSNumber else { return nil }
            return VlcTrackInfo(
                type: type, codecName: VLCMedia.codecName(forFourCC: fourcc.uint32Value, trackType: type),
                width: (info[VLCMediaTracksInformationVideoWidth] as? NSNumber)?.intValue ?? 0,
                height: (info[VLCMediaTracksInformationVideoHeight] as? NSNumber)?.intValue ?? 0)
        }
    }
}
