import SwiftUI

/// The detail pane's "last refresh" line under Update Now: when and how many
/// channels the last refresh landed, or the typed cause it failed with — so a
/// user can see "HTTP 403 (access denied)" without re-running the update.
struct PlaylistHealthRowView: View {
    let outcome: PlaylistRefreshOutcome

    var body: some View {
        switch outcome {
        case .never:
            EmptyView()
        case let .updated(channels, atMs):
            LabeledContent("Last refresh", value: "\(channels) entries, \(Self.when(atMs))")
        case let .failed(failure, atMs):
            VStack(alignment: .leading, spacing: 4) {
                Text("Last refresh failed \(Self.when(atMs))").font(.footnote).foregroundStyle(.secondary)
                Text(failure.message).font(.footnote).foregroundStyle(.red)
            }
            .accessibilityIdentifier("playlist.lastFailure")
        }
    }

    private static func when(_ ms: Int64) -> String {
        Date(timeIntervalSince1970: TimeInterval(ms) / 1_000)
            .formatted(.relative(presentation: .named))
    }
}
