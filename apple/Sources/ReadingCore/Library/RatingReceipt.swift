import Foundation
import GRDB
import os

/// What `Library.rate(hold:)` hands back: enough to take the rating back
/// while the server has not seen it.
public struct RatingReceipt: Sendable, Equatable {
    public let cardId: String
    let previous: Card
    let outboxSeq: Int64?
}

/// Cards whose newest rating the sync engine must not send yet, so Undo can
/// still take it back. Lives in memory only: after a kill the rating is just
/// an ordinary outbox entry and goes out at the next launch.
final class RatingHolds: Sendable {
    private let held = OSAllocatedUnfairLock(initialState: Set<String>())

    func insert(_ cardId: String) { held.withLock { _ = $0.insert(cardId) } }
    func remove(_ cardId: String) { held.withLock { _ = $0.remove(cardId) } }
    func contains(_ cardId: String) -> Bool { held.withLock { $0.contains(cardId) } }
    func filter(_ entries: [OutboxEntry]) -> [OutboxEntry] {
        held.withLock { held in entries.filter { !($0.kind == .rateCard && held.contains($0.entityId)) } }
    }
}

extension Library {
    /// Rates a card: the schedule moves now and the rating is queued, both
    /// durable at once. With `hold`, the queued rating waits (see
    /// `RatingHolds`) until `release` or `undo`. Nil when the card is gone.
    @discardableResult
    public func rate(cardId: String, rating: Rating, affectsSchedule: Bool, hold: Bool) -> RatingReceipt? {
        var receipt: RatingReceipt?
        if hold { store.holds.insert(cardId) }
        commit { db, now in
            guard var card = try Card.fetchOne(db, key: cardId) else { return }
            let previous = card
            if affectsSchedule {
                card.srs = SRS.schedule(card.srs, rating, now: now)
                card.lastReviewedAt = now
                card.updatedAt = now
                try card.update(db)
            }
            try LocalStore.append(
                db, .rateCard, cardId, RateCardPayload(rating: rating, affectsSchedule: affectsSchedule), now: now)
            let seq = try OutboxEntry.filter(Column("entityId") == cardId).order(Column("seq").desc).fetchOne(db)?.seq
            receipt = RatingReceipt(cardId: cardId, previous: previous, outboxSeq: seq)
        }
        if receipt == nil { store.holds.remove(cardId) }
        return receipt
    }

    /// Lets a held rating go to the server.
    public func release(_ receipt: RatingReceipt) {
        store.holds.remove(receipt.cardId)
        if let engine { Task { await engine.nudge() } }
    }

    /// Takes a rating back: the card returns to the schedule it had and the
    /// queued rating is removed. Works only while the rating is still held
    /// (the server has not seen it); false otherwise.
    @discardableResult
    public func undoRating(_ receipt: RatingReceipt) -> Bool {
        guard store.holds.contains(receipt.cardId) else { return false }
        var undone = false
        commit { db, _ in
            guard let seq = receipt.outboxSeq, try OutboxEntry.fetchOne(db, key: seq) != nil else { return }
            _ = try OutboxEntry.deleteOne(db, key: seq)
            if try Card.fetchOne(db, key: receipt.cardId) != nil { try receipt.previous.update(db) }
            undone = true
        }
        store.holds.remove(receipt.cardId)
        return undone
    }
}
