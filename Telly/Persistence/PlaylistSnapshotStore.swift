import Foundation

/// The last good playlist body per source URL, kept in the durable key-value
/// store (`UserDefaults`) so an imported playlist keeps its channels when the
/// local database is lost — tvOS may purge an app's local files while it is
/// suspended, and the synced-config restore then has only the URL to go on
/// (issue #17: a home server that is off brought the playlist back empty).
/// Bodies over ``maxBytes`` are not kept: tvOS caps an app's persistent
/// defaults at ~500 KB, shared with every other preference.
struct PlaylistSnapshotStore {
    let store: KeyValueStore
    var maxBytes = 100_000

    /// The kept playlist for `url`, parsed; nil when none was kept.
    func playlist(_ url: String) -> M3uPlaylist? {
        guard let text = store.readString(PlaylistSettingsKeys.snapshotKey(url)) else { return nil }
        let playlist = M3uParser.parse(text)
        return playlist.channels.isEmpty ? nil : playlist
    }

    /// Keeps `response` as the snapshot for `url` when it is a usable playlist
    /// within budget; anything else leaves the previous snapshot untouched, so
    /// an error page or an empty body never replaces a good copy.
    func keep(_ url: String, _ response: PlaylistFetchResponse) {
        guard response.isSuccess, response.text.utf8.count <= maxBytes,
              !M3uParser.parse(response.text).channels.isEmpty else { return }
        store.writeString(response.text, PlaylistSettingsKeys.snapshotKey(url))
    }

    /// Wraps a fetch so every usable body it returns is kept — the one seam the
    /// wizard import and the refresh both go through.
    func recording(_ fetch: @escaping PlaylistFetch) -> PlaylistFetch {
        { url in
            let response = try await fetch(url)
            keep(url, response)
            return response
        }
    }
}
