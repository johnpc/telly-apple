import Foundation
import VLCKitSPM

/// The stall watchdog: libVLC raises no error when a provider simply stops
/// sending — the player sits in `.buffering` (or "playing" with a frozen clock)
/// forever, which is the Shield session that motivated the stream-resilience
/// contract. A 1 s sampler reads the player's clock and demuxed-byte counter and
/// feeds the pure ``StallDetector``; its `.stalled` verdict goes through the
/// reducer like a drop (visible reconnect, same budget), its `.stable` verdict
/// refreshes the budget after 30 s of healthy playback (C13). Sampling restarts
/// from a clean baseline on every load and every reconnect attempt, so a dead
/// open times out exactly `Limits.opening` seconds after the attempt began.
extension VLCKitPlayerEngine {
    static let watchdogPeriod: Duration = .seconds(1)

    func restartWatchdog() {
        watchdog?.cancel()
        detector.reset()
        watchdog = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: Self.watchdogPeriod)
                guard !Task.isCancelled, let self else { return }
                self.sample()
            }
        }
    }

    func stopWatchdog() {
        watchdog?.cancel()
        watchdog = nil
    }

    /// One reading. Skipped while a stop is in flight (libVLC's input lock), while
    /// a reconnect waits out its backoff (nothing is loaded), and once the stream
    /// is terminal (idle / ended / error — there is nothing left to rescue).
    func sample() {
        guard vlcQuiescent, retry == nil, measurable else { return }
        let vlc = Self.mapped(player.state)
        let sample = StallSample(playing: vlc == .playing || vlc == .esAdded, paused: paused,
                                 positionMs: positionMs, demuxBytes: demuxedBytes)
        switch detector.onSample(sample) {
        case .none: notePlayingIfFlowing()
        case .stable:
            reducer.onStable()
            telemetry.onStable()
        case let .stalled(mode): onStall(mode, sample)
        }
    }

    /// VLCKit posts `.esAdded` at demux time and then cache-% `.buffering` events,
    /// but not always a `.playing` once the cushion is full — so the clock
    /// advancing for two consecutive samples IS playing: it clears the spinner /
    /// "Reconnecting" pill (C4's "playing after data returns") and keeps the UI
    /// honest when libVLC's state machine stays parked.
    private func notePlayingIfFlowing() {
        guard detector.mode == .flowing, detector.run >= Self.flowingSamplesForPlaying,
              state != .playing, !paused else { return }
        reducer.onProgress()
        publishState()
    }

    static let flowingSamplesForPlaying = 2

    private var measurable: Bool {
        switch state {
        case .idle, .ended, .error: return false
        case .buffering, .playing, .reconnecting: return true
        }
    }

    /// libVLC's cumulative demuxed bytes for the current media (content arriving).
    private var demuxedBytes: Int { Int(player.media?.statistics.demuxReadBytes ?? 0) }

    private func onStall(_ mode: StallDetector.Mode, _ sample: StallSample) {
        telemetry.onStall(mode, positionMs: sample.positionMs, demuxBytes: sample.demuxBytes)
        let effect = reducer.onStall()
        publishState()
        perform(effect)
    }

    /// The reconnect effect's first half: wait out the backoff (sampling paused),
    /// then re-create the media (`reconnect()` in `+Lifecycle`).
    func scheduleReconnect(afterMs delayMs: Int) {
        if case let .reconnecting(attempt) = reducer.state { telemetry.onReconnect(attempt, delayMs: delayMs) }
        retry?.cancel()
        stopWatchdog()
        retry = Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(delayMs))
            guard !Task.isCancelled, let self else { return }
            self.retry = nil
            self.reconnect()
        }
    }
}
