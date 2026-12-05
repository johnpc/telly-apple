import SwiftUI

/// The fullscreen error affordance (stream-resilience contract C6 / C8): the
/// message ("Connection lost" once the reconnect budget is spent, "Playback
/// failed" for a decode error) and a Retry action, so a dead stream is never an
/// endless spinner. iPhone / iPad: a tappable button. Apple TV: the stage's single
/// focus node (``PlaybackKeyLayer``) owns the remote by design — every overlay
/// renders its own cursor instead of taking focus — so the pill is drawn in the
/// focused style and OK is what activates it (``LivePlaybackModel/onKey(_:)``
/// routes OK to `retryPlayback()` while the card is up).
struct PlaybackErrorView: View {
    let message: String
    let onRetry: () -> Void

    var body: some View {
        VStack(spacing: 18) {
            Image(systemName: "wifi.exclamationmark").font(.largeTitle)
            Text(message).font(.headline).accessibilityIdentifier("player.error")
            retry
        }
        .foregroundStyle(.white)
        .multilineTextAlignment(.center)
        .padding(32)
        .background(.black.opacity(0.6), in: RoundedRectangle(cornerRadius: 16))
    }

    @ViewBuilder private var retry: some View {
        #if os(tvOS)
        Text("Retry")
            .font(.headline).foregroundStyle(.black)
            .padding(.horizontal, 28).padding(.vertical, 10)
            .background(.white, in: Capsule())
            .accessibilityIdentifier("player.retry")
            .accessibilityAddTraits(.isButton)
            .accessibilityHint("Press Select to retry")
        #else
        Button("Retry", action: onRetry)
            .buttonStyle(.borderedProminent)
            .accessibilityIdentifier("player.retry")
        #endif
    }
}
