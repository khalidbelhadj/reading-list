import Foundation
import GRDB

/// Keeps an item's `card` rows in step with the card blocks in its notes,
/// as the server does when the notes arrive (lib/flashcard-sync.server.ts):
/// a new block makes a row, an edited block updates its sides, a removed
/// block deletes its row. The schedule is never touched here, so it survives
/// edits. Blank cards and over-long sides are not stored.
enum CardSync {
    static let maxSideLength = 10_000

    static func reconcile(_ db: Database, itemId: String, notes: String, now: Date) throws {
        var wanted: [String: ParsedCard] = [:]
        for parsed in CardFormat.parse(notes) {
            guard let id = parsed.id, wanted[id] == nil else { continue }
            let blank = parsed.front.isEmpty && parsed.back.isEmpty
            let oversize = parsed.front.count > maxSideLength || parsed.back.count > maxSideLength
            if !blank, !oversize { wanted[id] = parsed }
        }
        let existing = try Card.filter(Column("itemId") == itemId).fetchAll(db)
        for card in existing where wanted[card.id] == nil {
            _ = try card.delete(db)
        }
        for (id, parsed) in wanted {
            if var card = try Card.fetchOne(db, key: id) {
                guard card.front != parsed.front || card.back != parsed.back || card.itemId != itemId else { continue }
                card.front = parsed.front
                card.back = parsed.back
                card.itemId = itemId
                card.updatedAt = now
                try card.update(db)
            } else {
                try Card(
                    id: id, itemId: itemId, front: parsed.front, back: parsed.back, due: now, createdAt: now,
                    updatedAt: now
                ).insert(db)
            }
        }
    }
}
