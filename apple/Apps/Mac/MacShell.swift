import DesignKit
import Features
import SwiftUI

/// The Mac window: the sidebar and the main area, and the command palette
/// floating over both. The sidebar's toggle, back, forward and search sit in
/// the title bar, and stay there when the sidebar closes.
struct MacShell: View {
    @Bindable var model: AppModel
    @Environment(\.openSettings) private var openSettings
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.openWindow) private var openWindow
    /// Where the sidebar ends, for the resize edge laid over the split view.
    @State private var sidebarWidth: CGFloat = 0
    private static let sidebarWidths: ClosedRange<CGFloat> = 250...400

    private var columns: Binding<NavigationSplitViewVisibility> {
        Binding(
            get: { model.isSidebarVisible ? .all : .detailOnly },
            set: { model.isSidebarVisible = $0 != .detailOnly })
    }

    var body: some View {
        NavigationSplitView(columnVisibility: columns) {
            SidebarView(model: model)
                .background { Theme.sidebarSolid.opacity(model.transparency.sidebarSolidity).ignoresSafeArea() }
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
                .onGeometryChange(for: CGFloat.self) {
                    $0.size.width
                } action: {
                    sidebarWidth = $0
                }
                // Last on purpose: with another modifier outside it SwiftUI drops the limits (its own
                // minimum is 140), and the divider could squash the sidebar.
                .navigationSplitViewColumnWidth(
                    min: Self.sidebarWidths.lowerBound, ideal: 280, max: Self.sidebarWidths.upperBound
                )
        } detail: {
            DetailView(model: model)
                // The system's title bar: plain at rest, glass with a dividing line once content scrolls under it.
                // The sidebar's toggle, back, forward and search stay in the bar when it closes,
                // so the page adds none of its own.
                .toolbar {
                    // Holds the menu at the far edge in a window that opened without its sidebar.
                    ToolbarSpacer(.flexible, placement: .primaryAction)
                    ToolbarItem(placement: .primaryAction) { if !model.isReviewing { ItemMenu(model: model) } }
                        .sharedBackgroundVisibility(.hidden)
                }
        }
        .navigationTitle("")
        .toolbar(removing: .sidebarToggle)
        // What the sidebar's glass has behind it; the pages stop at its edge (pageBackground).
        .background {
            Theme.background.opacity(reduceTransparency ? 1 : model.transparency.sidebarPage).ignoresSafeArea()
        }
        // Over the split view, not inside a column: see SidebarResizeEdge.
        .overlay(alignment: .topLeading) {
            if model.isSidebarVisible, sidebarWidth > 0 {
                // Mostly over the sidebar: on a note, the page's text sets its own pointer.
                SidebarResizeEdge(widths: Self.sidebarWidths)
                    .frame(width: 8)
                    .frame(maxHeight: .infinity)
                    .offset(x: sidebarWidth - 6)
                    .ignoresSafeArea()
            }
        }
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
        .onAppear { model.attach { [openWindow] in openWindow(id: "page", value: $0) } }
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
