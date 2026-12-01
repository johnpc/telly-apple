import Foundation

/// The quick-bar's key map, split from ``PlaybackKeyPolicy`` to keep the core
/// within budget: LEFT/RIGHT walk the focused slot (the model starts it on
/// Multiview, so a bare OK right after opening still enters multiview as
/// documented), OK runs the focused slot, BACK dismisses; other keys are inert.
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
