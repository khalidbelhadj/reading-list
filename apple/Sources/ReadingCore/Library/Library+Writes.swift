import Foundation
import GRDB

extension Library {
    /// Saves a link at once and returns its id; the server fetches the title
    /// and catches duplicates when the create is sent.
    @discardableResult
    public func createItem(url: String, title: String = "", notes: String? = nil) -> String {
        let id = UUID().uuidString.lowercased()
        commit { db, now in
            let normalized = notes.map { CardFormat.normalizeIds($0) }
            let cleanUrl = url.trimmingCharacters(in: .whitespacesAndNewlines)
            try Item(
                id: id, title: title, url: cleanUrl, notes: normalized, createdAt: now, updatedAt: now
            ).insert(db)
            if let normalized { try CardSync.reconcile(db, itemId: id, notes: normalized, now: now) }
            try LocalStore.append(
                db, .createItem, id, CreateItemPayload(id: id, url: cleanUrl, title: title, notes: normalized),
                now: now)
        }
        return id
    }

    public func update(_ id: String, _ patch: ItemPatch) { update([id: patch]) }

    /// Several items at once: one transaction, one change on screen.
    public func update(_ patches: [String: ItemPatch]) {
        guard !patches.isEmpty else { return }
        commit(debounced: patches.values.allSatisfy(\.isTextOnly)) { db, now in
            for (id, patch) in patches { try Self.write(db, id, patch, now: now) }
        }
    }

    private static func write(_ db: Database, _ id: String, _ patch: ItemPatch, now: Date) throws {
        var patch = patch
        if let notes = patch.notes {
            try LocalStore.writeNotes(db, itemId: id, notes: notes, now: now)
            patch.notes = nil
        }
        guard var item = try Item.fetchOne(db, key: id) else { return }
        if let url = patch.url, url != item.url, item.hasPlaceholderTitle, patch.title == nil {
            patch.refreshTitle = true
        }
        guard !patch.isEmpty || patch.refreshTitle != nil else { return }
        patch.apply(to: &item, now: now)
        try item.update(db)
        try LocalStore.append(db, .updateItem, id, patch, now: now)
    }

    /// Notes edits normalise card ids and reconcile the item's cards in the
    /// same transaction, keeping each card's schedule.
    public func setNotes(_ id: String, _ notes: String) {
        commit(debounced: true) { db, now in
            try LocalStore.writeNotes(db, itemId: id, notes: notes, now: now)
        }
    }

    public func toggleStar(_ id: String) {
        update(id, ItemPatch(starred: !(item(id)?.starred ?? false)))
    }

    public func setRead(_ id: String, _ read: Bool) {
        update(id, ItemPatch(read: read))
    }

    public func setHiddenFromReview(_ id: String, _ hidden: Bool) {
        update(id, ItemPatch(hiddenFromReview: hidden))
    }

    public func delete(_ id: String) { delete([id]) }

    public func delete(_ ids: [String]) {
        commit { db, now in
            for id in ids { try Self.remove(db, id, now: now) }
        }
    }

    private static func remove(_ db: Database, _ id: String, now: Date) throws {
        let cardIds = try String.fetchAll(db, sql: "SELECT id FROM card WHERE itemId = ?", arguments: [id])
        // Edits and ratings for what is going away are pointless; a queued
        // create stays so the delete that follows reaches the server even
        // if the create is already in flight.
        for entity in cardIds + [id] {
            try db.execute(
                sql: "DELETE FROM outbox WHERE entityId = ? AND kind IN ('updateItem', 'rateCard')",
                arguments: [entity])
        }
        try Card.filter(Column("itemId") == id).deleteAll(db)
        try LocalStore.dropMemberships(db, involving: id)
        try Item.deleteOne(db, key: id)
        try LocalStore.append(db, .deleteItem, id, [String: String](), now: now)
    }

    /// An item as it was before it was deleted, to put back on Undo.
    public struct Deleted: Sendable {
        public let item: Item
        public let cards: [Card]
        public let memberships: [ListMembership]
    }

    /// What deleting these would take away.
    public func snapshot(of ids: [String]) -> [Deleted] {
        ids.compactMap { id in
            item(id).map {
                Deleted(
                    item: $0, cards: cards.filter { $0.itemId == id }, memberships: memberships(involving: id))
            }
        }
    }

    /// Brings back items just deleted (the Undo on a delete): the same id,
    /// notes, flags and lists (or, for a list, the items in it), and the
    /// cards' schedules as they were. The server gets a fresh create, so its
    /// copy of the cards starts new.
    public func restore(_ deleted: [Deleted]) {
        commit { db, now in
            for entry in deleted { try Self.putBack(db, entry, now: now) }
        }
    }

    public func restore(_ item: Item, cards: [Card] = [], memberships: [ListMembership] = []) {
        restore([Deleted(item: item, cards: cards, memberships: memberships)])
    }

    private static func putBack(_ db: Database, _ deleted: Deleted, now: Date) throws {
        let item = deleted.item
        var restored = item
        restored.baseNotes = nil
        restored.baseUpdatedAt = nil
        try restored.insert(db)
        if let notes = restored.notes { try CardSync.reconcile(db, itemId: item.id, notes: notes, now: now) }
        for card in deleted.cards { try card.save(db) }
        try LocalStore.append(db, .createItem, item.id, CreateItemPayload(item), now: now)
        let flags = ItemPatch(
            starred: item.starred ? true : nil, read: item.read ? true : nil,
            hiddenFromReview: item.hiddenFromReview ? true : nil)
        if !flags.isEmpty { try LocalStore.append(db, .updateItem, item.id, flags, now: now) }
        // The other side may have gone in the meantime.
        for membership in deleted.memberships
        where try Item.exists(db, key: membership.listId) && Item.exists(db, key: membership.itemId) {
            try LocalStore.setMembership(db, membership, true, now: now)
        }
    }

    /// Adds a card block to the end of an item's notes and returns its id.
    @discardableResult
    public func makeCard(in itemId: String, front: String, back: String) -> String {
        let (id, block) = CardFormat.makeCard(front: front, back: back)
        let existing = item(itemId)?.notes ?? ""
        let separator =
            existing.isEmpty ? "" : (existing.hasSuffix("\n\n") ? "" : existing.hasSuffix("\n") ? "\n" : "\n\n")
        setNotes(itemId, existing + separator + block + "\n")
        return id
    }

    /// Rates a card at once, nothing held back (intents, widgets).
    public func rate(cardId: String, rating: Rating, affectsSchedule: Bool) {
        rate(cardId: cardId, rating: rating, affectsSchedule: affectsSchedule, hold: false)
    }

    public func updateSettings(_ change: (inout Settings) -> Void) {
        var updated = settings
        change(&updated)
        let changes = updated.changes(from: settings)
        guard !changes.isEmpty else { return }
        commit { db, now in
            try LocalStore.saveSettings(db, updated)
            try LocalStore.append(db, .updateSettings, "settings", changes, now: now)
        }
    }
}
