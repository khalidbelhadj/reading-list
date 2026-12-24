import Foundation
import GRDB

extension LocalStore {
    /// Saves new notes for an item: card ids normalised, the item's card rows
    /// reconciled and an `updateItem` queued, all inside the caller's
    /// transaction. Returns the notes as stored, or nil when there is no such item.
    @discardableResult
    static func writeNotes(_ db: Database, itemId: String, notes: String, now: Date) throws -> String? {
        guard var item = try Item.fetchOne(db, key: itemId) else { return nil }
        let normalized = CardFormat.normalizeIds(notes)
        guard normalized != item.notes else { return normalized }
        item.notes = normalized
        item.updatedAt = now
        try item.update(db)
        try CardSync.reconcile(db, itemId: itemId, notes: normalized, now: now)
        try append(db, .updateItem, itemId, ItemPatch(notes: normalized), now: now)
        return normalized
    }

    /// Removes an item and its cards locally, and every queued write for them.
    static func removeLocally(_ db: Database, itemId: String) throws {
        let cardIds = try String.fetchAll(db, sql: "SELECT id FROM card WHERE itemId = ?", arguments: [itemId])
        try Card.filter(Column("itemId") == itemId).deleteAll(db)
        try dropMemberships(db, involving: itemId)
        try Item.deleteOne(db, key: itemId)
        for id in cardIds + [itemId] {
            try db.execute(sql: "DELETE FROM outbox WHERE entityId = ?", arguments: [id])
        }
    }
}
