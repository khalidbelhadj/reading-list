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
    /// The Mac's density (the iPhone's rows are always `single`).
    var density: ItemRowDensity = .compact
    var snippetSource: String?
    var highlight: String?

    var body: some View {
        ItemRow(
            title: item.displayTitle, domain: item.domain ?? "", url: item.url, storedFaviconURL: item.faviconUrl,
            starred: item.starred && showsStar && !Theme.isPhone, read: item.read,
            cardCount: Theme.isPhone ? 0 : cardCount,
            density: Theme.isPhone ? .single : density, selected: selected, snippet: snippet,
            snippetSource: snippetSource, highlight: highlight)
    }
}

extension View {
    /// The context menu with the long-press preview, on rows.
    func itemContextMenu(model: AppModel, item: Item) -> some View {
        contextMenu {
            ItemMenuContent(model: model, item: item, confirmsDelete: false)
        } preview: {
            ItemPreview(item: item, cardCount: model.cardCount(for: item.id))
        }
    }
}
