import Foundation

/// Pure builders for the per-playlist preference keys — the Apple mirror of
/// Android's `PlaylistExtraSettings` / `SettingsRowsPlaylists` key formats. Each
/// key namespaces a scalar setting by the playlist's source URL (and, for group
/// visibility, the group name) so multiple playlists keep independent settings
/// in the flat `KeyValueStore`.
enum PlaylistSettingsKeys {
    /// Hours between auto-refreshes for the playlist at `url` (0 = None).
    static func updateIntervalKey(_ url: String) -> String { "playlist_update_interval:\(url)" }

    /// Whether the playlist at `url` refreshes on app start.
    static func updateOnStartKey(_ url: String) -> String { "playlist_update_on_start:\(url)" }

    /// Whether the playlist at `url` is enabled (its channels visible).
    static func enabledKey(_ url: String) -> String { "playlist_enabled:\(url)" }

    /// The per-playlist `User-Agent` override (blank = the global setting).
    static func userAgentKey(_ url: String) -> String { "playlist_user_agent:\(url)" }

    /// The persisted ``PlaylistHealth`` record (last refresh / EPG outcome).
    static func healthKey(_ url: String) -> String { "playlist_health:\(url)" }

    /// The last good playlist body (``PlaylistSnapshotStore``).
    static func snapshotKey(_ url: String) -> String { "playlist_snapshot:\(url)" }

    /// Whether `group` within the playlist at `url` is enabled (visible).
    static func groupEnabledKey(_ url: String, group: String) -> String {
        "playlist_group_enabled:\(url):\(group)"
    }

    /// The interval choices (hours) the picker surfaces; 0 = None.
    static let PLAYLIST_INTERVAL_CHOICES = [0, 1, 2, 4, 8, 12, 24]
}
