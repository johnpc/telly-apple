import Foundation

/// The quick-bar's key map, split from ``PlaybackKeyPolicy`` so the core stays
/// within its source-line budget. LEFT/RIGHT walk the bar's slot cursor and OK
/// activates it; BACK dismisses the bar; every other key is inert there.
///
/// The cursor lives in the model rather than in the focus engine because the
/// stage's single focusable node (``PlaybackKeyLayer``) swallows every arrow
/// press — the guide grid's cell cursor exists for the same reason. Since the
/// cursor starts on Multiview, OK right after opening the bar still enters
/// multiview, which is what the key map has always documented.
extension PlaybackKeyPolicy {
    static func withinQuickBar(_ key: PlaybackKey) -> PlaybackCommand? {
        switch key {
        case .ok: return .activateQuickBar
        case .left: return .moveQuickBarFocus(-1)
        case .right: return .moveQuickBarFocus(1)
        default: return dismissalOnly(key, .dismiss)
        }
    }
}
