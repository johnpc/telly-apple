import Foundation

/// Renders a ``DiagnosticsInput`` as the plain-text report a user pastes into a
/// bug report. Pure, line-oriented, every URL redacted (``UrlRedactor``); the
/// timestamp is ISO-8601 UTC from epoch millis so no wall clock is read here.
enum DiagnosticsReport {
    static func render(_ input: DiagnosticsInput) -> String {
        var lines = ["Telly diagnostics report",
                     "App: Telly \(input.device.appVersion)",
                     "Device: \(input.device.model) (\(input.device.os))",
                     "Time: \(iso8601(input.timestampMs))",
                     "Playlist URL: \(UrlRedactor.redact(input.sourceUrl))",
                     "User-Agent: \(input.userAgent)"]
        lines += fetchLines(input.outcome.response)
        lines += probeLines(input.outcome.probe)
        lines.append("Failure: \(input.outcome.failure?.message ?? "none")")
        lines.append("EPG: \(epgLine(input.epg))")
        lines.append("Last playback: \(input.playback.map(playbackLine) ?? "none")")
        return lines.joined(separator: "\n")
    }

    static func iso8601(_ ms: Int64) -> String {
        let formatter = ISO8601DateFormatter()
        formatter.timeZone = TimeZone(identifier: "UTC")
        return formatter.string(from: Date(timeIntervalSince1970: TimeInterval(ms) / 1_000))
    }

    private static func fetchLines(_ response: PlaylistFetchResponse?) -> [String] {
        guard let response else { return ["Fetch: no response"] }
        return ["Final URL: \(response.finalUrl.map(UrlRedactor.redact) ?? "—")",
                "HTTP status: \(response.status.map(String.init) ?? "— (in-process)")",
                "Content-Type: \(response.contentType ?? "—")",
                "Bytes: \(response.bytes)  Elapsed: \(response.elapsedMs) ms"]
    }

    private static func probeLines(_ probe: PlaylistProbe?) -> [String] {
        guard let probe else { return ["Body: not inspected"] }
        var lines = ["#EXTM3U header: \(yesNo(probe.hasHeader))  #EXTINF entries: \(probe.extinfCount)",
                     "Channels parsed: \(probe.channelCount)  Groups: \(probe.groupCount)  url-tvg: \(yesNo(probe.hasUrlTvg))",
                     "First lines:"]
        lines += probe.firstLines.enumerated().map { "  \($0.offset + 1): \(UrlRedactor.redactText($0.element))" }
        return lines
    }

    private static func epgLine(_ epg: EpgRefreshOutcome) -> String {
        switch epg {
        case .never: return "never refreshed"
        case let .updated(sources, atMs): return "updated \(sources) source(s) at \(iso8601(atMs))"
        case let .failed(message, atMs): return "failed at \(iso8601(atMs)): \(message)"
        }
    }

    private static func playbackLine(_ session: PlaybackSessionSummary) -> String {
        "\(session.channelName) — \(UrlRedactor.redact(session.streamUrl)); \(session.stats.summary)"
    }

    private static func yesNo(_ value: Bool) -> String { value ? "yes" : "no" }
}
