import Foundation

/// The reconnect state machine, lifted out of the VLC adapter so it is fully
/// unit-testable without a live player. The adapter feeds it lifecycle events —
/// VLC's state changes AND the stall watchdog's verdicts — and performs the
/// ``ErrorEffect`` it returns. `load` / `stopped` reset the retry budget; so does
/// `onStable` (30 s of continuous playback, contract C13). Each drop, error or
/// stall consumes one attempt until the budget is spent, at which point the
/// failure is surfaced as `.error` and the chrome offers Retry.
struct PlaybackReducer {
    /// What the adapter must do after a drop / error / stall.
    enum ErrorEffect: Equatable {
        case reconnect(delayMs: Int)
        case fail
    }

    /// Surfaced once the live reconnect budget is spent — kept distinct from a
    /// hard decode error's "Playback failed" so the user knows the stream
    /// dropped rather than failed to decode.
    static let connectionLostMessage = "Connection lost"

    private(set) var state: PlayerState = .idle
    private var policy: ReconnectPolicy
    /// True from a scheduled reconnect until the stream plays again: VLC's
    /// opening / buffering events in between belong to the attempt and keep the
    /// "Reconnecting n/N" pill up instead of flipping back to a bare spinner.
    private var attemptInFlight = false
    /// Whether a reconnect attempt is pending or opening (read by `+Vlc`).
    var isAttemptInFlight: Bool { attemptInFlight }

    /// Whether the current stream is live (infinite). A live stream that reports
    /// EOF (`.ended`) has actually dropped — TiviMate/Media3 treat this as an
    /// error and reconnect — so a live `.ended` is routed through the reconnect
    /// budget. A finite stream (VOD / catch-up archive) that ends has genuinely
    /// finished, so its `.ended` stays terminal. Set by the adapter at load time.
    var isLive = false

    init(policy: ReconnectPolicy = ReconnectPolicy()) {
        self.policy = policy
    }

    mutating func onLoad() {
        policy.reset()
        attemptInFlight = false
        state = .buffering
    }

    mutating func onBuffering() {
        if !attemptInFlight { state = .buffering }
    }

    /// VLC's `.esAdded` / `.playing`: at demux time, before any frame — so during
    /// a reconnect attempt they do not end it (the pill would give way to a bare
    /// spinner for the whole refill); `onProgress` does.
    mutating func onPlaying() {
        guard !attemptInFlight else { return }
        state = .playing
    }

    /// The watchdog saw the clock advance: the stream IS playing, whatever VLCKit's
    /// state machine says (it parks on cache-% events) — ends any attempt.
    mutating func onProgress() {
        attemptInFlight = false
        state = .playing
    }

    mutating func onEnded() { state = .ended }

    mutating func onStopped() {
        policy.reset()
        attemptInFlight = false
        state = .idle
    }

    /// The watchdog saw 30 s of stable playback: the budget is fresh again.
    mutating func onStable() { policy.reset() }

    /// A live stream whose budget runs out "lost its connection" whatever libVLC's
    /// last word was (a dead host and a decode error both read as `.error` there);
    /// a finite stream keeps the specific message.
    mutating func onError(_ message: String) -> ErrorEffect {
        guard let delay = policy.nextDelayMs() else {
            attemptInFlight = false
            state = .error(isLive ? Self.connectionLostMessage : message)
            return .fail
        }
        attemptInFlight = true
        state = .reconnecting(ReconnectAttempt(number: policy.attemptsSpent, total: policy.maxAttempts))
        return .reconnect(delayMs: delay)
    }

    /// The watchdog's verdict: a silently wedged stream is a drop — same budget,
    /// same visible reconnect, same "Connection lost" once it is spent.
    mutating func onStall() -> ErrorEffect { onError(Self.connectionLostMessage) }
}
