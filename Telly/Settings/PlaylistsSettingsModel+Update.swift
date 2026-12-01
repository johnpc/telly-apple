import Foundation

/// The user-triggered playlist refresh actions for ``PlaylistsSettingsModel``,
/// split out so the core stays within budget. Each returns an ``UpdateOutcome``
/// so the Settings controls can surface a spinner + success/failure message
/// (``UpdateActionButton``) that NAMES the cause — a failed fetch leaves the
/// stored copy intact, and its typed failure is also persisted per playlist
/// (``PlaylistHealthStore``, via the updater's `record` hook) for the detail pane.
extension PlaylistsSettingsModel {
    /// Re-fetches one playlist, republishes, conditionally refreshes the EPG, then
    /// reports its post-update channel count (or why the fetch failed).
    @discardableResult
    func updateNow(_ url: String) async -> UpdateOutcome {
        let result = await updater.update(url)
        refreshed(); await maybeRefreshEpg(anyUpdated: result.succeeded)
        return .forOne(result, channelCount: channelCount(for: url))
    }

    /// Re-fetches every stored playlist, conditionally refreshes the EPG, then
    /// reports the total channel count (or the first cause if none refreshed).
    @discardableResult
    func updateAll() async -> UpdateOutcome {
        let results = await updater.updateAll(playlists.map(\.url))
        refreshed(); await maybeRefreshEpg(anyUpdated: results.contains(where: \.succeeded))
        return .forAll(results, channelCount: (try? channelStore.totalCount()) ?? 0)
    }

    /// The persisted last-refresh / last-EPG outcome for the detail pane.
    func health(for url: String) -> PlaylistHealth { healthStore.health(url) }

    var healthStore: PlaylistHealthStore { PlaylistHealthStore(store: settings.backing) }

    private func channelCount(for url: String) -> Int {
        guard let id = playlists.first(where: { $0.url == url })?.id else { return 0 }
        return (try? channelStore.channels(playlistId: Int(id)).count) ?? 0
    }
}
