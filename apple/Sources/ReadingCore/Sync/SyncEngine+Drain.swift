import Foundation
import GRDB
import ReadingAPI

/// Sending the outbox, one operation at a time and in order.
extension SyncEngine {
    private static let maxRetriesPerOperation = 3

    func drain() async throws {
        var refreshed = false
        var restored = Set<String>()
        var retries: [Int64: Int] = [:]
        while let entries = Optional(try store.sendableOutbox()), let head = entries.first {
            let sequence = head.seq ?? 0
            retries[sequence, default: 0] += 1
            if retries[sequence, default: 0] > Self.maxRetriesPerOperation {
                throw APIFailure(message: "A change could not be sent.", status: 0)
            }
            do {
                try await send(head, entries, restored: &restored)
            } catch let failure as APIFailure where failure.status == 401 && !refreshed {
                refreshed = true
                try await transport.refreshAuth()
            } catch let failure as APIFailure
                where failure.status >= 400 && failure.status < 500 && failure.status != 401
            {
                try reject(head, entries, failure)
            } catch {
                try? store.recordFailure(head, message: ErrorSummary(error).message)
                throw error
            }
        }
    }

    private func send(_ head: OutboxEntry, _ entries: [OutboxEntry], restored: inout Set<String>) async throws {
        switch head.kind {
        case .createItem:
            let payload = try head.decoded(CreateItemPayload.self)
            switch try await transport.createItem(payload) {
            case .created:
                try store.transaction {
                    try $0.execute(
                        sql: "UPDATE item SET baseNotes = ? WHERE id = ?", arguments: [payload.notes, payload.id])
                }
            case .duplicate(let existingId, let title):
                try await resolveDuplicate(payload, existingId: existingId, title: title)
            }
            try store.remove([head])
        case .updateItem:
            try await sendUpdate(entries, restored: &restored)
        case .deleteItem:
            do { try await transport.deleteItem(head.entityId) } catch let failure as APIFailure
                where failure.status == 404
            {}
            try store.remove([head])
        case .rateCard:
            try await transport.rateCard(head.entityId, try head.decoded(RateCardPayload.self))
            try store.remove([head])
        case .updateSettings:
            try await transport.updateSettings(try head.decoded([String: JSONValue].self))
            try store.remove([head])
        case .addToList, .removeFromList:
            let membership = try head.decoded(ListMembership.self)
            // The list or the item was deleted elsewhere: nothing to say, the pull that follows drops it.
            do { try await transport.setMembership(membership, head.kind == .addToList) } catch let failure
                as APIFailure where failure.status == 404
            {}
            try store.remove([head])
        }
    }

    // MARK: Updates

    private func sendUpdate(_ entries: [OutboxEntry], restored: inout Set<String>) async throws {
        guard let (run, merged) = try OutboxEntry.mergedRun(entries) else { return }
        let itemId = run[0].entityId
        var patch = merged
        let item = try store.item(itemId)
        if patch.notes != nil { patch.baseUpdatedAt = item?.baseUpdatedAt }
        let outcome: UpdateOutcome
        do {
            outcome = try await transport.updateItem(itemId, patch)
        } catch let failure as APIFailure where failure.status == 404 {
            try await restoreDeleted(run, restored: &restored)
            return
        }
        switch outcome {
        case .saved(let updatedAt):
            try await confirm(run, patch: merged, updatedAt: updatedAt)
        case .conflict(let theirs):
            try resolveConflict(run, theirs: theirs)
        }
    }

    /// The push succeeded, so the server now holds these notes: they and the
    /// server's version become the sync base. The version is only fetched
    /// when more edits are queued behind this one (otherwise the pull that
    /// follows sets it).
    private func confirm(_ run: [OutboxEntry], patch: ItemPatch, updatedAt: String?) async throws {
        let itemId = run[0].entityId
        try store.remove(run)
        guard let notes = patch.notes else { return }
        let stillQueued = try store.outbox().contains { $0.entityId == itemId }
        var version = updatedAt
        if version == nil, stillQueued, let server = try await transport.fetchItem(itemId), server.notes == notes {
            version = server.baseUpdatedAt
        }
        guard let version else { return }
        try store.transaction {
            try $0.execute(
                sql: "UPDATE item SET baseNotes = ?, baseUpdatedAt = ? WHERE id = ?",
                arguments: [notes, version, itemId])
        }
    }

