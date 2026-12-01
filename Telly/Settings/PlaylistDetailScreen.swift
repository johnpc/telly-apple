import SwiftUI

/// One playlist's detail pane: change its source URL, pick an auto-refresh
/// interval / update-on-start, refresh it now (with its last outcome), test it
/// (``PlaylistDiagnosticsScreen``), reach its EPG-sources and Manage-groups
/// panes, and delete it. Pure presentation — every action is a
/// ``PlaylistsSettingsModel`` call; the keyed settings bind through get/set bindings.
struct PlaylistDetailScreen: View {
    @Bindable var model: PlaylistsSettingsModel
    let url: String
    @State private var draftUrl = ""
    @State private var urlInvalid = false
    @State private var confirmingDelete = false
    @State private var testing = false
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        Form {
            Section("Source URL") {
                TextField("https://…", text: $draftUrl)
                    .textContentType(.URL)
                    .onChange(of: draftUrl) { urlInvalid = false }
                Button("Change URL") {
                    if model.changeUrl(old: url, new: draftUrl.trimmed) { dismiss() } else { urlInvalid = true }
                }
                .disabled(draftUrl.trimmed == url || draftUrl.trimmed.isEmpty)
                if urlInvalid {
                    Text("Enter a valid, unused http(s) URL").font(.footnote).foregroundStyle(.red)
                }
            }
            PlaylistAutoUpdateSectionView(model: model, url: url)
            Section {
                UpdateActionButton(title: "Update Now") { await model.updateNow(url) }
                PlaylistHealthRowView(outcome: model.health(for: url).playlist)
                Button("Test Playlist") { testing = true }
                    .accessibilityIdentifier("playlist.test")
                NavigationLink("EPG Sources") { EpgSourcesScreen(model: model, url: url) }
                NavigationLink("Manage Groups") { PlaylistGroupsScreen(model: model, url: url) }
            }
            Section {
                Button("Delete Playlist", role: .destructive) { confirmingDelete = true }
            }
        }
        .navigationTitle("Playlist")
        .onAppear { draftUrl = url }
        .sheet(isPresented: $testing) {
            PlaylistDiagnosticsScreen(model: model.makeDiagnosticsModel(), url: url)
        }
        .confirmationDialog("Delete this playlist?", isPresented: $confirmingDelete,
                            titleVisibility: .visible) {
            Button("Delete Playlist", role: .destructive) { model.delete(url); dismiss() }
            Button("Cancel", role: .cancel) {}
        }
    }
}
