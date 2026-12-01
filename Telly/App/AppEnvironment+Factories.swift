import Foundation

/// Consumer factories split out of ``AppEnvironment`` to keep each file within
/// the source-line budget. A same-module extension reads the store's internal
/// stored properties freely and inherits its `@MainActor` isolation; the
/// `@Observable` macro tracks only the stored properties in the main type, so
/// nothing here needs to move back.
extension AppEnvironment {
    /// The EPG refresh orchestrator over the real downloader and wall clock,
    /// its cadence/retention threaded from the current settings.
    func makeEpgRefresher() -> EpgRefresher {
        let health = PlaylistHealthStore(store: settings.backing)
        return EpgRefresher(
            playlistStore: playlistStore, programStore: programStore,
            download: { try await EpgDownloader().download(epgUrl: $0) },
            now: { Int(Date().timeIntervalSince1970 * 1_000) },
            customSources: { [epgSourceStore] in ((try? epgSourceStore.forPlaylist($0)) ?? []).map(\.url) },
            status: health.recordEpg,
            intervalMs: settings.epgRefreshIntervalMs, keepPastMs: settings.epgKeepPastMs)
    }

    /// Launch hook: refresh any stale guide data, then republish the feed.
    func refreshEpgIfDue() async {
        try? await makeEpgRefresher().refreshDue()
        guideEpgStore.refresh()
    }

    /// Forced EPG refresh — the "Update EPG now" action and the post-playlist
    /// -update trigger: re-fetches every source regardless of age, then
    /// republishes the guide feed so freshly-imported programmes surface.
    func refreshEpgNow() async {
        try? await makeEpgRefresher().refreshAllNow()
        guideEpgStore.refresh()
    }

    /// A fresh VLC-backed playback engine per presented player, buffered per
    /// the injected store's "Buffer size" setting (read at mint time, so a
    /// changed pick applies on the next tune). Bare `VLCKitPlayerEngine()`
    /// mints elsewhere default to the same persisted setting.
    func makeEngine() -> VLCKitPlayerEngine {
        VLCKitPlayerEngine(buffer: settings.bufferSize, userAgent: settings.userAgent(url: ""))
    }

    /// The recently-watched screen's observable state over the watch-history
    /// and channel stores.
    func makeHistoryModel() -> HistoryListModel {
        HistoryListModel(store: watchHistoryStore, channelStore: channelStore)
    }

    /// The search screen's observable state over the channel/programme stores,
    /// the guide EPG for now/next, and the persisted recent-query history.
    func makeSearchModel() -> SearchModel {
        SearchModel(
            repository: SearchRepository(channelStore: channelStore, programStore: programStore,
                                         epg: EpgRepository(store: programStore)),
            history: SearchHistory(store: settings.backing,
                                   saveEnabled: { [settings] in settings.saveSearchHistory }),
            now: clock, timeZone: .current, myListStore: myListStore())
    }

    /// A live-playback orchestrator over `engine` and the current visible channel
    /// snapshot, wired to `UserDefaults` for last-channel persistence and to the
    /// watch history. `initialChannelId` tunes a tapped channel first; `onTuned`
    /// lets the shared ``LiveEngineStore`` follow the model; `onExitToGuide` is
    /// what BACK at bare playback does. Multiview tiles mint via `tileEngine`.
    func makeLivePlaybackModel(
        engine: any PlayerEngine, initialChannelId: Int? = nil,
        tileEngine: @escaping @MainActor () -> any PlayerEngine = { VLCKitPlayerEngine() },
        onTuned: @escaping (ChannelEntity) -> Void = { _ in },
        onExitToGuide: @escaping () -> Void = {}
    ) -> LivePlaybackModel {
        let key = "lastChannelId"
        let defaults = UserDefaults.standard
        let channels = settings.channelSort.sorted(filteredVisibleChannels())
        let sessions = PlaybackSessionStore(store: settings.backing)
        let model = LivePlaybackModel(
            engine: engine,
            channels: channels,
            makeEngine: tileEngine,
            keymap: settings.playerKeymap,
            timeouts: settings.panelTimeouts,
            now: clock,
            persistLastChannel: { [watchHistoryStore, clock] id in
                defaults.set(id, forKey: key)
                guard let channel = channels.first(where: { $0.id == id }) else { return }
                onTuned(channel)
                try? watchHistoryStore.record(channelKey: ChannelImporter.keyOf(channel), atMs: clock())
            },
            loadLastChannel: { defaults.object(forKey: key) as? Int },
            initialChannelId: initialChannelId,
            onExitToGuide: onExitToGuide,
            nowNext: { [guideEpgStore] channel in guideEpgStore.nowNext(forEpgId: channel.epgId) },
            resizeMode: settings.resizeMode,
            persistResizeMode: { [settings] mode in settings.resizeMode = mode },
            makeSearchModel: makeSearchModel)
        model.recordSession = sessions.save
        return model
    }
}
