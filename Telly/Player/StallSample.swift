import Foundation

/// One watchdog reading of the engine (`VLCKitPlayerEngine+Watchdog` takes one
/// every second). `demuxBytes` is libVLC's cumulative demuxed byte count for the
/// current media — content ARRIVING, whether or not it plays yet — which is what
/// tells a slow fill (bytes, no frames) from a dead connection (neither).
struct StallSample: Equatable {
    var playing: Bool
    var paused: Bool
    var positionMs: Int
    var demuxBytes: Int

    /// What a freshly loaded media looks like before its first sample.
    static let baseline = StallSample(playing: false, paused: false, positionMs: 0, demuxBytes: 0)
}

extension StallDetector {
    /// Consecutive-sample limits per mode. libVLC's clock freezes the instant the
    /// input stops (the input thread blocks on the socket) while the decoders go
    /// on draining the `network-caching` cushion, so `starved` must outlast a
    /// hiccup the cushion absorbs seamlessly (C3) yet reconnect within 10 s of
    /// a real stall (C4): cushion + 1 s, capped at 9 (`forCushion`). A dead open
    /// reconnects at 8 s (C6); a slow source rebuffering with bytes flowing is
    /// left alone for 30 s (C10). `minBytesPerSample` is what counts as "bytes
    /// arrive": a live HLS playlist poll is ~200 B, real media at the lowest IPTV
    /// bitrates is tens of kilobytes per second.
    struct Limits: Equatable {
        var frozen = 10
        var filling = 30
        var starved = 7
        var opening = 8
        var stable = 30
        var minBytesPerSample = 2_048

        /// The limits for a `network-caching` cushion of `cushionMs`.
        static func forCushion(ms cushionMs: Int) -> Limits {
            Limits(starved: min(cushionMs / 1_000 + 1, 9))
        }
    }
}
