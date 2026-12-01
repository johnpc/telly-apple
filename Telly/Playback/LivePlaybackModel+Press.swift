import Foundation

/// How a press reaches ``LivePlaybackModel`` from either input layer: the remote's
/// Select / long Select (``PlaybackKeyForwarder``) and the touch stage's taps,
/// swipes and long press (``PlaybackTouchLayer``). Both funnel into the same
/// ``onKey(_:)`` → ``PlaybackKeyPolicy`` path; only the mapping differs, since a
/// tap on video means "show info" while the remote's OK is context-dependent.
///
/// A long press is the long-OK (it opens the quick-bar). SwiftUI fires it at its
/// threshold and STILL reports the tap when the finger or button lifts, so that
/// release must not act twice: the long press stamps ``longPressedAtMs`` and a
/// press inside the grace window is consumed. Deadline math over the injected
/// clock (the ``OverlayVisibility`` idiom) — deterministic in tests, and
/// self-healing, since a stale stamp expires instead of eating a later press.
extension LivePlaybackModel {
    /// How long after a long press a press is still read as that press's release.
    static let longPressGraceMs = 1_500

    /// A long press / long Select: remember when, then deliver the long-OK key.
    func onLongPress() {
        longPressedAtMs = now()
        _ = onKey(.longOk)
    }

    /// The remote's Select, unless it is the long press's own release.
    func onSelect() {
        guard !consumedRelease() else { return }
        _ = onKey(.ok)
    }

    /// A tap or swipe on the touch stage, mapped by ``TouchKeyMap``. Either ends
    /// the touch sequence a long press began, so both consume the pending
    /// release — but only a TAP can be mistaken for it; a swipe is real input
    /// whenever it happens.
    func onTouch(_ gesture: TouchGesture) {
        let release = consumedRelease()
        guard !(gesture == .tap && release) else { return }
        _ = onKey(TouchKeyMap.key(for: gesture, overlay: overlay))
    }

    /// Clears any pending long press, reporting whether it was still in grace
    /// (i.e. this press is that long press's release and must not act).
    private func consumedRelease() -> Bool {
        guard let longPressedAtMs else { return false }
        self.longPressedAtMs = nil
        return now() - longPressedAtMs <= Self.longPressGraceMs
    }
}
