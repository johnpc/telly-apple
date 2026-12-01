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

/// The rows the "Test playlist" sheet shows (label + value), derived from the
/// outcome — one pure place so the sheet renders and never decides.
struct DiagnosticsRow: Equatable, Identifiable {
    let label: String
    let value: String
    var id: String { label }
}

extension DiagnosticsInput {
    var rows: [DiagnosticsRow] {
        let response = outcome.response
        let probe = outcome.probe
        return [
            DiagnosticsRow(label: "Result", value: outcome.failure?.message ?? "Playlist OK"),
            DiagnosticsRow(label: "HTTP status", value: response?.status.map(String.init) ?? "—"),
            DiagnosticsRow(label: "Content type", value: response?.contentType ?? "—"),
            DiagnosticsRow(label: "Bytes", value: response.map { "\($0.bytes)" } ?? "—"),
            DiagnosticsRow(label: "Elapsed", value: response.map { "\($0.elapsedMs) ms" } ?? "—"),
            DiagnosticsRow(label: "Channels", value: probe.map { "\($0.channelCount)" } ?? "—"),
            DiagnosticsRow(label: "Groups", value: probe.map { "\($0.groupCount)" } ?? "—"),
        ]
    }
}
