/// Re-imports a stored playlist by re-fetching its source and re-parsing it —
/// the Apple mirror of Android's `PlaylistUpdater`. Each update is isolated: a
/// failed fetch (or store write) leaves the previously-stored copy untouched and
/// reports the typed ``PlaylistLoadFailure`` (never a bare `false`), and every
/// result is handed to `record` so Settings can show the last outcome. The
/// loader, the store and the clock are injected, keeping the logic testable.
struct PlaylistUpdater {
    let loader: PlaylistLoader
    let store: PlaylistStore
    let now: () -> Int64
    /// Re-imports an Xtream account from its stored `apiUrl` (creds embedded).
    /// Defaults to throwing so the M3U-only construction stays unchanged; the
    /// app factory wires the real client.
    var xtream: (String) async throws -> M3uPlaylist = { _ in throw XtreamError.unauthorized }
    /// Receives every result (the ``PlaylistHealthStore`` hook); a no-op default.
    var record: (String, PlaylistUpdateResult) -> Void = { _, _ in }

    /// Re-fetches and re-imports the playlist at `url`; the re-add replaces its
    /// channels while `PlaylistStore` carries user flags/overrides forward. An
    /// Xtream identity re-runs the client import; otherwise the M3U is re-loaded.
    func update(_ url: String) async -> PlaylistUpdateResult {
        let result = await reimport(url)
        record(url, result)
        return result
    }

    private func reimport(_ url: String) async -> PlaylistUpdateResult {
        let playlist: M3uPlaylist
        if XtreamCredentials.isApiUrl(url) {
            do { playlist = try await xtream(url) } catch { return .failed(.from(error)) }
        } else {
            switch await loader.load(url) {
            case let .loaded(loaded): playlist = loaded.playlist
            case let .rejected(_, _, failure), let .failed(failure): return .failed(failure)
            }
        }
        guard (try? store.add(sourceUrl: url, playlist: playlist, name: nil, nowMs: now())) != nil else {
            return .failed(.other("Couldn’t save the playlist"))
        }
        return .updated(channels: playlist.channels.count)
    }

    /// Updates each URL in turn; the results line up with `urls`.
    func updateAll(_ urls: [String]) async -> [PlaylistUpdateResult] {
        var results: [PlaylistUpdateResult] = []
        for url in urls { results.append(await update(url)) }
        return results
    }
}
