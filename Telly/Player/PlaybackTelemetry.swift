import Foundation

/// The playback health log — one line per notable event, in the vocabulary of
/// Android's `PlaybackTelemetry` so a freeze report reads the same on every
/// client: state changes with how long the previous state lasted (a playing →
/// buffering → playing pair is a rebuffer and its duration), each stall the
/// watchdog called, every reconnect attempt with its backoff, the spent budget
/// and its reset. Pure: the sink is injected (the VLC adapter logs under
/// `os.Logger` category `telly-play`; tests capture the lines).
struct PlaybackTelemetry {
    private let sink: (String) -> Void
    private var stateLabel = PlayerState.idle.label
    private var stateSinceMs: Int

    init(startedAtMs: Int = 0, sink: @escaping (String) -> Void) {
        self.sink = sink
        stateSinceMs = startedAtMs
    }

    func onLoad(_ streamUrl: String) { sink("tune \(Self.streamLabel(streamUrl))") }

    /// A state change (repeats are ignored) with the previous state's duration.
    mutating func onState(_ state: PlayerState, atMs: Int, positionMs: Int) {
        let next = state.label
        guard next != stateLabel else { return }
        sink("state \(stateLabel) -> \(next) after \(atMs - stateSinceMs)ms at \(positionMs)ms")
        stateLabel = next
        stateSinceMs = atMs
    }

    func onStall(_ mode: StallDetector.Mode, positionMs: Int, demuxBytes: Int) {
        sink("STALL \(mode): no progress at \(positionMs)ms, \(demuxBytes) bytes demuxed")
    }

    func onReconnect(_ attempt: ReconnectAttempt, delayMs: Int) {
        sink("reconnect \(attempt.number)/\(attempt.total) in \(delayMs)ms")
    }

    func onBudgetSpent() { sink("reconnect budget spent") }

    func onStable() { sink("budget reset after stable playback") }

    /// A loggable stream label: host + last path segment, never credentials or
    /// query tokens (`iptv.example:8080/…/12345.ts`) — the Android `streamLabel`.
    static func streamLabel(_ url: String) -> String {
        let noQuery = url.split(separator: "?", maxSplits: 1, omittingEmptySubsequences: false).first.map(String.init) ?? url
        let afterScheme = noQuery.range(of: "://").map { String(noQuery[$0.upperBound...]) } ?? noQuery
        let segments = afterScheme.split(separator: "/", omittingEmptySubsequences: false)
        let authority = segments.first.map(String.init) ?? ""
        let host = authority.split(separator: "@", omittingEmptySubsequences: false).last.map(String.init) ?? authority
        let last = segments.count > 1 ? String(segments[segments.count - 1]) : ""
        return last.isEmpty ? host : "\(host)/…/\(last)"
    }
}
