import DesignKit
import Foundation
import ReadingCore
import SwiftUI

extension AppModel {
    func item(_ id: String) -> Item? { library?.item(id) }

    public func toggleStar(_ id: String) { toggle(.starred, of: [id]) }
    public func toggleRead(_ id: String) { toggle(.read, of: [id]) }
    public func toggleHidden(_ id: String) { toggle(.hiddenFromReview, of: [id]) }

    public func rename(_ id: String, to title: String) {
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let item = item(id), trimmed != item.title else { return }
        library?.update(id, ItemPatch(title: trimmed))
    }

    /// Saves what was typed as the item's link; empty removes it. False when
    /// the text is not a link, so the field can stay open.
    @discardableResult
    public func setLink(_ id: String, to text: String) -> Bool {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        let url: String
        if trimmed.isEmpty {
            url = ""
        } else if let link = LinkText.url(from: trimmed) {
            url = link.absoluteString
        } else {
            return false
        }
        guard let item = item(id), url != item.url else { return true }
        library?.update(id, ItemPatch(url: url))
        return true
    }

    /// Opens the item with its link field ready, from a menu or a shortcut.
    public func editLink(_ id: String) {
        editingLinkId = id
        // Already on screen, in a review: stay in it.
        if isInReviewNotes, currentItem?.id == id { return }
        navigate(to: .item(id))
    }

    public func openLink(_ item: Item) {
        guard let url = URL(string: item.url), !item.url.isEmpty else { return }
        #if os(macOS)
            // Already open in a browser: that tab, rather than a second copy of the page.
            if let tab = openTab(for: item) { return goToTab(tab, else: url) }
        #endif
        // Straight out to the system: on iPhone the app that claims the link
        // (YouTube's for a video), else the default browser.
        Platform.open(url)
    }

    /// A row came into view: its preview is fetched ahead while previews are open.
    func rowAppeared(_ item: Item) {
        if isLinkPreviewOpen { pageSnapshots.prefetch(item.url) }
    }

    public func copyLink(_ item: Item) {
        guard !item.url.isEmpty else { return }
        Platform.copy(item.url)
        #if os(iOS)
            Notifier.shared.notify(NotifyOptions(title: "Link copied", duration: 2))
        #endif
    }

    /// The Claude app first; the browser when nothing takes the app's url.
    public func chatWithClaude(_ item: Item) {
        Platform.open(ChatWithClaude.url(for: item)) { opened in
            if !opened { Platform.open(ChatWithClaude.webURL(for: item)) }
        }
    }

    /// Creates an item from a link and opens it.
    @discardableResult
    public func createItem(url: String, notes: String? = nil) -> String? {
        guard let library else { return nil }
        let trimmedNotes = notes?.trimmingCharacters(in: .whitespacesAndNewlines)
        let id = library.createItem(
            url: LinkText.url(from: url)?.absoluteString ?? url,
            notes: trimmedNotes?.isEmpty == false ? trimmedNotes : nil)
        Haptics.saved()
        Sounds.shared.itemCreated()
        navigate(to: .item(id))
        return id
    }

    public func delete(_ id: String) { delete([id]) }

    /// Deletes at once; asking first is up to the caller. Undo is ⌘Z on the
    /// Mac and a notice's button on iPhone.
    public func delete(_ ids: [String]) {
        guard let library else { return }
        let deleted = library.snapshot(of: ids)
        guard !deleted.isEmpty else { return }
        library.delete(ids)
        Haptics.destructive()
        Sounds.shared.itemDeleted()
        #if os(macOS)
            for model in core.windows.models where model !== self { model.leaveDeleted(ids) }
        #endif
        leaveDeleted(ids)
        #if os(macOS)
            undoable(Self.deleteName(deleted)) { $0.restore(deleted) }
        #else
            Notifier.shared.notify(
                NotifyOptions(
                    title: deleted.count > 1
                        ? "Deleted \(deleted.count) items" : "Deleted \(deleted[0].item.displayTitle)",
                    actions: [
                        NotifyAction(label: "Undo", primary: true) { [weak self] in self?.restore(deleted) }
                    ], duration: 6))
        #endif
    }

