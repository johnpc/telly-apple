import SwiftUI

/// Shared player state-chrome, factored out of ``PlaybackScreen`` and
/// ``LivePlaybackScreen`` so the buffering spinner / "Reconnecting n/N" pill /
/// error card and the iOS Close button live in exactly one place. Callers say
/// WHETHER the chrome may show (`holdsFrame`: the live screen holds the previous
/// frame under a zap, TiviMate-style, so no spinner then); this view decides HOW
/// each ``PlayerState`` looks. The invisible ``PlaybackStateBeacon`` is always
/// present so accessibility (and the acceptance suite) can read the raw state.
struct PlaybackStateOverlay: View {
    let state: PlayerState
    var holdsFrame = false
    let onRetry: () -> Void

    var body: some View {
        ZStack {
            PlaybackStateBeacon(state: state)
            if !holdsFrame { chrome }
        }
    }

    @ViewBuilder private var chrome: some View {
        switch state {
        case .buffering:
            ProgressView().controlSize(.large).tint(.white)
                .accessibilityIdentifier("player.buffering")
        case let .reconnecting(attempt):
            Text("Reconnecting \(attempt.number)/\(attempt.total)")
                .font(.headline).foregroundStyle(.white)
                .padding(.horizontal, 16).padding(.vertical, 8)
                .background(.ultraThinMaterial, in: Capsule())
                .accessibilityIdentifier("player.reconnecting")
        case let .error(message):
            PlaybackErrorView(message: message, onRetry: onRetry)
        default:
            EmptyView()
        }
    }
}

/// A 1-pt accessibility element in the stage's corner whose label is the engine
/// state (`playing`, `buffering`, `reconnecting 2/4`, `error`): VoiceOver gets a
/// status, the acceptance suite a deterministic anchor (`player.state`) that does
/// not depend on which chrome happens to be visible.
private struct PlaybackStateBeacon: View {
    let state: PlayerState

    var body: some View {
        Color.clear
            .frame(width: 1, height: 1)
            .allowsHitTesting(false)
            .accessibilityElement(children: .ignore)
            .accessibilityIdentifier("player.state")
            .accessibilityLabel(state.label)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }
}

#if !os(tvOS)
/// Top-leading dismiss affordance for the touch platforms; tvOS uses the Menu
/// button instead so this is compiled out there.
struct PlaybackCloseButton: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack {
            HStack {
                Button { dismiss() } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.title).foregroundStyle(.white)
                }
                .accessibilityIdentifier("player.close")
                .accessibilityLabel("Close player")
                .padding()
                Spacer()
            }
            Spacer()
        }
    }
}
#endif
