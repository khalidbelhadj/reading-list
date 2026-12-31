import Foundation
import GRDB

extension Library {
    /// Makes a list, last in the order, in the colour used least unless one
    /// is given, with `itemIds` in it. Returns its id.
    @discardableResult
    public func createList(title: String, color: ListColor? = nil, adding itemIds: [String] = []) -> String {
        let id = UUID().uuidString.lowercased()
        let color = color ?? .leastUsed(by: lists)
        let position = ListOrder.position(at: lists.count, among: lists.map { $0.position ?? 0 })
        commit { db, now in
            let list = Item(
                id: id, title: title, createdAt: now, updatedAt: now, kind: .list, color: color.rawValue,
                position: position)
            try list.insert(db)
            try LocalStore.append(db, .createItem, id, CreateItemPayload(list), now: now)
            for itemId in itemIds {
                try LocalStore.setMembership(db, ListMembership(listId: id, itemId: itemId), true, now: now)
            }
        }
        return id
    }

    public func setItem(_ itemId: String, inList listId: String, _ isMember: Bool) {
        setItems([itemId], inList: listId, isMember)
    }

    public func setItems(_ itemIds: [String], inList listId: String, _ isMember: Bool) {
        // Only items go in a list, and only while both are here.
        let here = Set(items.map(\.id))
        let itemIds = itemIds.filter(here.contains)
        guard !itemIds.isEmpty, lists.contains(where: { $0.id == listId }) else { return }
        commit { db, now in
            for itemId in itemIds {
                try LocalStore.setMembership(db, ListMembership(listId: listId, itemId: itemId), isMember, now: now)
            }
        }
    }

    public func setColor(_ color: ListColor, ofList id: String) {
        update(id, ItemPatch(color: color.rawValue))
    }

    /// Moves a list to `index` among the other lists.
    public func moveList(_ id: String, to index: Int) {
        guard let current = lists.firstIndex(where: { $0.id == id }), current != index else { return }
        let others = lists.filter { $0.id != id }.map { $0.position ?? 0 }
        update(id, ItemPatch(position: ListOrder.position(at: index, among: others)))
    }

    /// Every membership of an item, or of a list, to put back on Undo.
    public func memberships(involving id: String) -> [ListMembership] {
        listMembers.flatMap { listId, itemIds in
            itemIds.map { ListMembership(listId: listId, itemId: $0) }.filter { $0.involves(id) }
        }
    }
}
