import DesignKit
import Features
import SwiftUI

/// The Settings window (⌘,): a sidebar of sections and the chosen section
/// beside it, like System Settings. The pages come from `Features/Settings`.
struct SettingsWindow: View {
    @Bindable var model: AppModel

    /// The list's selection is optional; Settings always shows a section.
    private var selection: Binding<SettingsTab?> {
        Binding(get: { model.settingsTab }, set: { if let tab = $0 { model.settingsTab = tab } })
    }

    var body: some View {
        NavigationSplitView {
            List(SettingsTab.allCases, id: \.self, selection: selection) { tab in
                Label(tab.title, systemImage: tab.systemImage)
            }
            .navigationSplitViewColumnWidth(190)
            .toolbar(removing: .sidebarToggle)
        } detail: {
            page(model.settingsTab)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                .background(Theme.background)
                .navigationTitle(model.settingsTab.title)
                // One surface from the title down, whichever page scrolls under it.
                .toolbarBackgroundVisibility(.hidden, for: .windowToolbar)
        }
        .frame(width: 780, height: 560)
        .preferredColorScheme(model.preferredColorScheme)
    }

    @ViewBuilder
    private func page(_ tab: SettingsTab) -> some View {
        switch tab {
        case .general: ScrollView { GeneralSettings(model: model) }
        case .shortcuts: ShortcutsSettings()
        case .connections: ScrollView { ConnectionsSettings(model: model) }
        case .account: ScrollView { AccountSettings(model: model) }
        }
    }
}
