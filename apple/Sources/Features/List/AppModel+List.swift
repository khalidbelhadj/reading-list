import DesignKit
import Foundation
import ReadingCore

/// A search hit with the item it belongs to.
struct SearchHit: Identifiable {
    let id: String
    let item: Item
    let snippet: String?
    let isCard: Bool
    /// The words to highlight: the query, with its typos corrected if it had any.
    let matchedQuery: String
    /// Set when another hit has the same title, to tell them apart.
    var domain: String?

    /// The one quiet line under the title: the domain when titles collide,
    /// then the matching text.
    var detail: String? {
        switch (domain, snippet) {
        case (let domain?, let snippet?): "\(domain): \(snippet)"
        case (let domain?, nil): domain
        case (nil, let snippet): snippet
        }
    }
}

extension AppModel {
    func listOptions(in place: ListPlace) -> ReadingCore.Settings.ListOptions {
        let options = (library?.settings ?? ReadingCore.Settings())[keyPath: place.settings]
        #if DEBUG
            // Shoots the lists without changing the setting.
            if route.name == "list-drag", place == (route.argument == "page" ? .page : .sidebar) {
                var listed = options
                listed.groupBy = .list
                return listed
            }
        #endif
        return options
    }

    /// The items a place shows, in its order. "Show read items" applies to Starred too.
    func recentItems(in place: ListPlace) -> [Item] {
        guard let library else { return [] }
        let options = listOptions(in: place)
        return library.items
            .filter { options.showRead || !$0.read }
            .sorted {
                ItemSort.compare($0, $1, key: options.sortBy.key, descending: options.sortBy.descending)
            }
    }

    /// What an item's row says under its title, unless Settings hides stickies.
    func sticky(of item: Item) -> String? {
        library?.settings.showStickies == false ? nil : item.sticky
    }

    /// What is starred: lists first, in their order, then items.
    func starredItems(in place: ListPlace) -> [Item] {
        (library?.lists.filter(\.starred) ?? []) + recentItems(in: place).filter(\.starred)
    }

    /// The sidebar's All items count: every item, read ones included.
    var allItemsCount: Int? {
        guard let count = library?.items.count, count > 0 else { return nil }
        return count
    }

    var dueCount: Int {
        guard let library else { return 0 }
        return ReviewQueue.dueCount(cards: library.cards, items: library.itemsAndLists, now: Date())
    }

    /// Titles, links, notes and card text, best match first, each with the
    /// line that matched when it adds something to the title.
    func hits(for query: String) -> [SearchHit] {
        guard let library, !query.trimmingCharacters(in: .whitespaces).isEmpty else { return [] }
        let byId = Dictionary(library.itemsAndLists.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        let hits: [SearchHit] = library.search(query).compactMap { result in
            guard let itemId = result.itemId, let item = byId[itemId] else { return nil }
            let snippet = result.snippet
                .replacingOccurrences(of: #"[*`]{1,3}"#, with: "", options: .regularExpression)
                .trimmingCharacters(in: .whitespacesAndNewlines)
            let isCard = result.cardId != nil
            let bare = snippet.trimmingCharacters(in: CharacterSet(charactersIn: "…. "))
            let useSnippet = !bare.isEmpty && (isCard || !item.title.localizedCaseInsensitiveContains(bare))
            return SearchHit(
                id: result.id, item: item, snippet: useSnippet ? snippet : nil, isCard: isCard,
                matchedQuery: result.matchedQuery)
        }
        let titleCounts = Dictionary(
            hits.map { ($0.item.displayTitle.lowercased(), 1) }, uniquingKeysWith: +)
        return hits.map { hit in
            var hit = hit
            if titleCounts[hit.item.displayTitle.lowercased(), default: 0] > 1 { hit.domain = hit.item.domain }
            return hit
        }
    }

    /// A link pasted into the list becomes an item at once.
    func createFromPasteboard(_ text: String) -> Bool {
        guard let url = LinkText.url(from: text) else { return false }
        createItem(url: url.absoluteString)
        return true
    }
}
