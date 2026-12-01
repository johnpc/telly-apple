import SwiftUI

/// The detail pane's "Auto Update" group: refresh interval, update-on-start and
/// the per-playlist User-Agent override (blank = the global setting). Split out
/// of ``PlaylistDetailScreen`` so that file stays within budget; every control
/// binds through the model's keyed get/set pairs.
struct PlaylistAutoUpdateSectionView: View {
    @Bindable var model: PlaylistsSettingsModel
    let url: String

    var body: some View {
        Section {
            Picker("Refresh Every", selection: intervalBinding) {
                ForEach(PlaylistSettingsKeys.PLAYLIST_INTERVAL_CHOICES, id: \.self) { hours in
                    Text(hours == 0 ? "Never" : "\(hours) h").tag(hours)
                }
            }
            Toggle("Update On App Start", isOn: onStartBinding)
            TextField("User Agent", text: userAgentBinding, prompt: Text("Default"))
                .autocorrectionDisabled()
        } header: {
            Text("Auto Update")
        } footer: {
            Text("A blank User Agent uses the app-wide one from Settings › General.")
        }
    }

    private var intervalBinding: Binding<Int> {
        Binding(get: { model.interval(for: url) }, set: { model.setInterval(for: url, $0) })
    }

    private var onStartBinding: Binding<Bool> {
        Binding(get: { model.onStart(for: url) }, set: { model.setOnStart(for: url, $0) })
    }

    private var userAgentBinding: Binding<String> {
        Binding(get: { model.userAgentOverride(for: url) }, set: { model.setUserAgentOverride(for: url, $0) })
    }
}
