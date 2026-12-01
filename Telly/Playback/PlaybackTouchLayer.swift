import SwiftUI

/// The live stage's touch input layer on iPhone / iPad: a transparent
/// full-screen sibling of the overlay layers (never their ancestor — the
/// ``PlaybackKeyLayer`` precedent) that maps taps, the four swipes and a long
/// press onto the SAME ``PlaybackKey`` vocabulary the tvOS remote uses.
///
/// Being a sibling BELOW the overlays is what makes the mapping correct: a tap
/// on an overlay's own control (a quick-bar slot, a panel row) lands on that
/// control only, instead of being delivered to the stage as well — which
/// otherwise dismissed the very card the slot had just opened. Taps on bare
/// video still reach this layer, since the overlays only cover the bottom bar.
/// Compiled out on tvOS, where the key layer owns input.
struct PlaybackTouchLayer: View {
    let model: LivePlaybackModel

    /// Seconds a press must be held to count as the long-OK (quick-bar) — shared
    /// with the remote's long Select so both platforms feel the same.
    static let longPressSeconds = 0.6

    var body: some View {
        #if os(tvOS)
        EmptyView()
        #else
        Color.clear
            .ignoresSafeArea()
            .contentShape(Rectangle())
            .gesture(DragGesture(minimumDistance: 0).onEnded { value in
                model.onTouch(TouchGesture.swipe(dx: value.translation.width, dy: value.translation.height))
            })
            .simultaneousGesture(LongPressGesture(minimumDuration: Self.longPressSeconds).onEnded { _ in
                model.onLongPress()
            })
        #endif
    }
}
