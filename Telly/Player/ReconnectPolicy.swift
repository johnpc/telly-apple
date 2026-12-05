import Foundation

/// Live-stream auto-reconnect budget. On each drop / stall the engine asks for
/// the ``nextDelayMs()`` backoff — 1 s, 2 s, 4 s, 8 s, capped at `maxDelayMs`
/// (the stream-resilience contract's C13 schedule) — and re-creates the media
/// after it. Once `maxAttempts` retries are spent ``nextDelayMs()`` returns
/// `nil` and the engine surfaces "Connection lost" with a Retry action. The
/// budget is ``reset()`` by a fresh tune and by 30 s of stable playback (never
/// by the first frame alone: a stream that flaps every few seconds must run out
/// of budget instead of reconnecting forever). Four attempts × an 8 s opening
/// timeout + 1+2+4+8 s of backoff keeps a dead stream's error under 60 s (C6).
/// Pure logic, no clock — the engine owns the scheduling (ported from Android).
struct ReconnectPolicy {
    let maxAttempts: Int
    private let baseDelayMs: Int
    private let maxDelayMs: Int
    private var attempt = 0

    init(maxAttempts: Int = 4, baseDelayMs: Int = 1_000, maxDelayMs: Int = 8_000) {
        self.maxAttempts = maxAttempts
        self.baseDelayMs = baseDelayMs
        self.maxDelayMs = maxDelayMs
    }

    /// Attempts handed out since the last reset (the "n" in "Reconnecting n/N").
    var attemptsSpent: Int { attempt }

    /// Next backoff delay in milliseconds, or `nil` once the retry budget is spent.
    mutating func nextDelayMs() -> Int? {
        guard attempt < maxAttempts else { return nil }
        let delay = min(baseDelayMs << attempt, maxDelayMs)
        attempt += 1
        return delay
    }

    /// Clears the spent attempts (fresh tune, or 30 s of stable playback).
    mutating func reset() {
        attempt = 0
    }
}
