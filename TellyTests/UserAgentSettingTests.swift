import Testing
@testable import Telly

/// The User-Agent resolution order (per-playlist → global → default), blank
/// handling, and the libVLC option string.
struct UserAgentSettingTests {
    private let url = "http://host/get.php?username=u&password=p"

    @Test func defaultLooksLikeTiviMate() {
        #expect(UserAgentSetting.defaultValue.hasPrefix("TiviMate/"))
    }

    @Test func resolvesPerPlaylistThenGlobalThenDefault() {
        let kv = InMemoryKeyValueStore()
        #expect(UserAgentSetting.resolve(for: url, store: kv) == UserAgentSetting.defaultValue)
        #expect(UserAgentSetting.resolve(for: nil, store: kv) == UserAgentSetting.defaultValue)
        kv.writeString("Global/1", SettingsKey.userAgent.rawValue)
        #expect(UserAgentSetting.resolve(for: url, store: kv) == "Global/1")
        #expect(UserAgentSetting.resolve(for: nil, store: kv) == "Global/1")
        kv.writeString("Own/2", PlaylistSettingsKeys.userAgentKey(url))
        #expect(UserAgentSetting.resolve(for: url, store: kv) == "Own/2")
        #expect(UserAgentSetting.resolve(for: "http://other", store: kv) == "Global/1")
    }

    @Test func blankValuesFallThrough() {
        let kv = InMemoryKeyValueStore()
        kv.writeString("  ", SettingsKey.userAgent.rawValue)
        kv.writeString("", PlaylistSettingsKeys.userAgentKey(url))
        #expect(UserAgentSetting.resolve(for: url, store: kv) == UserAgentSetting.defaultValue)
    }

    @Test func mediaOptionIsTheLibVlcHttpAgentOption() {
        #expect(UserAgentSetting.mediaOption("X/1") == ":http-user-agent=X/1")
    }
}
