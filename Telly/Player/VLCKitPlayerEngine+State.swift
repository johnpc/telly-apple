import Foundation
import VLCKitSPM

/// VLC's state notifications → the reducer, and the reducer's state → the
/// observable property, the stats tracker and the health log. The ONE place the
/// adapter reacts to libVLC; the watchdog (`+Watchdog`) funnels its verdicts
/// through the same `publishState` / `perform` pair.
extension VLCKitPlayerEngine {
    /// Thin, untestable translation of VLCKit's ObjC state enum into our own
    /// ``VlcPlaybackState`` mirror — the only place that touches VLCKit types.
    /// All decision logic lives in the pure ``PlaybackReducer/onVlcState(_:)``.
    static func mapped(_ state: VLCMediaPlayerState) -> VlcPlaybackState {
        switch state {
        case .opening: return .opening
        case .buffering: return .buffering
        case .esAdded: return .esAdded
        case .playing: return .playing
        case .paused: return .paused
        case .stopped: return .stopped
        case .ended: return .ended
        case .error: return .error
        @unknown default: return .buffering
        }
    }

    /// The delegate callback (main thread). Events emitted by a stop() still
    /// running on `control` (stopped / ended / error) carry nothing the reducer
    /// has not already applied, so they are dropped while a teardown is in flight.
    func onStateChange() {
        guard vlcQuiescent else { return }
        let vlc = Self.mapped(player.state)
        switch vlc {
        case .esAdded, .playing: paused = false; captureVideo()
        case .paused: paused = true
        default: break
        }
        let effect = reducer.onVlcState(vlc)
        publishState()
        if let effect { perform(effect) }
    }

    /// Mirrors the reducer's state outward: the observable property the chrome
    /// renders, the per-session statistics, and one health-log line per change.
    func publishState() {
        state = reducer.state
        let now = Self.nowMs()
        tracker.observe(state, atMs: now)
        telemetry.onState(state, atMs: now, positionMs: positionMs)
    }

    /// Runs the reducer's effect: a visible, backed-off reconnect, or — budget
    /// spent — tearing libVLC down under the "Connection lost" card (the error
    /// state must not be overwritten by the stop's own `.stopped` event, which
    /// the teardown accounting drops).
    func perform(_ effect: PlaybackReducer.ErrorEffect) {
        switch effect {
        case let .reconnect(delayMs): scheduleReconnect(afterMs: delayMs)
        case .fail:
            telemetry.onBudgetSpent()
            stopWatchdog()
            tearDown()
        }
    }

    private func captureVideo() {
        guard vlcQuiescent else { return }  // `videoSize` takes libVLC's input lock
        let size = player.videoSize
        video = VideoDetails(width: Int(size.width), height: Int(size.height),
                             frameRate: 0, audioChannels: 0)
    }
}
