import Foundation

/// Runs the "Test playlist" probe: the SAME ``PlaylistLoader`` path the wizard
/// and refresh use (so the diagnosis matches what the user sees), plus the
/// persisted EPG outcome and the last playback session. Every seam is injected;
/// the result is a ``DiagnosticsInput`` the sheet rows and report render from.
struct PlaylistDiagnosticsRunner {
    let loader: PlaylistLoader
    let health: PlaylistHealthStore
    let sessions: PlaybackSessionStore
    let userAgent: (String) -> String
    let device: DeviceInfo
    let now: () -> Int64

    func run(_ url: String) async -> DiagnosticsInput {
        DiagnosticsInput(device: device, timestampMs: now(), sourceUrl: url, userAgent: userAgent(url),
                         outcome: await loader.load(url), epg: health.health(url).epg,
                         playback: sessions.last())
    }
}
