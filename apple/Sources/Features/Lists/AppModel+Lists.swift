import DesignKit
import Foundation
import ReadingCore

extension AppModel {
    // MARK: Making and choosing

    /// "New list": an empty list at once, opened with its name focused. Left
    /// unnamed and empty it is deleted again, as a new note is.
    public func newList() {
        guard let library else { return }
        let id = library.createList(title: "")
        freshNoteId = id
        pendingFocus = PendingFocus(itemId: id, field: .title)
        Haptics.created()
        navigate(to: .item(id))
    }

    /// Opens the list picker for an item.
    public func chooseLists(for itemId: String) {
        guard item(itemId)?.isList == false else { return }
        choosingListsFor = itemId
    }

    func toggle(_ itemId: String, inList listId: String) {
        guard let library else { return }
        library.setItem(itemId, inList: listId, library.listMembers[listId]?.contains(itemId) != true)
        Haptics.toggled()
    }

    func createList(named title: String, adding itemId: String) {
        library?.createList(title: title, adding: [itemId])
        Haptics.created()
    }

    /// The flashcards a row counts: an item's own, or for a list its note's and its items' together.
    func cardCount(shownFor item: Item) -> Int {
        guard item.isList else { return cardCount(for: item.id) }
        return (library?.listMembers[item.id] ?? []).reduce(cardCount(for: item.id)) { $0 + cardCount(for: $1) }
    }

    // MARK: Review

    /// Reviews all the cards an item has, or a list and its items have, leaving their schedules alone.
    func reviewCards(of item: Item) {
        startReview(scope: item.isList ? reviewScope(ofList: item.id) : .item(item.id), cram: true)
    }

    /// Reviews the cards due in a list. These ratings count, as they do from Flashcards.
    func reviewDueCards(inList listId: String) { startReview(scope: reviewScope(ofList: listId)) }

    func dueCount(inList listId: String) -> Int {
        guard let library else { return 0 }
        return ReviewQueue(
            scope: reviewScope(ofList: listId), cards: library.cards, items: library.itemsAndLists, now: Date()
        ).cards.count
    }

    private func reviewScope(ofList listId: String) -> ReviewQueue.Scope {
        .list(listId, items: library?.listMembers[listId] ?? [])
    }

    // MARK: Order

    /// Whether the list can go one place up (-1) or down (1).
    func canMoveList(_ id: String, by step: Int) -> Bool {
        guard let lists = library?.lists, let index = lists.firstIndex(where: { $0.id == id }) else { return false }
        return lists.indices.contains(index + step)
    }

    func moveList(_ id: String, by step: Int) {
        guard canMoveList(id, by: step), let index = library?.lists.firstIndex(where: { $0.id == id }) else { return }
        library?.moveList(id, to: index + step)
    }

    /// Dragged to its place in `order`: after the nearest list before it there that is still here,
    /// as another device may have added or deleted one meanwhile.
    func moveList(_ id: String, asIn order: [String]) {
        guard let library, order.count > 1, let place = order.firstIndex(of: id) else { return }
        let others = library.lists.map(\.id).filter { $0 != id }
        let before = order[..<place].reversed().lazy.compactMap { others.firstIndex(of: $0) }.first
        library.moveList(id, to: before.map { $0 + 1 } ?? 0)
    }

    /// Something dragged onto a list: an item goes in it, another list takes
    /// the place before or after it. False when there is nothing to do.
    @discardableResult
    func drop(_ id: String, onList listId: String, after: Bool) -> Bool {
        guard let library, id != listId, let dropped = library.item(id) else { return false }
        guard dropped.isList else {
            guard library.listMembers[listId]?.contains(id) != true else { return false }
            library.setItem(id, inList: listId, true)
            return true
        }
        guard let index = library.lists.filter({ $0.id != id }).firstIndex(where: { $0.id == listId }) else {
            return false
        }
        library.moveList(id, to: after ? index + 1 : index)
        return true
    }
}