    /// 409: the item changed elsewhere since this edit's base. Three-way merge
    /// the notes, make the server's version the new base, and queue the merged
    /// edit again.
    private func resolveConflict(_ run: [OutboxEntry], theirs server: Item) throws {
        let itemId = run[0].entityId
        let patch = try OutboxEntry.mergedRun(run)?.patch ?? ItemPatch()
        let timestamp = now()
        let title: String? = try store.transaction { db in
            guard var item = try Item.fetchOne(db, key: itemId) else { return nil }
            let merged = CardFormat.normalizeIds(
                NotesMerge.merge(base: item.baseNotes ?? "", mine: item.notes ?? "", theirs: server.notes ?? ""))
            item.notes = merged
            item.baseNotes = server.notes
            item.baseUpdatedAt = server.baseUpdatedAt
            try item.update(db)
            try CardSync.reconcile(db, itemId: itemId, notes: merged, now: timestamp)
            var queued = patch
            queued.notes = merged
            var first = run[0]
            first.replacePayload(queued)
            try first.update(db)
            try OutboxEntry.filter(keys: run.dropFirst().compactMap(\.seq)).deleteAll(db)
            return item.displayTitle
        }
        if let title { reporter.notice(.info("Merged changes from another device into \(title)")) }
    }

    // MARK: Deleted elsewhere, duplicates, rejections

    /// The server no longer has the item: create it again from the local
    /// copy (same id) and let the queued edit follow.
    private func restoreDeleted(_ run: [OutboxEntry], restored: inout Set<String>) async throws {
        let itemId = run[0].entityId
        guard let item = try store.item(itemId), restored.insert(itemId).inserted else {
            try store.remove(run)
            return
        }
        let payload = CreateItemPayload(item)
        let timestamp = now()
        switch try await transport.createItem(payload) {
        case .created:
            try store.transaction {
                try $0.execute(
                    sql: "UPDATE item SET baseNotes = ?, baseUpdatedAt = NULL WHERE id = ?",
                    arguments: [item.notes, itemId])
                // The server dropped these with the row.
                for membership in try LocalStore.memberships($0, involving: itemId) {
                    try LocalStore.append($0, .addToList, membership.outboxId, membership, now: timestamp)
                }
            }
            reporter.notice(.info("Restored \(item.displayTitle), which was deleted on another device"))
        case .duplicate(let existingId, let title):
            try await resolveDuplicate(payload, existingId: existingId, title: title)
        }
    }

    /// Creating an item whose link is already saved: the local copy goes,
    /// its notes and its lists move onto the existing item, and the person is told.
    private func resolveDuplicate(_ payload: CreateItemPayload, existingId: String, title: String) async throws {
        if try store.item(existingId) == nil { try await pull() }
        let timestamp = now()
        try store.transaction { db in
            let mine = try Item.fetchOne(db, key: payload.id)
            let lists = try LocalStore.memberships(db, involving: payload.id).map(\.listId)
            try LocalStore.removeLocally(db, itemId: payload.id)
            if try Item.exists(db, key: existingId) {
                for listId in lists {
                    let membership = ListMembership(listId: listId, itemId: existingId)
                    try LocalStore.setMembership(db, membership, true, now: timestamp)
                }
            }
            let extra = mine?.notes ?? ""
            guard !extra.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
                let existing = try Item.fetchOne(db, key: existingId)
            else { return }
            let combined = [existing.notes ?? "", extra].filter { !$0.isEmpty }.joined(separator: "\n\n")
            try LocalStore.writeNotes(db, itemId: existingId, notes: combined, now: timestamp)
        }
        reporter.notice(.info("Already saved: \(title.isEmpty ? "this link" : title)"))
    }

    /// A 4xx other than 401 means the server will never accept this change:
    /// drop it, say so, and let the pull that follows restore the server's truth.
    private func reject(_ head: OutboxEntry, _ entries: [OutboxEntry], _ failure: APIFailure) throws {
        var dropped = (try? OutboxEntry.mergedRun(entries)?.run) ?? [head]
        if head.kind == .createItem { dropped = entries.filter { $0.entityId == head.entityId } }
        try store.remove(dropped)
        Self.logger.error("dropped \(head.kind.rawValue, privacy: .public): \(failure.message, privacy: .public)")
        reporter.notice(.failure("A change could not be saved: \(failure.message)"))
    }
}
