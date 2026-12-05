import Foundation
import UIKit
import VLCKitSPM
import os

/// The real `PlayerEngine` — a thin adapter over `VLCMediaPlayer`. All decision
/// logic lives in the tested ``PlaybackReducer`` and ``StallDetector``; this type
/// only holds the glue state. `+State` translates VLC notifications into reducer
/// calls, `+Watchdog` samples libVLC once a second for silent stalls, and
/// `+Lifecycle` performs load / reconnect / stop. Untestable device glue by
/// nature, kept deliberately minimal.
@MainActor
@Observable
final class VLCKitPlayerEngine: PlayerEngine {
    var state: PlayerState = .idle
    var video: VideoDetails?
    var paused = false
    var tracks: TrackFacade { trackFacade }

    let trackFacade = VlcTrackFacade()
    let player = VLCMediaPlayer()
    private let proxy = VlcDelegateProxy()
    var reducer = PlaybackReducer()
    /// Lifecycle statistics (first frame, stalls, last error) — pure, fed by `+State`.
    var tracker = PlaybackStatsTracker()
    /// The stall watchdog's pure core and the health log both feed (`+Watchdog`).
    var detector: StallDetector
    var telemetry: PlaybackTelemetry
    /// The pending reconnect backoff, and the 1 s sampler behind the detector.
    var retry: Task<Void, Never>?
    var watchdog: Task<Void, Never>?
    /// The stream `load` tuned, so a reconnect re-creates its media (`+Lifecycle`).
    var currentUrl: String?
    let buffer: BufferSize
    /// The HTTP `User-Agent` libVLC sends for every stream (`+Lifecycle`).
    let userAgent: String
    /// libVLC `stop()`s still running on `control` (see `+Lifecycle`). While one is
    /// in flight the main actor must not call a libVLC getter that takes the input
    /// lock (tracks, time, seekable, video size, vout geometry): `stop()` holds that
    /// lock while it joins the input thread, whose vout teardown `dispatch_sync`s
    /// onto main, so a main-side read deadlocks the whole app (CI run 44576307888:
    /// 150 s hang after the close tap). Every such read checks `vlcQuiescent`.
    var teardowns = 0
    /// A `load()` since the last `stop()` wants the track facade wired to libVLC.
    var tracksWanted = false
    var vlcQuiescent: Bool { teardowns == 0 }
    /// EVERY libVLC control call (media swap, play, stop, pause, seek) runs here, in
    /// order, off the main actor: `stop()` on a live network stream can block for
    /// seconds while the demuxer tears down, and the UI must never wait on it
    /// (closing the player froze the whole app for a minute under host load).
    /// libVLC is thread-safe; only the `drawable` (a UIView) stays on main.
    let control = DispatchQueue(label: "com.johncorser.telly.vlc-control", qos: .userInitiated)

    /// The playback health log (`log stream --predicate 'category == "telly-play"'`).
    static let log = Logger(subsystem: "com.johncorser.telly", category: "telly-play")
    static func nowMs() -> Int { Int(Date().timeIntervalSince1970 * 1_000) }

    /// `buffer` / `userAgent` fall back to the persisted settings at mint time
    /// (`nil`), so EVERY engine (live, multiview tiles, VOD, catch-up) honors the
    /// user's picks; the composition root passes its injected store's values
    /// explicitly. A changed setting applies on the next engine mint.
    init(buffer: BufferSize? = nil, userAgent: String? = nil) {
        self.buffer = buffer ?? SettingsStore.standard.bufferSize
        self.userAgent = userAgent ?? SettingsStore.standard.userAgent(url: "")
        detector = StallDetector(limits: .forCushion(ms: self.buffer.cachingMs))
        telemetry = PlaybackTelemetry(startedAtMs: Self.nowMs()) { Self.log.notice("\($0, privacy: .public)") }
        proxy.onStateChange = { [weak self] in self?.onStateChange() }
        player.delegate = proxy
    }

    /// The UIView the surface hands us for VLC to render into.
    var drawable: UIView? {
        get { player.drawable as? UIView }
        set { player.drawable = newValue }
    }
}
