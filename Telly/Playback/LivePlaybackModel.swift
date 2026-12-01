import Foundation

/// The live-playback orchestrator: ONE ``LiveSession`` value (single-stream overlay
/// machine, or multiview) plus the pure timed cores (``PendingZap`` /
/// ``ZapKeepFrame`` / ``ChannelZapper`` / ``PlaybackKeyPolicy``) over a real
/// ``PlayerEngine`` and a channel snapshot — a thin `@MainActor @Observable`
/// holder ticked by the screen's timer, never a coroutine host. Every decision
/// lives here; the screen renders `overlay`/`current`/`holdsLastFrame` and
/// forwards keys and touches through ``onKey(_:)`` / ``onTouch(_:)``.
@MainActor
@Observable
final class LivePlaybackModel {
    let engine: any PlayerEngine
    /// Mints a fresh engine per multiview tile; defaulted to the real VLCKit one.
    let makeEngine: @MainActor () -> any PlayerEngine
    /// WHERE the stage is — single-stream playback with its overlay machine, or
    /// the N-up multiview session — as one value (see ``LiveSession``). `internal`
    /// setter: the `+Session` helpers in this module drive its transitions.
    var session: LiveSession = .single(OverlayVisibility())
    let channels: [ChannelEntity]
    /// Tuned channel; `internal` setter for the `+Tune` sibling.
    var current: ChannelEntity?
    /// The current video resize / aspect-ratio mode, applied on start / tune.
    var resizeMode: ResizeMode
    let persistResizeMode: (ResizeMode) -> Void
    /// Set by the search quick-bar slot; the screen presents the search cover,
    /// whose model `makeSearchModel` builds (nil in unit tests).
    var searchRequested = false
    let makeSearchModel: (@MainActor () -> SearchModel)?
    /// Which live-transport control the expanded `.infoTransport` row has focused.
    var transportFocus: LiveTransportButton = .playPause
    /// The quick-bar's slot cursor: Multiview first, so OK right after opening
    /// the bar still enters multiview as the key map documents.
    var quickBarFocus: QuickBarAction = .multiview
    /// The stats the stream-info card renders (`+StreamInfo`), and when a touch
    /// long-press fired so its own release is not read as a tap (`+Touch`).
    var liveStats = PlaybackStats()
    var longPressedAtMs: Int?
    /// The channel play in progress, and where a finished one is recorded.
    var currentSession: PlaybackSessionSummary?
    var recordSession: (PlaybackSessionSummary) -> Void = { _ in }
    var pendingZap = PendingZap()
    var keepFrame = ZapKeepFrame()
    let keymap: PlayerKeymap
    let timeouts: PanelTimeouts
    let now: () -> Int
    let persistLastChannel: (Int) -> Void
    let loadLastChannel: () -> Int?
    /// The channel the stage was opened ON (a tapped row); nil restores the last-watched.
    let initialChannelId: Int?
    let onExitToGuide: () -> Void
    /// Now/next feed for the info overlay (wired to `GuideEpgStore`; no data by default).
    let nowNext: (ChannelEntity) -> NowNext?

    #if DEBUG
    /// Screenshot-only hooks (`+DebugOverlays`): hold the black stage under a
    /// pinned overlay, and feed the track picker without a decoded stream.
    var debugHoldFrame = false
    var debugSnapshot: TrackSnapshot?
    #endif

    init(engine: any PlayerEngine,
         channels: [ChannelEntity],
         makeEngine: @escaping @MainActor () -> any PlayerEngine = { VLCKitPlayerEngine() },
         keymap: PlayerKeymap = PlayerKeymap(),
         timeouts: PanelTimeouts = .default,
         now: @escaping () -> Int,
         persistLastChannel: @escaping (Int) -> Void,
         loadLastChannel: @escaping () -> Int?,
         initialChannelId: Int? = nil,
         onExitToGuide: @escaping () -> Void,
         nowNext: @escaping (ChannelEntity) -> NowNext? = { _ in nil },
         resizeMode: ResizeMode = .fit,
         persistResizeMode: @escaping (ResizeMode) -> Void = { _ in },
         makeSearchModel: (@MainActor () -> SearchModel)? = nil) {
        self.engine = engine
        self.resizeMode = resizeMode
        self.persistResizeMode = persistResizeMode
        self.makeSearchModel = makeSearchModel
        self.channels = channels
        self.makeEngine = makeEngine
        self.keymap = keymap
        self.timeouts = timeouts
        self.now = now
        self.persistLastChannel = persistLastChannel
        self.loadLastChannel = loadLastChannel
        self.initialChannelId = initialChannelId
        self.onExitToGuide = onExitToGuide
        self.nowNext = nowNext
    }

}
