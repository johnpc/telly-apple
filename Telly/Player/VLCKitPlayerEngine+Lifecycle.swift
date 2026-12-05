import Foundation
import VLCKitSPM

/// Load / reconnect / stop / release for the real engine, split from the primary
/// adapter to keep it within the source-line budget. `stop()` runs libVLC's
/// synchronous stop on the serial `control` queue; this file also tracks when
/// that stop has RETURNED, because until then the main actor must stay off
/// libVLC's input lock (`vlcQuiescent`): the track facade is detached for the
/// duration and re-wired once a later `load()` is in effect.
extension VLCKitPlayerEngine {
    func load(_ streamUrl: String, isLive: Bool) {
        retry?.cancel()
        currentUrl = streamUrl
        reducer.isLive = isLive
        tracker.onLoad(streamUrl, atMs: Self.nowMs())
        telemetry.onLoad(streamUrl)
        reducer.onLoad(); publishState()
        guard let media = makeMedia(streamUrl) else { return }
        tracksWanted = true
        if vlcQuiescent { trackFacade.player = player }
        let player = self.player
        control.async { player.media = media; player.play() }
        restartWatchdog()
    }

    /// The reconnect effect's second half: a FRESH `VLCMedia` for the same URL,
    /// never `play()` on the stalled one — libVLC would resume the wedged input
    /// in place, which is exactly what stopped delivering. The old input is
    /// stopped first under the teardown accounting, so its `.stopped` event
    /// cannot reset the reducer's budget mid-attempt.
    func reconnect() {
        guard let url = currentUrl, let media = makeMedia(url) else { return }
        teardowns += 1
        trackFacade.player = nil
        let player = self.player
        control.async {
            player.stop()
            player.media = media
            player.play()
            DispatchQueue.main.async { [weak self] in
                MainActor.assumeIsolated { self?.tornDown() }
            }
        }
        restartWatchdog()
    }

    private func makeMedia(_ streamUrl: String) -> VLCMedia? {
        guard let url = URL(string: DemoContent.playableUrl(for: streamUrl)) else { return nil }
        let media = VLCMedia(url: url)
        BufferPolicy.mediaOptions(for: buffer).forEach { media.addOption($0) }
        media.addOption(UserAgentSetting.mediaOption(userAgent))
        return media
    }

    func stop() {
        retry?.cancel()
        stopWatchdog()
        tearDown()
        reducer.onStopped(); publishState()
    }

    func release() {
        retry?.cancel()
        stopWatchdog()
        player.delegate = nil
        player.drawable = nil
        tearDown()
    }

    /// Stops libVLC on `control` (in order after any pending load) and counts the
    /// stop as in flight until it has returned; `tornDown()` then runs on main.
    func tearDown() {
        teardowns += 1
        tracksWanted = false
        trackFacade.player = nil
        let player = self.player
        control.async {
            player.stop()
            DispatchQueue.main.async { [weak self] in
                MainActor.assumeIsolated { self?.tornDown() }
            }
        }
    }

    private func tornDown() {
        teardowns -= 1
        if vlcQuiescent && tracksWanted { trackFacade.player = player }
    }
}
