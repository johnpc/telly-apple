import Foundation

/// Everything the diagnostics report prints, gathered by ``PlaylistDiagnosticsRunner``
/// and rendered by the pure ``DiagnosticsReport``. URLs are stored RAW here and
/// redacted at render time, so the redaction has exactly one home.
struct DiagnosticsInput: Equatable {
    let device: DeviceInfo
    let timestampMs: Int64
    let sourceUrl: String
    let userAgent: String
    let outcome: PlaylistLoadOutcome
    let epg: EpgRefreshOutcome
    let playback: PlaybackSessionSummary?
}

/// One row of the "Test playlist" result (a stable key, its label and value),
/// derived from the outcome — one pure place so the sheet renders and never
/// decides. `key` is also the row's accessibility identifier suffix.
struct DiagnosticsRow: Equatable, Identifiable {
    let key: String
    let label: String
    let value: String
    var id: String { key }
}

extension DiagnosticsInput {
    var rows: [DiagnosticsRow] {
        let response = outcome.response
        let probe = outcome.probe
        return [
            DiagnosticsRow(key: "result", label: "Result",
                           value: outcome.failure?.message ?? "Playlist OK"),
            DiagnosticsRow(key: "status", label: "HTTP status",
                           value: response?.status.map(String.init) ?? "—"),
            DiagnosticsRow(key: "contentType", label: "Content type", value: response?.contentType ?? "—"),
            DiagnosticsRow(key: "bytes", label: "Bytes", value: response.map { "\($0.bytes)" } ?? "—"),
            DiagnosticsRow(key: "elapsed", label: "Elapsed", value: response.map { "\($0.elapsedMs) ms" } ?? "—"),
            DiagnosticsRow(key: "channels", label: "Channels", value: probe.map { "\($0.channelCount)" } ?? "—"),
            DiagnosticsRow(key: "groups", label: "Groups", value: probe.map { "\($0.groupCount)" } ?? "—"),
        ]
    }
}
