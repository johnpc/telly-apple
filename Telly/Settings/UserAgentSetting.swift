import Foundation

/// The `User-Agent` Telly sends when fetching playlists, guides and streams.
/// Some providers reject the stock CFNetwork / libVLC agents outright, so the
/// default imitates the Android reference player most providers allow-list. A
/// per-playlist override (keyed by the playlist URL, Android parity) wins over
/// the global setting, which wins over the default. Pure over the store seam.
enum UserAgentSetting {
    /// A TiviMate-shaped agent string — what most IPTV panels expect to see.
    static let defaultValue = "TiviMate/5.1.6 (Linux; Android 11)"

    /// The agent for `url` (a playlist URL, or nil for streams / guide fetches).
    static func resolve(for url: String?, store: KeyValueStore) -> String {
        if let url, let own = store.readString(PlaylistSettingsKeys.userAgentKey(url))?.nonBlank {
            return own
        }
        return store.readString(SettingsKey.userAgent.rawValue)?.nonBlank ?? defaultValue
    }

    /// The libVLC per-media option that sets the HTTP agent for a stream.
    static func mediaOption(_ userAgent: String) -> String { ":http-user-agent=\(userAgent)" }
}
