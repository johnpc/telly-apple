import SwiftUI

/// The "Test playlist" result screen (presented as a sheet): runs the probe on
/// appear, shows the key rows (result, status, content type, bytes, elapsed,
/// channels, groups) and the full plain-text report with its copy / share
/// affordances (``DiagnosticsReportView``). Pure presentation over
/// ``PlaylistDiagnosticsModel`` — every decision lives in the model / report.
struct PlaylistDiagnosticsScreen: View {
    @State var model: PlaylistDiagnosticsModel
    let url: String
    @Environment(\.dismiss) private var dismiss

    init(model: PlaylistDiagnosticsModel, url: String) {
        _model = State(initialValue: model)
        self.url = url
    }

    var body: some View {
        NavigationStack {
            Form {
                if let result = model.result {
                    Section("Result") {
                        ForEach(result.rows) { row in
                            LabeledContent(row.label, value: row.value)
                                .accessibilityElement(children: .combine)
                                .accessibilityIdentifier("diagnostics.\(row.key)")
                        }
                    }
                    DiagnosticsReportView(report: model.report)
                } else {
                    Section { ProgressView("Testing playlist…") }
                }
            }
            .navigationTitle("Test Playlist")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Done") { dismiss() } }
            }
            .task { await model.run(url) }
        }
    }
}
