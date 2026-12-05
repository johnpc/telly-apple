import Foundation

/// Detects a stream that stopped making progress — the failure the reducer
/// cannot see because libVLC raises no error: a provider that stops sending for
/// 20 s leaves VLC parked in `.buffering` (or "playing" with a frozen clock)
/// forever. Pure logic over consecutive 1 s samples; the engine owns the
/// cadence, so every limit is a tick count. A user pause is never a stall.
struct StallDetector: Equatable {
    /// What the current run of samples looks like.
    enum Mode: Equatable {
        /// Playing with the position advancing — healthy.
        case flowing
        /// "Playing" with a frozen clock while bytes still arrive: a wedged decoder.
        case frozen
        /// Not playing, but bytes arrive: a legitimate (re)buffer — slow source, big cushion.
        case filling
        /// No bytes and no movement after the stream had played: a silent stall or drop.
        case starved
        /// No bytes before the first frame: a dead or very slow open.
        case opening
    }

    enum Verdict: Equatable {
        case none
        /// `limits.stable` consecutive flowing samples: the reconnect budget may reset.
        case stable
        case stalled(Mode)
    }

    private let limits: Limits
    /// The current run's mode and length — the engine reads `flowing` runs to
    /// derive "playing" when VLCKit never says so (it parks on cache-% events).
    private(set) var mode: Mode?
    private(set) var run = 0
    private var last = StallSample.baseline
    private var hasPlayed = false
    private var stableReported = false

    init(limits: Limits = Limits()) { self.limits = limits }

    /// A new media (load or reconnect attempt): measure from a clean baseline.
    mutating func reset() {
        mode = nil; run = 0; last = .baseline; hasPlayed = false; stableReported = false
    }

    /// Feeds one sample; the engine acts on `.stalled` (reconnect) and `.stable`.
    mutating func onSample(_ sample: StallSample) -> Verdict {
        defer { last = sample }
        guard !sample.paused else { mode = nil; run = 0; return .none }
        let next = classify(sample)
        run = next == mode ? run + 1 : 1
        mode = next
        if next == .flowing { hasPlayed = true; return stableVerdict() }
        stableReported = false
        guard run >= limit(for: next) else { return .none }
        run = 0
        return .stalled(next)
    }

    private mutating func stableVerdict() -> Verdict {
        guard run >= limits.stable, !stableReported else { return .none }
        stableReported = true
        return .stable
    }

    /// The clock advancing is the one signal libVLC always exposes, so it wins
    /// over the player's state flag (VLCKit reports buffering-% events long after
    /// the picture is running); without movement, "playing" + bytes is a wedged
    /// decoder, no bytes a stall, and not-playing + bytes a legitimate fill.
    private func classify(_ sample: StallSample) -> Mode {
        let moved = sample.positionMs != last.positionMs
        let fed = sample.demuxBytes - last.demuxBytes >= limits.minBytesPerSample
        if moved { return .flowing }
        if sample.playing { return fed ? .frozen : .starved }
        if fed { return .filling }
        return hasPlayed ? .starved : .opening
    }

    private func limit(for mode: Mode) -> Int {
        switch mode {
        case .flowing: return .max
        case .frozen: return limits.frozen
        case .filling: return limits.filling
        case .starved: return limits.starved
        case .opening: return limits.opening
        }
    }
}
