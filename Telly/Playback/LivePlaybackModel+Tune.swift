import Foundation

/// The stage's playback lifecycle: the cold start, tuning a channel, the tick
/// that drives the timed cores, and the teardown — split from the state-holding
/// core so that file stays a declaration of state plus its wiring.
extension LivePlaybackModel {
    /// Cold start: tune the channel the stage was opened on, else restore the
    /// last-watched (else the first) — silently: no zap overlay, no keep-frame grace.
    func start() {
        current = ChannelZapper.restore(channels, lastChannelId: initialChannelId ?? loadLastChannel())
        guard let channel = current else { return }
        engine.load(channel.source.streamUrl, isLive: true)
        engine.setResizeMode(resizeMode)
        beginSession(channel)
        persistLastChannel(channel.id)
    }

    /// Tune a specific channel: swap the engine's stream, arm the keep-frame
    /// grace so the previous frame holds under the zap overlay while the new
    /// stream buffers, and remember it as last-watched. This is Android's
    /// `TuneController` minus the gate / history / catch-up seams (resolveUrl is
    /// the identity here — no UDP proxy in this slice).
    func tune(_ channel: ChannelEntity) {
        current = channel
        keepFrame.onZapTune(at: now())
        engine.load(channel.source.streamUrl, isLive: true)
        engine.setResizeMode(resizeMode)
        beginSession(channel)
        persistLastChannel(channel.id)
    }

    /// The heartbeat the screen's timer calls (~5 Hz): expire transient overlays,
    /// fire a settled coalesced zap, and clear the keep-frame once video is live.
    func tick() {
        resolveOverlay()
        if let delta = pendingZap.resolve(at: now()) { performZap(delta) }
        if engine.state.isReconnecting { keepFrame.onReconnect(at: now()) }
        if engine.state == .playing { keepFrame.onPlaying() }
        refreshStreamInfo()
    }

    /// Show the compact zap overlay, auto-hiding after the zap timeout.
    func showZapInfo() {
        showAutoHiding(.zapInfo, timeoutMs: timeouts.zapMs)
    }

    /// Turn a settled net delta into an actual neighbour tune (net-zero = no-op).
    func performZap(_ delta: Int) {
        guard delta != 0 else { return }
        guard let next = ChannelZapper.neighbour(channels, current: current, delta: delta) else { return }
        tune(next)
    }

    /// The error card's Retry (OK on Apple TV, the button on touch): tune the
    /// current channel again with a fresh reconnect budget. The session continues —
    /// it is the same channel — so the stats of the failed stretch stay recorded.
    func retryPlayback() {
        guard let channel = current else { return }
        engine.load(channel.source.streamUrl, isLive: true)
        engine.setResizeMode(resizeMode)
    }

    /// Tear the engine down when the screen goes away.
    func close() {
        endSession()
        engine.stop()
        engine.release()
    }
}
