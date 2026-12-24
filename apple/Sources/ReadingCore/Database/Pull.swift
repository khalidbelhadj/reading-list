import Foundation
import GRDB

/// Everything the server holds for the user, fetched by one pull.
struct ServerSnapshot: Sendable {
    var items: [Item]
    var cards: [Card]
    var settings: Settings
    var memberships: [ListMembership] = []
}

/// What local changes still waiting in the outbox say about each record, so
/// a pull never throws them away.
private struct PendingWork {
    var created: Set<String> = []
    var deleted: Set<String> = []
    var patches: [String: ItemPatch] = [:]
    var rated: Set<String> = []
    var settings: [String: JSONValue] = [:]
    var hasSettings = false

    init(_ entries: [OutboxEntry]) throws {
        for entry in entries {
            switch entry.kind {
            case .createItem: created.insert(entry.entityId)
            case .deleteItem: deleted.insert(entry.entityId)
            case .updateItem:
                patches[entry.entityId] = try (patches[entry.entityId] ?? ItemPatch()).merged(
                    with: entry.decoded(ItemPatch.self))
            case .rateCard: rated.insert(entry.entityId)
            case .updateSettings:
                hasSettings = true
                settings.merge(try entry.decoded([String: JSONValue].self)) { $1 }
            case .addToList, .removeFromList: break  // applyMemberships
            }
        }
    }

    func touches(_ itemId: String) -> Bool {
        created.contains(itemId) || deleted.contains(itemId) || patches[itemId] != nil
    }
}

extension LocalStore {
    /// Replaces the local copy with the server's, in one transaction, except
    /// where local changes are still waiting to be sent: those keep their
    /// local values, and a notes edit made against an older server version is
    /// merged with the server's now rather than waiting for the 409. Returns
    /// user-facing notices (merges).
    func applyPull(_ server: ServerSnapshot, now: Date) throws -> [String] {
        try writer.write { db in
            let entries = try OutboxEntry.order(Column("seq")).fetchAll(db)
            let pending = try PendingWork(entries)
            var notices: [String] = []
            var notesToReconcile: [String: String] = [:]
            let localItems = Dictionary(uniqueKeysWithValues: try Item.fetchAll(db).map { ($0.id, $0) })
            let serverIds = Set(server.items.map(\.id))

            for remote in server.items {
                let local = localItems[remote.id]
                let merged = try Self.reconcile(remote, local: local, pending: pending, db: db)
                guard let merged else { continue }
                if let notice = merged.notice { notices.append(notice) }
                if let notes = merged.reconcileNotes { notesToReconcile[remote.id] = notes }
                if merged.item != local { try merged.item.save(db) }
            }
            for local in localItems.values where !serverIds.contains(local.id) && !pending.touches(local.id) {
                try Card.filter(Column("itemId") == local.id).deleteAll(db)
                _ = try local.delete(db)
            }
            try Self.applyMemberships(server.memberships, entries: entries, serverIds: serverIds, db: db)
            try Self.applyCards(server.cards, pending: pending, db: db)
            for (itemId, notes) in notesToReconcile {
                try CardSync.reconcile(db, itemId: itemId, notes: notes, now: now)
            }
            try Self.applySettings(server.settings, pending: pending, db: db)
            try db.execute(
                sql:
                    "INSERT INTO meta(key, value) VALUES ('lastPullAt', ?) ON CONFLICT(key) DO UPDATE SET value = excluded.value",
                arguments: [Timestamps.format(now)])
            return notices
        }
    }

    private struct Reconciled {
        var item: Item
        var notice: String?
        var reconcileNotes: String?
    }

    /// The row to keep for one server item, or nil to leave the local row alone.
    private static func reconcile(_ remote: Item, local: Item?, pending: PendingWork, db: Database) throws
        -> Reconciled?
    {
        let id = remote.id
        if pending.deleted.contains(id) { return nil }  // do not resurrect what is being deleted
        if pending.created.contains(id), local != nil { return nil }
        guard let patch = pending.patches[id], var item = local else {
            return Reconciled(item: remote.confirmed())
        }
        // Local field changes still in the outbox sit on top of the server's row.
        var result = Reconciled(item: remote.confirmed())
        item = result.item
        if let title = patch.title { item.title = title }
        if let url = patch.url, url != item.url {
            item.url = url
            item.faviconUrl = nil
        }
        if let starred = patch.starred { item.starred = starred }
        if let read = patch.read { item.read = read }
        if let hidden = patch.hiddenFromReview { item.hiddenFromReview = hidden }
        if let color = patch.color { item.color = color }
        if let position = patch.position { item.position = position }
        if let mine = patch.notes, let localItem = local {
            let diverged = localItem.baseUpdatedAt.map { $0 != remote.baseUpdatedAt } ?? false
            if diverged {
                let merged = NotesMerge.merge(
                    base: localItem.baseNotes ?? "", mine: mine, theirs: remote.notes ?? "")
                item.notes = CardFormat.normalizeIds(merged)
                result.notice = "Merged changes from another device into \(remote.displayTitle)"
                try rewriteNotes(of: id, to: item.notes ?? "", db: db)
            } else {
                item.notes = mine
            }
            result.reconcileNotes = item.notes
        }
        result.item = item
        return result
    }

    /// Pending notes edits carry the merged text, so the push that follows
    /// does not undo the merge.
    private static func rewriteNotes(of itemId: String, to notes: String, db: Database) throws {
        let entries = try OutboxEntry.filter(
            Column("entityId") == itemId && Column("kind") == OutboxKind.updateItem.rawValue
        )
        .fetchAll(db)
        for var entry in entries {
            var patch = try entry.decoded(ItemPatch.self)
            guard patch.notes != nil else { continue }
            patch.notes = notes
            entry.replacePayload(patch)
            try entry.update(db)
        }
    }

    private static func applyCards(_ remote: [Card], pending: PendingWork, db: Database) throws {
        let local = Dictionary(uniqueKeysWithValues: try Card.fetchAll(db).map { ($0.id, $0) })
        func isProtected(_ card: Card) -> Bool {
            pending.rated.contains(card.id)
                || card.itemId.map { pending.created.contains($0) || pending.deleted.contains($0) } ?? false
        }
        let remoteIds = Set(remote.map(\.id))
        for card in remote where !isProtected(card) && local[card.id] != card {
            try card.save(db)
        }
        for card in local.values where !remoteIds.contains(card.id) && !isProtected(card) {
            _ = try card.delete(db)
        }
    }

    private static func applySettings(_ remote: Settings, pending: PendingWork, db: Database) throws {
        var blob = remote.json
        if pending.hasSettings { blob.merge(pending.settings) { $1 } }
        try saveSettings(db, Settings(json: blob))
    }
}
