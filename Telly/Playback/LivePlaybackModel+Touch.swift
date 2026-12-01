import Foundation

/// The touch input slice of ``LivePlaybackModel``: the iPhone/iPad mirror of the
/// remote, funnelled through the same ``TouchKeyMap`` → ``onKey(_:)`` path.
///
/// A long press is the touch long-OK (it opens the quick-bar). SwiftUI fires the
/// long press at its threshold and still ends the underlying drag when the finger
/// lifts, so that release must not also read as a tap: the long press stamps
/// ``longPressedAtMs`` and a tap inside the grace window is swallowed. Deadline
/// math over the injected clock (the ``OverlayVisibility`` idiom), so it is
/// deterministic in tests and self-healing — a stale stamp simply expires.
extension LivePlaybackModel {
    /// How long after a long press a tap is still read as that press's release.
    static let longPressGraceMs = 1_500

    /// A long press on the stage: remember when, then deliver the long-OK key.
    func onTouchLongPress() {
        longPressedAtMs = now()
        _ = onKey(.longOk)
    }

    /// A tap or swipe on the stage, mapped to a key — unless it is the release of
    /// a long press that has just fired.
    func onTouch(_ gesture: TouchGesture) {
        let release = gesture == .tap && swallowsTap
        longPressedAtMs = nil
        guard !release else { return }
        _ = onKey(TouchKeyMap.key(for: gesture, overlay: overlay))
    }

    /// Whether a tap right now is the pending long press's own release.
    private var swallowsTap: Bool {
        guard let longPressedAtMs else { return false }
        return now() - longPressedAtMs <= Self.longPressGraceMs
    }
}
