import Foundation

/// One automatic reconnect attempt out of the live budget — the payload the
/// "Reconnecting 2/4" pill renders, so the user sees that the player is acting
/// (stream-resilience contract C4) and how much budget is left.
struct ReconnectAttempt: Equatable {
    let number: Int
    let total: Int
}

/// The playback engine's coarse lifecycle, mirrored from the Android
/// `PlayerState` sealed interface. `reconnecting` is the transient state a live
/// stream enters between a dropped / stalled connection and the moment its
/// retry plays again (see ``ReconnectPolicy``); it resolves back to `playing`
/// or to `error`. `ended` is reached only by finite streams (VOD / catch-up /
/// recordings). `error` carries the message the chrome shows over Retry.
enum PlayerState: Equatable {
    case idle
    case buffering
    case playing
    case reconnecting(ReconnectAttempt)
    case ended
    case error(String)

    var isReconnecting: Bool {
        if case .reconnecting = self { return true }
        return false
    }

    /// The stable, machine-readable label the stage exposes to accessibility
    /// (`player.state`), so VoiceOver and the acceptance suite read the engine's
    /// state directly instead of inferring it from which chrome is visible.
    var label: String {
        switch self {
        case .idle: return "idle"
        case .buffering: return "buffering"
        case .playing: return "playing"
        case let .reconnecting(attempt): return "reconnecting \(attempt.number)/\(attempt.total)"
        case .ended: return "ended"
        case .error: return "error"
        }
    }
}
