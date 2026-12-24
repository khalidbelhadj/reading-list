import DesignKit
import ReadingCore
import SwiftUI

/// A list's header over its items, in the sidebar, the iPhone's panel and
/// All items: opens the list, folds the group, has the list's menu, and on
/// the Mac is what a drag picks up and drops on.
struct ListGroupHeader: View {
    let model: AppModel
    let list: Item
    let count: Int
    let expanded: Binding<Bool>
    /// The keyboard's cursor is here (All items); the sidebar marks the open page.
    var selected = false
    let open: () -> Void
    #if os(macOS)
        @State private var drop: ListDrop?
    #endif

    var body: some View {
        ListHeaderRow(
            title: list.displayTitle, color: list.dot ?? Theme.mutedForeground, count: count, expanded: expanded,
            selected: selected, isTargeted: isTargeted, action: open
        )
        .contextMenu { ListMenuContent(model: model, list: list) }
        .dragsToWindow(.item(list.id), title: list.displayTitle, model: model)
        #if os(macOS)
            .listDrop(model: model, listId: list.id, drop: $drop)
        #endif
        .accessibilityIdentifier("list-header")
    }

    private var isTargeted: Bool {
        #if os(macOS)
            drop == .add
        #else
            false
        #endif
    }
}
