import SwiftUI

/// The fullscreen quick-bar: the Android bar's nine evenly-spaced icon+label
/// slots plus "Stream info", over the shared ``BottomOverlayBar`` scrim. Labels
/// come from the pure ``QuickBarItems`` (the four stream-derived slots read
/// `video`).
///
/// A phone taps a slot; Apple TV walks the `focused` cursor with LEFT/RIGHT and
/// activates it with OK — the stage's key layer keeps the native focus (it
/// swallows every arrow, so the engine could never reach a slot), exactly as the
/// guide grid's single focus target drives its own cell cursor. On a compact
/// iPhone the fixed slots overflow the screen, so there the row becomes a
/// leading-aligned horizontal ScrollView (every slot reachable); tvOS and
/// regular width keep the centred fixed row — a ScrollView on tvOS would break
/// D-pad focus.
struct QuickBarView: View {
    let video: VideoDetails?
    var subtitles = "Off"
    var sync = "0 ms"
    var onAction: (QuickBarAction) -> Void = { _ in }
    /// Called while the compact bar is being scrolled, so the host can keep the
    /// overlay alive instead of hiding it under the user's finger.
    var onScroll: () -> Void = {}
    /// The slot the remote's cursor is on (nil on touch, where slots are tapped).
    var focused: QuickBarAction?
    #if !os(tvOS)
    @Environment(\.horizontalSizeClass) private var sizeClass
    #endif

    var body: some View {
        BottomOverlayBar { bar }
    }

    #if os(tvOS)
    private var bar: some View { row }
    #else
    @ViewBuilder private var bar: some View {
        if sizeClass == .compact {
            ScrollView(.horizontal, showsIndicators: false) { row }
                .simultaneousGesture(DragGesture(minimumDistance: 2).onChanged { _ in onScroll() })
        } else {
            row
        }
    }
    #endif

    private var row: some View {
        HStack(alignment: .top, spacing: 12) {
            ForEach(QuickBarItems.items(video: video, sync: sync, subtitles: subtitles), id: \.action) { item in
                slot(item)
            }
        }
    }

    /// One slot. tvOS takes it out of the focus engine (`focusable(false)`): the
    /// stage's key layer owns the arrows, and `focused` draws the cursor instead.
    @ViewBuilder private func slot(_ item: QuickBarItem) -> some View {
        let button = Button { onAction(item.action) } label: {
            QuickBarSlotView(symbol: icon(for: item.action), label: item.label,
                             focused: focused == item.action)
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("quickbar.\(item.action)")
        .accessibilityLabel(item.label)
        #if os(tvOS)
        button.focusable(false)
        #else
        button
        #endif
    }

    private func icon(for action: QuickBarAction) -> String {
        Self.icons[action, default: "square"]
    }

    private static let icons: [QuickBarAction: String] = [
        .search: "magnifyingglass", .channelsList: "list.bullet",
        .recordings: "record.circle", .multiview: "rectangle.split.2x2",
        .pictureInPicture: "pip", .resolution: "4k.tv",
        .audio: "speaker.wave.2.fill", .latency: "timer",
        .subtitles: "captions.bubble", .streamInfo: "waveform.path.ecg",
    ]
}
