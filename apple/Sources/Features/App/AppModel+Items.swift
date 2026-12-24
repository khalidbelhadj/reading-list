import DesignKit
import Foundation
import ReadingCore
import SwiftUI

extension AppModel {
    func item(_ id: String) -> Item? { library?.item(id) }

    public func toggleStar(_ id: String) {
        guard let item = item(id) else { return }
        library?.toggleStar(id)
        Haptics.toggled()
        if item.starred { Sounds.shared.itemUnstarred() } else { Sounds.shared.itemStarred() }
    }

    public func toggleRead(_ id: String) {
        guard let item = item(id) else { return }
        library?.setRead(id, !item.read)
        Haptics.toggled()
    }

    public func toggleHidden(_ id: String) {
        guard let item = item(id) else { return }
        library?.setHiddenFromReview(id, !item.hiddenFromReview)
    }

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

    /// Deletes at once; asking first is up to the caller. Undo is ⌘Z on the
    /// Mac and a notice's button on iPhone.
    public func delete(_ id: String) {
        guard let library, let item = item(id) else { return }
        let cards = library.cards.filter { $0.itemId == id }
        let memberships = library.memberships(involving: id)
        library.delete(id)
        Haptics.destructive()
        Sounds.shared.itemDeleted()
        #if os(macOS)
            for model in core.windows.models where model !== self {
                model.review?.drop(itemId: id)
                model.settleDestination()
            }
        #endif
        review?.drop(itemId: id)
        settleDestination()
        #if os(macOS)
            Platform.undoManager?.registerUndo(withTarget: self) { model in
                model.restore(item, cards: cards, memberships: memberships)
            }
            Platform.undoManager?.setActionName(item.isList ? "Delete List" : "Delete Item")
        #else
            Notifier.shared.notify(
                NotifyOptions(
                    title: "Deleted \(item.displayTitle)",
                    actions: [
                        NotifyAction(label: "Undo", primary: true) { [weak self] in
                            self?.restore(item, cards: cards, memberships: memberships)
                        }
                    ], duration: 6))
        #endif
    }

    /// Puts a deleted item back and opens it; on the Mac, ⌘⇧Z deletes it again.
    func restore(_ item: Item, cards: [Card], memberships: [ListMembership]) {
        guard let library else { return }
        library.restore(item, cards: cards, memberships: memberships)
        navigate(to: .item(item.id))
        #if os(macOS)
            Platform.undoManager?.registerUndo(withTarget: self) { model in model.delete(item.id) }
            Platform.undoManager?.setActionName(item.isList ? "Delete List" : "Delete Item")
        #endif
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
            // `review:notes` opens the card's notes (`review:edit` to change it, Mac);
            // `review:summary` jumps to the end screen.
            switch route.argument {
            #if os(macOS)
                case "notes", "edit", "return": Task { await openDebugNotes() }
            #else
                case "notes": review?.showsNotesSheet = true
            #endif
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
