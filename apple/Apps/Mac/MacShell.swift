import DesignKit
import Features
import SwiftUI

/// The Mac window: the sidebar and the main area, with back and forward and
/// the item menu in the toolbar.
struct MacShell: View {
    let model: AppModel

    var body: some View {
        NavigationSplitView {
            SidebarView(model: model)
                .navigationSplitViewColumnWidth(min: 220, ideal: 270, max: 400)
        } detail: {
            DetailView(model: model)
                .toolbar {
                    ToolbarItemGroup(placement: .navigation) {
                        Button {
                            model.goBack()
                        } label: {
                            Icon(.chevronLeft)
                        }
                        .disabled(!model.canGoBack)
                        .accessibilityLabel("Back")
                        Button {
                            model.goForward()
                        } label: {
                            Icon(.chevronRight)
                        }
                        .disabled(!model.canGoForward)
                        .accessibilityLabel("Forward")
                    }
                    ToolbarItem(placement: .primaryAction) { ItemMenu(model: model) }
                }
        }
        .navigationTitle("")
    }
}
