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

    /// Opens the list picker for an item, or for several at once.
    public func chooseLists(for itemIds: [String]) {
        choosingListsFor = itemIds.filter { item($0)?.isList == false }
    }

    /// Out of the list when they are all in it, else in.
    func toggle(_ itemIds: [String], inList listId: String) {
        let members = library?.listMembers[listId] ?? []
        setItems(itemIds, inList: listId, !itemIds.allSatisfy(members.contains))
    }

    func createList(named title: String, adding itemIds: [String]) {
        library?.createList(title: title, adding: itemIds)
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

    /// Puts a list right above or below another. ⌘Z puts it back.
    func place(_ id: String, beside other: String, below: Bool) {
        guard let library, id != other, let from = library.lists.firstIndex(where: { $0.id == id }),
            let index = library.lists.filter({ $0.id != id }).firstIndex(where: { $0.id == other })
        else { return }
        reorder(id, from: from, to: below ? index + 1 : index)
    }

    private func reorder(_ id: String, from: Int, to index: Int) {
        guard from != index else { return }
        library?.moveList(id, to: index)
        undoable("Move List") { $0.reorder(id, from: index, to: from) }
    }
}
