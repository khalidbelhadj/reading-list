import Foundation
import ReadingCore

/// A search hit with the item it belongs to.
struct SearchHit: Identifiable {
    let id: String
    let item: Item
    let snippet: String?
    let isCard: Bool
}

extension AppModel {
    private var sortedItems: [Item] {
        guard let library else { return [] }
        let sort = library.settings.sortBy
        return library.items.sorted { ItemSort.compare($0, $1, key: sort.key, descending: sort.descending) }
    }

    var starredItems: [Item] { sortedItems.filter(\.starred) }

    var recentItems: [Item] {
        let showRead = library?.settings.showRead ?? false
        return sortedItems.filter { showRead || !$0.read }
    }

    var dueCount: Int {
        guard let library else { return 0 }
        return ReviewQueue.dueCount(cards: library.cards, items: library.items, now: Date())
    }

    /// Titles, links, notes and card text, best match first, each with the
    /// line that matched when it adds something to the title.
    func hits(for query: String) -> [SearchHit] {
        guard let library, !query.trimmingCharacters(in: .whitespaces).isEmpty else { return [] }
        let byId = Dictionary(library.items.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        return library.search(query).compactMap { result in
            guard let itemId = result.itemId, let item = byId[itemId] else { return nil }
            let snippet = result.snippet.trimmingCharacters(in: .whitespacesAndNewlines)
            let isCard = result.cardId != nil
            let bare = snippet.trimmingCharacters(in: CharacterSet(charactersIn: "…. "))
            let useSnippet = !bare.isEmpty && (isCard || !item.title.localizedCaseInsensitiveContains(bare))
            return SearchHit(id: result.id, item: item, snippet: useSnippet ? snippet : nil, isCard: isCard)
        }
    }

    /// A link pasted into the list becomes an item at once.
    func createFromPasteboard(_ text: String) -> Bool {
        guard let url = LinkText.url(from: text) else { return false }
        createItem(url: url.absoluteString)
        return true
    }
}
