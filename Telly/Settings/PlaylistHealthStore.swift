import Foundation

/// Persists each playlist's ``PlaylistHealth`` (last refresh outcome + last EPG
/// outcome) as JSON under a per-URL key in the flat ``KeyValueStore``, so the
/// Settings detail pane and the diagnostics report can show what last happened
/// without re-fetching. Pure over the injected store; the clock is the caller's.
struct PlaylistHealthStore {
    let store: KeyValueStore

    func health(_ url: String) -> PlaylistHealth {
        guard let json = store.readString(PlaylistSettingsKeys.healthKey(url)),
              let health = try? JSONDecoder().decode(PlaylistHealth.self, from: Data(json.utf8)) else {
            return PlaylistHealth()
        }
        return health
    }

    /// Records a refresh result (the ``PlaylistUpdater`` hook).
    func recordPlaylist(_ url: String, _ result: PlaylistUpdateResult, atMs: Int64) {
        var health = health(url)
        switch result {
        case let .updated(channels): health.playlist = .updated(channels: channels, atMs: atMs)
        case let .failed(failure): health.playlist = .failed(failure, atMs: atMs)
        }
        save(url, health)
    }

    /// Records a guide refresh outcome (the ``EpgRefresher`` hook).
    func recordEpg(_ url: String, _ outcome: EpgRefreshOutcome) {
        var health = health(url)
        health.epg = outcome
        save(url, health)
    }

    private func save(_ url: String, _ health: PlaylistHealth) {
        guard let data = try? JSONEncoder().encode(health) else { return }
        store.writeString(String(decoding: data, as: UTF8.self), PlaylistSettingsKeys.healthKey(url))
    }
}
