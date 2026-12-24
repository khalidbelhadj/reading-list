import Foundation
import ReadingAPI

@testable import ReadingCore

/// A stand-in for the web app: the same rules the sync engine meets (version
/// strings, duplicate urls, 409 for a stale notes edit, 404 for a missing
/// item) behind the transport's closures.
final class FakeServer: @unchecked Sendable {
    private let lock = NSLock()
    private var storedItems: [String: Item] = [:]
    private var storedLog: [String] = []
    private var injected: [String: [any Error]] = [:]
    private var version = 0
    private var storedCards: [Card] = []
    private var storedMemberships: Set<ListMembership> = []

    var items: [String: Item] { lock.withLock { storedItems } }
    var memberships: Set<ListMembership> { lock.withLock { storedMemberships } }
    var log: [String] { lock.withLock { storedLog } }
    var cards: [Card] {
        get { lock.withLock { storedCards } }
        set { lock.withLock { storedCards = newValue } }
    }

    /// The next call of this kind fails with `error` (once).
    func fail(_ call: String, with error: any Error) {
        lock.withLock { injected[call, default: []].append(error) }
    }

    /// Puts an item on the server as if another device wrote it.
    @discardableResult
    func put(
        _ id: String, title: String = "", url: String = "", notes: String? = nil, kind: Item.Kind = .item,
        color: String? = nil, position: Double? = nil
    ) -> Item {
        lock.withLock {
            version += 1
            var item = Item(
                id: id, title: title, url: url, notes: notes, createdAt: Date(timeIntervalSince1970: 1_700_000_000),
                updatedAt: Date(timeIntervalSince1970: 1_700_000_000 + Double(version)),
                baseUpdatedAt: "v\(version)", kind: kind, color: color, position: position)
            item.baseNotes = notes
            storedItems[id] = item
            return item
        }
    }

    func edit(_ id: String, notes: String) {
        lock.withLock {
            version += 1
            storedItems[id]?.notes = notes
            storedItems[id]?.baseNotes = notes
            storedItems[id]?.baseUpdatedAt = "v\(version)"
        }
    }

    func remove(_ id: String) {
        lock.withLock { drop(id) }
    }

    /// Another device puts an item in a list, or takes it out.
    func setMembership(_ listId: String, _ itemId: String, _ isMember: Bool) {
        let membership = ListMembership(listId: listId, itemId: itemId)
        lock.withLock {
            if isMember { storedMemberships.insert(membership) } else { storedMemberships.remove(membership) }
        }
    }

    /// Deleting a row takes its memberships with it, as the foreign keys do.
    private func drop(_ id: String) {
        storedItems[id] = nil
        storedMemberships = storedMemberships.filter { !$0.involves(id) }
    }

    private func record(_ entry: String, call: String) throws {
        let failure: (any Error)? = lock.withLock {
            storedLog.append(entry)
            return injected[call]?.isEmpty == false ? injected[call]?.removeFirst() : nil
        }
        if let failure { throw failure }
    }

    var transport: SyncTransport {
        SyncTransport(
            fetchSnapshot: { [self] in
                try record("pull", call: "pull")
                return lock.withLock {
                    ServerSnapshot(
                        items: Array(storedItems.values), cards: storedCards, settings: Settings(),
                        memberships: Array(storedMemberships))
                }
            },
            fetchItem: { [self] id in lock.withLock { storedItems[id] } },
            createItem: { [self] payload in
                try record("create:\(payload.id)", call: "create")
                return lock.withLock {
                    if let existing = storedItems.values.first(where: { !payload.url.isEmpty && $0.url == payload.url })
                    {
                        return .duplicate(id: existing.id, title: existing.title)
                    }
                    version += 1
                    var item = Item(
                        id: payload.id, title: payload.title, url: payload.url, notes: payload.notes,
                        createdAt: Date(timeIntervalSince1970: 1_700_000_000),
                        updatedAt: Date(timeIntervalSince1970: 1_700_000_000), baseUpdatedAt: "v\(version)",
                        kind: payload.kind ?? .item, color: payload.color, position: payload.position)
                    item.baseNotes = payload.notes
                    storedItems[payload.id] = item
                    return .created
                }
            },
            updateItem: { [self] id, patch in
                try record("update:\(id):\(patch.notes ?? "-"):\(patch.baseUpdatedAt ?? "-")", call: "update")
                return try lock.withLock {
                    guard var item = storedItems[id] else { throw APIFailure(message: "Not found", status: 404) }
                    if patch.notes != nil, let base = patch.baseUpdatedAt, base != item.baseUpdatedAt {
                        return .conflict(item)
                    }
                    patch.apply(to: &item, now: Date(timeIntervalSince1970: 1_700_000_100))
                    version += 1
                    item.baseNotes = item.notes
                    item.baseUpdatedAt = "v\(version)"
                    storedItems[id] = item
                    return .saved(updatedAt: "v\(version)")
                }
            },
            deleteItem: { [self] id in
                try record("delete:\(id)", call: "delete")
                lock.withLock { drop(id) }
            },
            rateCard: { [self] id, _ in try record("rate:\(id)", call: "rate") },
            updateSettings: { [self] _ in try record("settings", call: "settings") },
            setMembership: { [self] membership, isMember in
                try record("\(isMember ? "add" : "remove"):\(membership.outboxId)", call: "membership")
                try lock.withLock {
                    guard isMember else {
                        storedMemberships.remove(membership)
                        return
                    }
                    guard storedItems[membership.listId]?.isList == true, storedItems[membership.itemId] != nil else {
                        throw APIFailure(message: "Not found", status: 404)
                    }
                    storedMemberships.insert(membership)
                }
            },
            refreshAuth: { [self] in try record("refresh", call: "refresh") })
    }
}

/// Collects what an engine reports.
final class Recorder: @unchecked Sendable {
    private let lock = NSLock()
    private var storedNotices: [Notice] = []
    private var storedStates: [SyncState] = []
    var notices: [Notice] { lock.withLock { storedNotices } }
    var states: [SyncState] { lock.withLock { storedStates } }
    var reporter: SyncReporter {
        SyncReporter(
            state: { [self] state in lock.withLock { storedStates.append(state) } },
            notice: { [self] notice in lock.withLock { storedNotices.append(notice) } })
    }
}
