import SwiftUI

/// The playlist-URL entry step: an http(s) field plus Next, showing either the
/// invalid-URL line or the typed load-failure message from the model (what
/// actually failed — HTTP status, DNS, TLS, ATS, a stall, not-an-M3U…).
struct WizardUrlStepView: View {
    let model: AddPlaylistModel

    private var url: Binding<String> {
        Binding(get: { model.state.url }, set: { model.setUrl($0) })
    }

    var body: some View {
        Form {
            Section {
                UrlFieldView(placeholder: "http://example.com/playlist.m3u", text: url,
                             showInvalid: model.state.error == .invalidURL)
                if let failure = model.state.error?.loadFailure {
                    Text("Couldn’t load the playlist: \(failure.message)")
                        .font(.footnote)
                        .foregroundStyle(.red)
                        .accessibilityIdentifier("wizard.loadFailure")
                }
            } header: {
                Text("Enter your M3U playlist URL")
            }
            Button("Next") { Task { await model.submitUrl() } }
                .disabled(model.state.url.trimmed.isEmpty)
        }
    }
}
