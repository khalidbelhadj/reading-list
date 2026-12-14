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
            .navigationSplitViewColumnWidth(190)
            .toolbar(removing: .sidebarToggle)
        } detail: {
            page(model.settingsTab)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                .background(Theme.background)
                .navigationTitle(model.settingsTab.title)
                // The title bar takes the page colour, and the page fades out under it.
                .toolbarBackgroundVisibility(.hidden, for: .windowToolbar)
                .overlay(alignment: .top) {
                    LinearGradient(
                        stops: [
                            .init(color: Theme.background, location: 0),
                            .init(color: Theme.background, location: 0.6),
                            .init(color: Theme.background.opacity(0), location: 1),
                        ], startPoint: .top, endPoint: .bottom
                    )
                    .frame(height: Self.titleBarHeight + 20)
                    .ignoresSafeArea(.container, edges: .top)
                    .allowsHitTesting(false)
                }
        }
        .frame(width: 780, height: 560)
        .preferredColorScheme(model.preferredColorScheme)
    }

    private static let titleBarHeight: CGFloat = 52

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
