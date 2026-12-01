import Foundation

/// One channel play, from tune to the next tune / close: which channel and
/// stream (raw URL — redacted at render), when it started, and the engine's
/// ``PlaybackStats`` at the end. The last one is persisted for the diagnostics
/// report (``PlaybackSessionStore``).
struct PlaybackSessionSummary: Equatable, Codable {
    let channelName: String
    let streamUrl: String
    let startedAtMs: Int
    var stats = PlaybackStats()
}

/// Persists the most recent ``PlaybackSessionSummary`` as JSON in the flat
/// ``KeyValueStore`` so "Test playlist" can include the last playback facts.
struct PlaybackSessionStore {
    static let key = "playback_last_session"
    let store: KeyValueStore

    func save(_ session: PlaybackSessionSummary) {
        guard let data = try? JSONEncoder().encode(session) else { return }
        store.writeString(String(decoding: data, as: UTF8.self), Self.key)
    }

    func last() -> PlaybackSessionSummary? {
        guard let json = store.readString(Self.key) else { return nil }
        return try? JSONDecoder().decode(PlaybackSessionSummary.self, from: Data(json.utf8))
    }
}
