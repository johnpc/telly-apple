import Foundation

/// The raw-VLC-state half of ``PlaybackReducer``: VLCKit's state enum (mirrored
/// as ``VlcPlaybackState`` so the test target never links VLCKit) folded onto
/// the reducer's lifecycle events, split out to keep the core within the
/// source-line budget.
extension PlaybackReducer {
    /// Pure raw-VLC-state → ``PlayerState`` mapping — the single tested seam the
    /// VLC adapter feeds every state change through. Advances `state` and, only
    /// for `.error` / a live `.ended`, returns the ``ErrorEffect`` to perform;
    /// `.paused` leaves `state` unchanged (the adapter tracks the paused flag).
    /// `.esAdded` is mapped to playing so a rendering stream leaves buffering
    /// even when VLCKit never emits a clean `.playing`.
    @discardableResult
    mutating func onVlcState(_ vlc: VlcPlaybackState) -> ErrorEffect? {
        switch vlc {
        case .opening, .buffering: onBuffering()
        case .esAdded, .playing: onPlaying()
        case .ended: return onEndedOrDrop()
        case .stopped: onStopped()
        case .paused: break
        case .error: return onError("Playback failed")
        }
        return nil
    }

    /// EOF handling that respects liveness: a finite stream finishes (`.ended`),
    /// a live stream's EOF is a drop routed through the reconnect budget.
    private mutating func onEndedOrDrop() -> ErrorEffect? {
        guard isLive else { onEnded(); return nil }
        return onError(Self.connectionLostMessage)
    }
}
