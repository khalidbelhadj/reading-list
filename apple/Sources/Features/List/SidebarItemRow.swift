import DesignKit
import ReadingCore
import SwiftUI

/// An item in the Mac sidebar. While the pointer is on it, Open link, Star and Mark read
/// cover the row's end; they sit over the row rather than inside its button,
/// so each is its own control.
struct SidebarItemRow: View {
    let model: AppModel
    let item: Item
    var snippet: String?
    var showsStar = true
    /// The list whose group or page the row is in.
    var list: Item?
    /// Its id where rows can be chosen: the sidebar.
    var rowId: String?
    let open: () -> Void
    @State private var hovering = false

    var body: some View {
        Button(action: open) {
            ItemListRow(
                item: item, selected: isSelected, snippet: snippet, showsStar: showsStar,
                cardCount: model.cardCount(shownFor: item), hidesTrailing: showsActions,
                sticky: model.sticky(of: item))
        }
        .buttonStyle(.plain)
        .overlay(alignment: snippet == nil ? .topTrailing : .trailing) {
            if showsActions {
                RowQuickActions(
                    starred: item.starred, read: item.read,
                    onOpen: item.url.isEmpty ? nil : { model.openLink(item) },
                    onStar: { model.toggleStar(item.id) }, onRead: { model.toggleRead(item.id) }
                )
                .padding(.trailing, 4)
                // Level with the title, not between it and a sticky.
                .frame(height: Theme.listRowHeight)
                .transition(.opacity)
            }
        }
        .onHover { hovering = $0 }
        .onAppear { model.rowAppeared(item) }
        .animation(Theme.stateMotion, value: hovering)
        .itemContextMenu(model: model, item: item, inList: list, rowId: rowId)
    }

    /// The chosen rows, else the open item's.
    private var isSelected: Bool {
        if let rowId, model.selection.isActive(in: .sidebar) { return model.selection.contains(rowId, in: .sidebar) }
        return model.destination == .item(item.id)
    }

    /// Mac only: the iPhone's panel has swipes and long-press for these.
    private var showsActions: Bool { hovering && !Theme.isPhone && !item.isList }
}
