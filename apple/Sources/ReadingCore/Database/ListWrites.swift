import Foundation
import GRDB

extension LocalStore {
    func memberships() throws -> [ListMembership] {
        try writer.read { try ListMembership.fetchAll($0) }
    }

    /// Puts an item in a list or takes it out, and queues it. Nothing to do is nothing queued.
    static func setMembership(_ db: Database, _ membership: ListMembership, _ isMember: Bool, now: Date) throws {
        guard try membership.exists(db) != isMember else { return }
        if isMember { try membership.insert(db) } else { _ = try membership.delete(db) }
        try append(db, isMember ? .addToList : .removeFromList, membership.outboxId, membership, now: now)
    }

    /// Every membership of an item, or of a list.
    static func memberships(_ db: Database, involving id: String) throws -> [ListMembership] {
        try ListMembership.filter(Column("listId") == id || Column("itemId") == id).fetchAll(db)
    }

    /// Forgets an item's (or a list's) memberships and the queued changes to
    /// them; the server's go with the row.
    static func dropMemberships(_ db: Database, involving id: String) throws {
        try ListMembership.filter(Column("listId") == id || Column("itemId") == id).deleteAll(db)
        let queued = try OutboxEntry.filter(
            [OutboxKind.addToList.rawValue, OutboxKind.removeFromList.rawValue].contains(Column("kind"))
        ).fetchAll(db)
        for entry in queued where try entry.decoded(ListMembership.self).involves(id) {
            _ = try OutboxEntry.deleteOne(db, key: entry.seq)
        }
    }

    /// The server's memberships, with the changes still waiting on top. One
    /// whose item or list the server has yet to be told about stays, and one
    /// whose item or list is not here goes.
    static func applyMemberships(
        _ server: [ListMembership], entries: [OutboxEntry], serverIds: Set<String>, db: Database
    ) throws {
        let local = Set(try ListMembership.fetchAll(db))
        var wanted = Set(server)
        wanted.formUnion(local.filter { !serverIds.contains($0.listId) || !serverIds.contains($0.itemId) })
        for entry in entries {
            switch entry.kind {
            case .addToList: wanted.insert(try entry.decoded(ListMembership.self))
            case .removeFromList: wanted.remove(try entry.decoded(ListMembership.self))
            default: break
            }
        }
        let known = Set(try String.fetchAll(db, sql: "SELECT id FROM item"))
        wanted = wanted.filter { known.contains($0.listId) && known.contains($0.itemId) }
        for membership in local.subtracting(wanted) { _ = try membership.delete(db) }
        for membership in wanted.subtracting(local) { try membership.insert(db) }
    }
}
