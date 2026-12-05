import SwiftUI

/// The transient overlay layers for ``LivePlaybackScreen`` (zap flash, quick-bar,
/// multiview) plus the engine-state chrome, split out so the screen stays within
/// the source-line budget. Each `model.overlay`-driven layer carries the shared
/// `overlayTransition` — a graceful fade + rise in, a quick fade out — animated by
/// the host ZStack's ambient `Motion.overlayIn` transaction. The state chrome
/// reflects `engine.state`, not the overlay, so it is not part of that motion.
extension LivePlaybackScreen {
    @ViewBuilder var zapOverlay: some View {
        if case .zapInfo = model.overlay {
            ZapOverlayView(channel: model.current)
                .overlayTransition(reduceMotion: reduceMotion)
        }
    }

    @ViewBuilder var quickBarOverlay: some View {
        if case .quickBar = model.overlay {
            QuickBarView(video: model.engine.video, subtitles: model.quickBarSubtitles,
                         sync: model.quickBarSync, onAction: { model.onQuickBarAction($0) },
                         onScroll: { model.keepOverlayAlive() }, focused: remoteCursor)
                .overlayTransition(reduceMotion: reduceMotion)
        }
    }

    /// The slot cursor exists only where a remote drives it.
    private var remoteCursor: QuickBarAction? {
        #if os(tvOS)
        return model.quickBarFocus
        #else
        return nil
        #endif
    }

    @ViewBuilder var infoOverlay: some View {
        switch model.overlay {
        case .info:
            InfoOverlayView(channel: model.current, nowNext: model.currentInfo,
                            nowMs: model.now(), expanded: false)
                .overlayTransition(reduceMotion: reduceMotion)
        case .infoTransport:
            InfoOverlayView(channel: model.current, nowNext: model.currentInfo,
                            nowMs: model.now(), expanded: true,
                            transportFocus: model.transportFocus,
                            isPaused: model.engine.paused,
                            onTransport: { model.tapTransport($0) })
                .overlayTransition(reduceMotion: reduceMotion)
        default:
            EmptyView()
        }
    }

    @ViewBuilder var multiviewOverlay: some View {
        if let session = model.multiview {
            MultiviewGridView(session: session)
                .overlayTransition(reduceMotion: reduceMotion)
        }
    }

    var stateOverlay: some View {
        PlaybackStateOverlay(state: model.engine.state, holdsFrame: model.holdsLastFrame,
                             onRetry: { model.retryPlayback() })
    }
}
