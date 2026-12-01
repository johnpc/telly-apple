import SwiftUI

/// The "Stream info" card over the quick-bar: the tuned channel's stream URL
/// (redacted) and the engine's ``PlaybackStats`` — container, codecs, picture
/// size, bitrate, time to first frame, stalls, dropped frames, last error — as a
/// labelled list on the shared ``BottomOverlayBar`` scrim. Pure presentation.
struct StreamInfoOverlayView: View {
    let channel: ChannelEntity?
    let stats: PlaybackStats

    var body: some View {
        BottomOverlayBar {
            VStack(alignment: .leading, spacing: 10) {
                Text("Stream info").font(.title3).fontWeight(.semibold)
                ForEach(rows, id: \.0) { label, value in
                    HStack(alignment: .top, spacing: 16) {
                        Text(label).foregroundStyle(.white.opacity(0.7)).frame(width: 160, alignment: .leading)
                        Text(value).lineLimit(2).truncationMode(.middle)
                    }
                    .font(.callout)
                }
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("player.streamInfo")
    }

    private var rows: [(String, String)] {
        [("Stream", channel.map { UrlRedactor.redact($0.source.streamUrl) } ?? "—"),
         ("Container", stats.container ?? "—"),
         ("Video", [stats.videoCodec, stats.resolution].compactMap { $0 }.joined(separator: " ").nonBlank ?? "—"),
         ("Audio", stats.audioCodec ?? "—"),
         ("Bitrate", stats.bitrateKbps.map { "\($0) kb/s" } ?? "—"),
         ("Time to first frame", stats.timeToFirstFrameMs.map { "\($0) ms" } ?? "—"),
         ("Stalls", "\(stats.stallCount)"),
         ("Dropped frames", stats.droppedFrames.map(String.init) ?? "—"),
         ("Last error", stats.lastError ?? "—")]
    }
}
