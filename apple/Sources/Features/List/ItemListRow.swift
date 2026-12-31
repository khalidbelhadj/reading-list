import DesignKit
import ReadingCore
import SwiftUI

/// An item in the panel or the sidebar. iPhone: a big favicon and the title
/// on one line with a trailing ellipsis, nothing else (a search match may
/// show one quiet line). Mac: the dense one-line row.
struct ItemListRow: View {
    let item: Item
    var selected = false
    var snippet: String?
    /// False inside the Starred section, where every row is starred.
    var showsStar = true
    var cardCount = 0
    var snippetSource: String?
    var highlight: String?
    var hidesTrailing = false
    var sticky: String?

    var body: some View {
        ItemRow(
            title: item.displayTitle, domain: item.domain ?? "", url: item.url, storedFaviconURL: item.faviconUrl,
            starred: item.starred && showsStar && !Theme.isPhone, read: item.read,
            cardCount: Theme.isPhone ? 0 : cardCount,
            // One line on both: the title alone, no domain under it.
            density: Theme.isPhone ? .single : .compact, selected: selected, snippet: snippet,
            snippetSource: snippetSource, highlight: highlight, dot: item.dot, hidesTrailing: hidesTrailing,
            sticky: sticky)
    }
}

extension View {
    /// The context menu with the long-press preview, on rows. `rowId`: a row that can be chosen with
    /// others; on one that is, the menu acts on them all.
    func itemContextMenu(
        model: AppModel, item: Item, inList: Item? = nil, rowId: String? = nil, place: ListPlace = .sidebar
    ) -> some View {
        modifier(ItemContextMenu(model: model, item: item, inList: inList, rowId: rowId, place: place))
    }
}

private struct ItemContextMenu: ViewModifier {
    let model: AppModel
    let item: Item
    let inList: Item?
    let rowId: String?
    let place: ListPlace
    /// The row's own: an item can be listed twice, and only the row that was clicked asks.
    @State private var isConfirmingDelete = false

    func body(content: Content) -> some View {
        content
            .contextMenu {
                if let ids = chosenIds {
                    SelectionMenuContent(model: model, ids: ids, inList: inList) { model.selectionDeleteRow = rowId }
                } else {
                    ItemMenuContent(model: model, item: item, inList: inList) {
                        // A list takes its note with it, so the iPhone asks about one here too.
                        if !Theme.isPhone {
                            isConfirmingDelete = true
                        } else if item.isList {
                            model.deleteRequest = item.id
                        } else {
                            model.delete(item.id)
                        }
                    }
                }
            } preview: {
                ItemPreview(item: item, cardCount: model.cardCount(for: item.id))
            }
            #if os(macOS)
                // The row in question, which is often not the selected one.
                .background(asks ? Theme.destructive.opacity(0.12) : .clear, in: Theme.controlShape)
                .confirmsDelete(of: item, model: model, isPresented: $isConfirmingDelete, arrowEdge: .trailing)
                .background {
                    if isChosen {
                        Color.clear.confirmsDelete(
                            of: model.selection.itemIds, model: model, isPresented: isConfirmingAll,
                            arrowEdge: .trailing)
                    }
                }
            #endif
    }

    private var isChosen: Bool { rowId.map { model.selection.contains($0, in: place) } ?? false }

    /// The items of all the chosen rows, when there are several and this is one.
    private var chosenIds: [String]? {
        guard isChosen else { return nil }
        let ids = model.selection.itemIds
        return ids.count > 1 ? ids : nil
    }

    #if os(macOS)
        private var asks: Bool { isConfirmingDelete || (isChosen && model.selectionDeleteRow != nil) }

        private var isConfirmingAll: Binding<Bool> {
            Binding(
                get: { model.selectionDeleteRow == rowId }, set: { if !$0 { model.selectionDeleteRow = nil } })
        }
    #endif
}
