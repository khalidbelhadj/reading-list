import DesignKit
import Features
import SwiftUI

/// The Mac window: the sidebar and the main area, with back and forward and
/// the item menu in the toolbar, and the command palette floating over both.
struct MacShell: View {
    @Bindable var model: AppModel
    @Environment(\.openSettings) private var openSettings

    private var columns: Binding<NavigationSplitViewVisibility> {
        Binding(
            get: { model.isSidebarVisible ? .all : .detailOnly },
            set: { model.isSidebarVisible = $0 != .detailOnly })
    }

    var body: some View {
        NavigationSplitView(columnVisibility: columns) {
            // The sidebar toggle sits right beside the traffic lights: in the
            // sidebar's bar while it is open, first in the main bar when it is not.
            SidebarView(model: model)
                .toolbar(removing: .sidebarToggle)
                .overlay(alignment: .topLeading) {
                    sidebarToggle
                        .frame(width: 28, height: Self.titleBarHeight)
                        .padding(.leading, Self.trafficLightsWidth)
                        .ignoresSafeArea(.container, edges: .top)
                }
                .navigationSplitViewColumnWidth(min: 220, ideal: 270, max: 400)
        } detail: {
            DetailView(model: model)
                // The toolbar is the page colour: no band, only the hairline DetailView draws once content scrolls.
                .toolbarBackgroundVisibility(.hidden, for: .windowToolbar)
                .toolbar {
                    ToolbarItemGroup(placement: .navigation) {
                        if !model.isSidebarVisible { sidebarToggle }
                        historyButton(.chevronLeft, "Back", enabled: model.canGoBack) { model.goBack() }
                        historyButton(.chevronRight, "Forward", enabled: model.canGoForward) { model.goForward() }
                    }
                    .sharedBackgroundVisibility(.hidden)
                    ToolbarItem(placement: .primaryAction) { ItemMenu(model: model) }
                        .sharedBackgroundVisibility(.hidden)
                }
        }
        .navigationTitle("")
        .toolbar(removing: .sidebarToggle)
        .overlay {
            if let request = model.palette {
                PaletteView(model: model, request: request).id(request)
                    .transition(.opacity)
            }
        }
        .animation(.easeOut(duration: 0.14), value: model.palette == nil)
        // ⌘P is the other way into the palette; a menu item would repeat ⌘K.
        .background {
            Button("Go to item") { model.palette = PaletteRequest(mode: .items) }
                .keyboardShortcut("p")
                .opacity(0)
                .frame(width: 0, height: 0)
                .accessibilityHidden(true)
        }
        .onChange(of: model.isShowingSettings, initial: true) {
            guard model.isShowingSettings else { return }
            model.isShowingSettings = false
            openSettings()
        }
    }

    /// The title bar's height and where the traffic lights end, so the
    /// sidebar toggle sits on their line just after them.
    private static let titleBarHeight: CGFloat = 52
    private static let trafficLightsWidth: CGFloat = 84

    private var sidebarToggle: some View {
        historyButton(.layoutSidebar, "Toggle sidebar", enabled: true) {
            withAnimation(.smooth(duration: 0.25)) { model.isSidebarVisible.toggle() }
        }
    }

    private func historyButton(_ icon: TablerIcon, _ label: String, enabled: Bool, action: @escaping () -> Void)
        -> some View
    {
        Button(action: action) { Icon(icon) }
            .buttonStyle(.plain)
            .foregroundStyle(enabled ? Theme.mutedForeground : Theme.mutedForeground.opacity(0.4))
            .disabled(!enabled)
            .accessibilityLabel(label)
            .tooltip(label)
    }
}
