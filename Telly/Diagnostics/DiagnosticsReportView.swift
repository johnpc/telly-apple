import SwiftUI

/// The report section of the test sheet. iPhone/iPad copy it to the pasteboard
/// and offer the share sheet; Apple TV has no clipboard, so the report is
/// rendered on screen in a scrollable monospaced block to read or photograph.
struct DiagnosticsReportView: View {
    let report: String
    @State private var copied = false

    var body: some View {
        Section {
            #if os(tvOS)
            ScrollView {
                Text(report).font(.caption.monospaced()).frame(maxWidth: .infinity, alignment: .leading)
            }
            .frame(maxHeight: 420)
            .focusable()
            #else
            Button(copied ? "Copied" : "Copy Diagnostics Report") {
                UIPasteboard.general.string = report
                copied = true
            }
            .accessibilityIdentifier("diagnostics.copy")
            ShareLink(item: report, subject: Text("Telly diagnostics report")) {
                Label("Share Report", systemImage: "square.and.arrow.up")
            }
            Text(report).font(.caption.monospaced()).textSelection(.enabled)
            #endif
        } header: {
            Text("Diagnostics Report")
        } footer: {
            Text("Credentials in URLs are redacted.")
        }
        .accessibilityIdentifier("diagnostics.report")
    }
}
