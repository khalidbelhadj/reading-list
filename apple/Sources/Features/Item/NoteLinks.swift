import DesignKit
import NoteEditor
import ReadingCore
import SwiftUI

/// Links between items: what the notes offer, show and open.
extension AppModel {
    /// More than fit in the menu at the caret, few enough to scroll through.
    private static let linkRowLimit = 12

    /// For the notes of `itemId`, which are not offered a link to themselves.
    func noteLinks(from itemId: String) -> NoteItemLinks {
        NoteItemLinks(
            find: { [weak self] query in
                let others = (self?.library?.itemsAndLists ?? []).filter { $0.id != itemId }
                let rows = PaletteResults.itemSections(others, query: query).flatMap(\.rows)
                return Array(rows.prefix(Self.linkRowLimit))
            },
            create: { [weak self] title in self?.library?.createItem(url: "", title: title) },
            target: { [weak self] id in
                self?.library?.item(id).map {
                    ItemLinkTarget(
                        title: $0.displayTitle,
                        faviconURLs: $0.isList ? [] : faviconURLs(stored: $0.faviconUrl, url: $0.url), dot: $0.dot)
                }
            },
            open: { [weak self] id in self?.followLink(to: id) })
    }

    /// Opens the item a link goes to: in this window, or with ⌘ held in a new one.
    func followLink(to id: String) {
        guard library?.item(id) != nil else {
            // Deleted, or made on another device and not here yet.
            Notifier.shared.notify(NotifyOptions(title: "That item is not in your reading list"))
            return
        }
        let trail = linkTrail
        let before = destination
        follow(.item(id))
        // navigate(to:) forgets the trail; following a link adds to it.
        if destination != before { linkTrail = trail.union([id]) }
    }

    /// iPhone: the item on screen was reached through a link, so there is a way back beside the
    /// panel's button. Everywhere else the panel is the way around.
    public var showsLinkBack: Bool {
        guard case .item(let id) = destination else { return false }
        return linkTrail.contains(id) && !backStack.isEmpty
    }
}
