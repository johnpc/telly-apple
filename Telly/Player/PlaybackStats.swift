import Foundation

/// What the engine knows about the current stream, for the "Stream info" overlay
/// and the per-channel ``PlaybackSessionSummary``: container / codecs / size /
/// bitrate as the VLC seam exposes them, plus the lifecycle facts the pure
/// ``PlaybackStatsTracker`` derives (time to first frame, stalls, last error).
struct PlaybackStats: Equatable, Codable {
    var container: String?
    var videoCodec: String?
    var audioCodec: String?
    var width = 0
    var height = 0
    var bitrateKbps: Int?
    var timeToFirstFrameMs: Int?
    var stallCount = 0
    var droppedFrames: Int?
    var lastError: String?

    /// `1920×1080` or nil until the picture size is known.
    var resolution: String? { width > 0 && height > 0 ? "\(width)×\(height)" : nil }

    /// One-line digest for the diagnostics report.
    var summary: String {
        ["container \(container ?? "—")", "video \(videoCodec ?? "—") \(resolution ?? "")",
         "audio \(audioCodec ?? "—")", "bitrate \(bitrateKbps.map { "\($0) kb/s" } ?? "—")",
         "first frame \(timeToFirstFrameMs.map { "\($0) ms" } ?? "—")", "stalls \(stallCount)",
         "dropped \(droppedFrames.map(String.init) ?? "—")", "error \(lastError ?? "—")"]
            .joined(separator: "; ")
    }
}

/// Derives the lifecycle statistics from the engine's state transitions over an
/// injected clock — pure, so it is unit-tested without a player: the first
/// `.playing` after a load stamps the time to first frame, every buffering /
/// reconnect AFTER playing counts as a stall, an error is remembered.
struct PlaybackStatsTracker: Equatable {
    private(set) var stats = PlaybackStats()
    private var loadedAtMs: Int?
    private var hasPlayed = false
    private var last: PlayerState = .idle

    mutating func onLoad(_ streamUrl: String, atMs: Int) {
        stats = PlaybackStats(container: StreamContainer.guess(streamUrl))
        loadedAtMs = atMs
        hasPlayed = false
        last = .idle
    }

    mutating func observe(_ state: PlayerState, atMs: Int) {
        guard state != last else { return }
        last = state
        switch state {
        case .playing:
            if stats.timeToFirstFrameMs == nil, let loadedAtMs { stats.timeToFirstFrameMs = atMs - loadedAtMs }
            hasPlayed = true
        case .buffering, .reconnecting:
            if hasPlayed { stats.stallCount += 1 }
        case let .error(message):
            stats.lastError = message
        case .idle, .ended:
            break
        }
    }
}
