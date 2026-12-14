import DesignKit
import Features
import SwiftUI

/// The Settings window (⌘,): toolbar tabs, a fixed width, the pages from
/// `Features/Settings`.
struct SettingsWindow: View {
    @Bindable var model: AppModel

    var body: some View {
        TabView(selection: $model.settingsTab) {
            Tab(SettingsTab.general.title, systemImage: SettingsTab.general.systemImage, value: SettingsTab.general) {
                page { GeneralSettings(model: model) }
            }
            Tab(
                SettingsTab.shortcuts.title, systemImage: SettingsTab.shortcuts.systemImage,
                value: SettingsTab.shortcuts
            ) {
                page { ShortcutsSettings() }.frame(height: 540)
            }
            Tab(
                SettingsTab.connections.title, systemImage: SettingsTab.connections.systemImage,
                value: SettingsTab.connections
            ) {
                page { ConnectionsSettings(model: model) }
            }
            Tab(SettingsTab.account.title, systemImage: SettingsTab.account.systemImage, value: SettingsTab.account) {
                page { AccountSettings(model: model) }
            }
        }
        .preferredColorScheme(model.preferredColorScheme)
    }

    private func page<Content: View>(@ViewBuilder _ content: () -> Content) -> some View {
        content()
            .frame(width: 560)
            .background(Theme.background)
    }
}
