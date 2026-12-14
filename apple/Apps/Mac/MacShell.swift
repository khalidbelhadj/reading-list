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
            SidebarView(model: model)
                .toolbar(removing: .sidebarToggle)
                .navigationSplitViewColumnWidth(min: 220, ideal: 270, max: 400)
        } detail: {
            DetailView(model: model)
                // The toolbar is the page colour: no band, only the hairline DetailView draws once content scrolls.
                .toolbarBackgroundVisibility(.hidden, for: .windowToolbar)
                .toolbar {
                    ToolbarItemGroup(placement: .navigation) {
                        historyButton(.layoutSidebar, "Toggle sidebar", enabled: true) {
                            model.isSidebarVisible.toggle()
                        }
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
            }
            if model.isCapturing { CaptureOverlay(model: model) }
        }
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
