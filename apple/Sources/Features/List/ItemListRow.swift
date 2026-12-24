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

    var body: some View {
        ItemRow(
            title: item.displayTitle, domain: item.domain ?? "", url: item.url, storedFaviconURL: item.faviconUrl,
            starred: item.starred && showsStar && !Theme.isPhone, read: item.read,
            cardCount: Theme.isPhone ? 0 : cardCount,
            // One line on both: the title alone, no domain under it.
            density: Theme.isPhone ? .single : .compact, selected: selected, snippet: snippet,
            snippetSource: snippetSource, highlight: highlight, hidesTrailing: hidesTrailing,
            sticky: item.sticky)
    }
}

extension View {
    /// The context menu with the long-press preview, on rows.
    func itemContextMenu(model: AppModel, item: Item) -> some View {
        modifier(ItemContextMenu(model: model, item: item))
    }
}

private struct ItemContextMenu: ViewModifier {
    let model: AppModel
    let item: Item
    /// The row's own: an item can be listed twice, and only the row that was clicked asks.
    @State private var isConfirmingDelete = false

    func body(content: Content) -> some View {
        content
            .contextMenu {
                ItemMenuContent(model: model, item: item) {
                    if Theme.isPhone { model.delete(item.id) } else { isConfirmingDelete = true }
                }
            } preview: {
                ItemPreview(item: item, cardCount: model.cardCount(for: item.id))
            }
            #if os(macOS)
                // The row in question, which is often not the selected one.
                .background(isConfirmingDelete ? Theme.destructive.opacity(0.12) : .clear, in: Theme.controlShape)
                .confirmsDelete(of: item, model: model, isPresented: $isConfirmingDelete, arrowEdge: .trailing)
            #endif
    }
}
