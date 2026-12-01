import SwiftUI

/// The "General" settings group: the 24-hour clock toggle and the app-wide
/// `User-Agent` sent to providers (blank = the TiviMate-shaped default). Pure
/// presentation over the shared ``SettingsStore``; persistence lives in the store.
struct SettingsGeneralSectionView: View {
    @Bindable var settings: SettingsStore

    var body: some View {
        Section {
            Toggle("24-Hour Clock", isOn: $settings.use24hClock)
            TextField("User Agent", text: $settings.userAgent, prompt: Text(UserAgentSetting.defaultValue))
                .autocorrectionDisabled()
        } header: {
            Text("General")
        } footer: {
            Text("Sent with playlist, guide and stream requests; some providers reject unknown players.")
        }
    }
}
