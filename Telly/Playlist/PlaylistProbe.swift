import Foundation

/// What a fetched body looks like as a playlist — the facts the diagnostics
/// report prints and the body-level failure rules are decided on. Pure: built
/// from the text plus its parse, no I/O.
struct PlaylistProbe: Equatable {
    let hasHeader: Bool
    let extinfCount: Int
    let channelCount: Int
    let groupCount: Int
    let hasUrlTvg: Bool
    /// The first non-blank lines, raw (the report redacts them before printing).
    let firstLines: [String]

    static let sampledLines = 3

    static func of(_ text: String, playlist: M3uPlaylist) -> PlaylistProbe {
        let lines = text.split(separator: "\n", omittingEmptySubsequences: true)
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
        return PlaylistProbe(
            hasHeader: lines.contains(where: M3uParser.isHeader),
            extinfCount: lines.filter(M3uParser.isExtInf).count,
            channelCount: playlist.channels.count,
            groupCount: PlaylistSummary.groupCount(playlist.channels),
            hasUrlTvg: playlist.epgURL != nil,
            firstLines: Array(lines.prefix(sampledLines)))
    }

    /// The body-level failure, if any: an empty body, something that is not an
    /// M3U at all (no header AND no `#EXTINF`), or a playlist with no channels.
    func failure(contentType: String?) -> PlaylistLoadFailure? {
        if firstLines.isEmpty { return .emptyBody }
        if !hasHeader && extinfCount == 0 {
            return .notAPlaylist(contentType: contentType, firstLine: String(firstLines[0].prefix(80)))
        }
        if channelCount == 0 { return .noChannels }
        return nil
    }
}
