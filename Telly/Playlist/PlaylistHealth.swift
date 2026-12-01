import Foundation

/// What the last refresh of a playlist did — one value (never a flag + an
/// optional), persisted so Settings can show "last failed: HTTP 403, 2 h ago".
enum PlaylistRefreshOutcome: Equatable, Codable {
    case never
    case updated(channels: Int, atMs: Int64)
    case failed(PlaylistLoadFailure, atMs: Int64)
}

/// What the last guide refresh for a playlist did, for the diagnostics report.
enum EpgRefreshOutcome: Equatable, Codable {
    case never
    case updated(sources: Int, atMs: Int64)
    case failed(String, atMs: Int64)
}

/// The per-playlist health record ``PlaylistHealthStore`` persists.
struct PlaylistHealth: Equatable, Codable {
    var playlist: PlaylistRefreshOutcome = .never
    var epg: EpgRefreshOutcome = .never
}

/// The result of one `PlaylistUpdater.update` — what refreshed, or why not.
enum PlaylistUpdateResult: Equatable {
    case updated(channels: Int)
    case failed(PlaylistLoadFailure)

    var succeeded: Bool {
        if case .updated = self { return true }
        return false
    }

    var failure: PlaylistLoadFailure? {
        if case let .failed(failure) = self { return failure }
        return nil
    }
}
