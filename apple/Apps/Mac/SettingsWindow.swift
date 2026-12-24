import DesignKit
import Features
import SwiftUI

/// The Settings window (⌘,): a sidebar of sections and the chosen section
/// beside it, like System Settings, drawn with the app's own rows and icons.
/// The pages come from `Features/Settings`.
struct SettingsWindow: View {
    @Bindable var model: AppModel

    var body: some View {
        NavigationSplitView {
            VStack(spacing: 2) {
                ForEach(SettingsTab.allCases, id: \.self) { tab in
                    SidebarRow(icon: tab.icon, label: tab.title, active: model.settingsTab == tab) {
                        model.settingsTab = tab
                    }
                }
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 8)
            .padding(.top, 8)
            .background { Theme.sidebarSolid.opacity(model.transparency.sidebarSolidity).ignoresSafeArea() }
            .navigationSplitViewColumnWidth(190)
            .toolbar(removing: .sidebarToggle)
        } detail: {
            page(model.settingsTab)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                .background(Theme.background)
                .navigationTitle(model.settingsTab.title)
                // The title bar takes the page colour; pages blur out softly under it.
                .toolbarBackgroundVisibility(.hidden, for: .windowToolbar)
                .scrollEdgeEffectStyle(.soft, for: .top)
        }
        .frame(width: 780, height: 560)
    }

    @ViewBuilder
    private func page(_ tab: SettingsTab) -> some View {
        switch tab {
        case .general: ScrollView { GeneralSettings(model: model) }
        case .shortcuts: ShortcutsSettings(model: model)
        case .connections: ScrollView { ConnectionsSettings(model: model) }
        case .account: ScrollView { AccountSettings(model: model) }
        }
    }
}
