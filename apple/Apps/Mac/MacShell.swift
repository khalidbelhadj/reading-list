import DesignKit
import Features
import SwiftUI

/// The Mac window: the sidebar and the main area, and the command palette
/// floating over both. While the sidebar is open its title bar holds the
/// toggle, back and forward and search; closed, the toggle and history
/// move to the main area's bar.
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
                // Real toolbar items, not views drawn over the title bar: there the
                // title bar takes the click as the start of a window drag.
                .toolbar {
                    // Automatic keeps them in the sidebar's part of the bar; navigation would move them to the page's.
                    ToolbarItemGroup {
                        sidebarToggle
                        backButton
                        forwardButton
                    }
                    .sharedBackgroundVisibility(.hidden)
                    ToolbarSpacer(.flexible)
                    ToolbarItem {
                        barButton(.search, "Search notes and cards", enabled: true) {
                            model.palette = PaletteRequest(mode: .search)
                        }
                    }
                    .sharedBackgroundVisibility(.hidden)
                }
                .navigationSplitViewColumnWidth(min: 250, ideal: 280, max: 400)
        } detail: {
            DetailView(model: model)
                // The system's title bar: plain at rest, glass with a dividing line once content scrolls under it.
                .toolbar {
                    if !model.isSidebarVisible {
                        ToolbarItemGroup(placement: .navigation) {
                            sidebarToggle
                            backButton
                            forwardButton
                        }
                        .sharedBackgroundVisibility(.hidden)
                    }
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

    private var sidebarToggle: some View {
        barButton(.layoutSidebar, "Toggle sidebar", enabled: true) {
            withAnimation(.smooth(duration: 0.25)) { model.isSidebarVisible.toggle() }
        }
    }

    private var backButton: some View {
        barButton(.chevronLeft, "Back", enabled: model.canGoBack) { model.goBack() }
    }

    private var forwardButton: some View {
        barButton(.chevronRight, "Forward", enabled: model.canGoForward) { model.goForward() }
    }

    private func barButton(_ icon: TablerIcon, _ label: String, enabled: Bool, action: @escaping () -> Void)
        -> some View
    {
        Button(action: action) { Icon(icon) }
            // Ghost: the glyph darkens and a soft fill shows on hover.
            .buttonStyle(.kit(.ghost, .iconMd))
            .disabled(!enabled)
            .accessibilityLabel(label)
            .tooltip(label)
    }
}
