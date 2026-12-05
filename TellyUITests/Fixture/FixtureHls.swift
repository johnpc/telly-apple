import Foundation

/// Live HLS from the fixture: a sliding 3-segment media playlist whose newest
/// segment is the one that became complete `elapsed` seconds after the first
/// request (the reference server's `hls.media_playlist`), and the `hls-stale`
/// clock adjustment that freezes it for a while.
enum FixtureHls {
    static let window = 3

    static func mediaPlaylist(_ source: FixtureSource, elapsed: TimeInterval) -> String {
        let newest = Int(elapsed / source.segmentSeconds)
        let first = max(0, newest - window + 1)
        var lines = ["#EXTM3U", "#EXT-X-VERSION:3", "#EXT-X-TARGETDURATION:\(Int(source.segmentSeconds))",
                     "#EXT-X-MEDIA-SEQUENCE:\(first)"]
        for seq in first...newest {
            lines.append(String(format: "#EXTINF:%.1f,", source.segmentSeconds))
            lines.append("seg-\(seq).ts")
        }
        return lines.joined(separator: "\n") + "\n"
    }

    /// `hls-stale;at;for`: the playlist clock stops at `at` for `for` seconds, then
    /// resumes from where it stopped (the hidden window is never served).
    static func staleAdjusted(_ elapsed: TimeInterval, profile: FaultProfile) -> TimeInterval {
        guard profile.has("hls-stale") else { return elapsed }
        let at = profile.num("hls-stale", "at"), hold = profile.num("hls-stale", "for")
        return elapsed < at + hold ? min(elapsed, at) : elapsed - hold
    }
}
