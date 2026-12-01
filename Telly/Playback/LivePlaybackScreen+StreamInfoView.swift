import SwiftUI

/// The stream-info overlay layer for ``LivePlaybackScreen``: renders the pushed
/// card over the model's live stats when it is active (the track-picker layer's
/// precedent), so the screen's ZStack just composes it.
extension LivePlaybackScreen {
    @ViewBuilder var streamInfoOverlay: some View {
        if model.streamInfoActive {
            StreamInfoOverlayView(channel: model.current, stats: model.liveStats)
                .overlayTransition(reduceMotion: reduceMotion)
        }
    }
}
