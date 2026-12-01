import Foundation

/// The "Stream info" slice of ``LivePlaybackModel``: the overlay card pushed over
/// the quick-bar showing the engine's live ``PlaybackStats`` (refreshed on the
/// tick while it is up), and the per-channel ``PlaybackSessionSummary`` that is
/// begun on tune and handed to `recordSession` on the next tune / close.
extension LivePlaybackModel {
    /// Whether the stream-info card is pushed, derived from the overlay.
    var streamInfoActive: Bool {
        if case .pushed(.streamInfo, _) = overlay { return true }
        return false
    }

    /// Open the card from the quick-bar's slot (BACK pops back to the quick-bar).
    func openStreamInfo() {
        liveStats = engine.stats
        setOverlay(.pushed(.streamInfo, back: .quickBar))
    }

    /// The tick's refresh: re-read the engine's stats only while the card is up.
    func refreshStreamInfo() {
        if streamInfoActive { liveStats = engine.stats }
    }

    /// Start a session for the channel just tuned (closing the previous one).
    func beginSession(_ channel: ChannelEntity) {
        endSession()
        currentSession = PlaybackSessionSummary(channelName: channel.source.name,
                                                streamUrl: channel.source.streamUrl, startedAtMs: now())
    }

    /// Snapshot the engine's stats into the open session and record it.
    func endSession() {
        guard var session = currentSession else { return }
        session.stats = engine.stats
        recordSession(session)
        currentSession = nil
    }
}