    private func leaveDeleted(_ ids: [String]) {
        for id in ids { review?.drop(itemId: id) }
        settleDestination()
    }

    private static func deleteName(_ deleted: [Library.Deleted]) -> String {
        deleted.count > 1
            ? "Delete \(deleted.count) Items" : deleted.first?.item.isList == true ? "Delete List" : "Delete Item"
    }

    /// Puts deleted items back, and opens it if it was one; on the Mac, ⌘⇧Z deletes them again.
    func restore(_ deleted: [Library.Deleted]) {
        library?.restore(deleted)
        if deleted.count == 1, let item = deleted.first?.item { navigate(to: .item(item.id)) }
        undoable(Self.deleteName(deleted)) { $0.delete(deleted.map(\.item.id)) }
    }

    /// Starts a review. A queue with nothing in it still opens, on the
    /// "nothing due" summary.
    public func startReview(scope: ReviewQueue.Scope, cram: Bool = false) {
        guard let library else { return }
        #if os(macOS)
            if scope == .due, core.windows.showDueReview(besides: self) { return }
        #endif
        review?.finish()
        let queue = ReviewQueue(
            scope: scope, cards: library.cards, items: library.itemsAndLists, cram: cram, now: Date())
        let model = ReviewModel(queue: queue, library: library)
        #if os(macOS)
            model.onRated = { [weak core, weak model] cardId in
                if let model { core?.windows.cardRated(cardId, in: model) }
            }
        #endif
        review = model
        Sounds.shared.stackStarted()
        navigate(to: .review)
    }

    /// The Mac asks before leaving cards behind (`MacReviewBar`); a finished run just closes.
    func askToEndReview() {
        if Theme.isPhone || review?.isFinished != false {
            endReview()
        } else {
            review?.isConfirmingEnd = true
        }
    }

    public func endReview() {
        review?.finish()
        review = nil
        settleDestination()
        if destination == .review || destination == .none { destination = mostRecentDestination }
    }

    func startDebugReview(revealed: Bool) {
        guard let library else { return }
        #if DEBUG
            // `review:autoplay` crams the item with the most cards, so the run leaves schedules alone.
            // `review:longest` crams the item holding the longest card and opens on it, revealed.
            if route.argument == "longest",
                let card = library.cards.filter({ $0.itemId != nil }).max(by: {
                    $0.front.count + $0.back.count < $1.front.count + $1.back.count
                }), let itemId = card.itemId
            {
                startReview(scope: .item(itemId), cram: true)
                review?.moveToFront(card.id)
                review?.reveal()
                return
            }
            // `review:list` goes through the list with the most cards.
            if route.argument == "list",
                let list = library.lists.max(by: { cardCount(shownFor: $0) < cardCount(shownFor: $1) })
            {
                reviewCards(of: list)
                return
            }
            if route.argument == "autoplay" {
                let counts = Dictionary(grouping: library.cards.compactMap(\.itemId), by: { $0 }).mapValues(\.count)
                if let itemId = counts.max(by: { $0.value < $1.value })?.key {
                    startReview(scope: .item(itemId), cram: true)
                    return
                }
            }
        #endif
        let due = ReviewQueue(scope: .due, cards: library.cards, items: library.itemsAndLists, now: Date())
        if due.cards.isEmpty, let itemId = library.cards.compactMap(\.itemId).first {
            startReview(scope: .item(itemId), cram: true)
        } else {
            startReview(scope: .due)
        }
        if revealed { review?.reveal() }
        #if DEBUG
            // `review:notes` opens the card's notes (`review:edit` to change it);
            // `review:summary` jumps to the end screen.
            switch route.argument {
            case "notes", "edit", "return": Task { await openDebugNotes() }
            case "end":
                Task {
                    // The title bar is in place first, as it is for a person.
                    try? await Task.sleep(for: .milliseconds(600))
                    askToEndReview()
                }
            case "summary": review?.debugFinish()
            default: break
            }
        #endif
    }
}
