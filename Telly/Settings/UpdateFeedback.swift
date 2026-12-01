import Foundation

/// The terminal result of a user-triggered "update" action, carrying a short
/// message. Pure + `Equatable` so the feedback state machine and its wording are
/// unit-testable without touching the network. Failures name the cause (the
/// typed ``PlaylistLoadFailure`` message) so a bug report can say what failed.
enum UpdateOutcome: Equatable {
    case success(String)
    case failure(String)
}

extension UpdateOutcome {
    /// "Update All Playlists" wording: a failure only when there was something
    /// to refresh yet nothing did (naming the first cause); otherwise a count.
    static func forAll(_ results: [PlaylistUpdateResult], channelCount: Int) -> UpdateOutcome {
        let failures = results.compactMap(\.failure)
        guard results.isEmpty || failures.count < results.count else {
            return .failure("Couldn’t update playlists: \(failures[0].message)")
        }
        return .success(channelsMessage(channelCount))
    }

    /// A single playlist's "Update Now" wording — its own channel count on
    /// success, the typed cause otherwise.
    static func forOne(_ result: PlaylistUpdateResult, channelCount: Int) -> UpdateOutcome {
        switch result {
        case .updated: return .success(channelsMessage(channelCount))
        case let .failed(failure): return .failure("Couldn’t update playlist: \(failure.message)")
        }
    }

    private static func channelsMessage(_ count: Int) -> String {
        count == 1 ? "Updated 1 channel" : "Updated \(count) channels"
    }

    /// A one-shot local action (clear/reset/export): its `success`/`failure`
    /// wording chosen by whether the underlying disk write threw.
    static func done(_ succeeded: Bool, success: String, failure: String) -> UpdateOutcome {
        succeeded ? .success(success) : .failure(failure)
    }
}

/// The four-state lifecycle a user-triggered update moves through: `idle` (no
/// chrome), `running` (spinner + disabled control), then a terminal
/// `success`/`failure` carrying the message to surface. Drives ``UpdateActionButton``.
enum UpdatePhase: Equatable {
    case idle
    case running
    case success(String)
    case failure(String)
}
