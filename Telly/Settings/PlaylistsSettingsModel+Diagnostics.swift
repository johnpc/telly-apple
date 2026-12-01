import Foundation

/// The "Test playlist" seam of ``PlaylistsSettingsModel``: builds the probe
/// runner over the SAME loader the updater refreshes with (so the diagnosis
/// matches what refresh sees), the persisted health + last-playback records,
/// and the per-playlist User-Agent. Split out so the core stays within budget.
extension PlaylistsSettingsModel {
    func makeDiagnosticsModel() -> PlaylistDiagnosticsModel {
        let runner = PlaylistDiagnosticsRunner(
            loader: updater.loader, health: healthStore,
            sessions: PlaybackSessionStore(store: settings.backing),
            userAgent: { [settings] in settings.userAgent(url: $0) },
            device: .current, now: { Int64(Date().timeIntervalSince1970 * 1_000) })
        return PlaylistDiagnosticsModel(probe: runner.run)
    }

    /// The per-playlist `User-Agent` override (blank = global / default).
    func userAgentOverride(for url: String) -> String {
        settings.backing.readString(PlaylistSettingsKeys.userAgentKey(url)) ?? ""
    }

    func setUserAgentOverride(for url: String, _ agent: String) { settings.setUserAgent(url: url, agent) }
}
