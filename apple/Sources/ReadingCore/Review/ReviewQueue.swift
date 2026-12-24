import Foundation

/// The cards to show in one review run, derived in memory from the deck the
/// order the server's MCP review queue uses (server/lib/review-order.ts).
public struct ReviewQueue: Equatable, Sendable {
    public enum Scope: Equatable, Sendable {
        /// Scheduled cards that are due, across the whole deck.
        case due
        /// Cards never studied, across the whole deck.
        case new
        /// One item's cards: its due cards, or all of them when cramming.
        case item(String)
        /// The cards in a list: its own note's and those of the `items` in it. Only the due
        /// ones, as `due` deals them, or all of them when cramming.
        case list(String, items: Set<String>)
    }

    public let scope: Scope
    /// A cram run goes through cards regardless of schedule and leaves the
    /// schedule alone (`affectsSchedule` is false).
    public let cram: Bool
    public let cards: [Card]

    public var affectsSchedule: Bool { !cram }

    public init(scope: Scope, cards: [Card], items: [Item], cram: Bool = false, now: Date) {
        self.scope = scope
        self.cram = cram
        switch scope {
        case .due:
            self.cards = Self.standing(cards, items: items, now: now) { Self.isDue($0, now: now) }
        case .new:
            self.cards = Self.standing(cards, items: items, now: now) { $0.state == .new }
        case .item(let itemId):
            let itemCards = cards.filter { $0.itemId == itemId }
            let wanted = cram ? itemCards : itemCards.filter { Self.isDue($0, now: now) }
            self.cards = wanted.sorted { $0.due < $1.due }
        case .list(let listId, let itemIds):
            let listed = cards.filter { card in
                card.itemId.map { $0 == listId || itemIds.contains($0) } ?? false
            }
            self.cards =
                cram
                ? Self.interleaveByItem(listed)
                : Self.standing(listed, items: items, now: now) { Self.isDue($0, now: now) }
        }
    }

    /// Never-studied cards default `due` to their creation time, so "due"
    /// means scheduled and due: studied at least once.
    public static func isDue(_ card: Card, now: Date) -> Bool {
        card.state != .new && card.due <= now
    }

    /// The sidebar's count: due cards outside items hidden from review.
    public static func dueCount(cards: [Card], items: [Item], now: Date) -> Int {
        ReviewQueue(scope: .due, cards: cards, items: items, now: now).cards.count
    }

    /// A standing queue excludes cards on items hidden from review (orphan
    /// cards are always kept) and deals round-robin across items.
    private static func standing(_ cards: [Card], items: [Item], now: Date, wanted: (Card) -> Bool) -> [Card] {
        let hidden = Set(items.filter(\.hiddenFromReview).map(\.id))
        return interleaveByItem(
            cards.filter { card in wanted(card) && (card.itemId.map { !hidden.contains($0) } ?? true) })
    }

    /// Cards sorted by due date, then interleaved by item: items ranked by
    /// their most overdue card, each round taking the next card from every
    /// item in that order. Cards from one item are born and rated together,
    /// so a plain due sort would show them back to back forever.
    static func interleaveByItem(_ cards: [Card]) -> [Card] {
        let sorted = cards.sorted { $0.due < $1.due }
        var order: [String] = []
        var lanes: [String: [Card]] = [:]
        for card in sorted {
            let key = card.itemId ?? "card:\(card.id)"
            if lanes[key] == nil { order.append(key) }
            lanes[key, default: []].append(card)
        }
        var result: [Card] = []
        var round = 0
        while result.count < sorted.count {
            for key in order {
                if let lane = lanes[key], round < lane.count { result.append(lane[round]) }
            }
            round += 1
        }
        return result
    }
}
