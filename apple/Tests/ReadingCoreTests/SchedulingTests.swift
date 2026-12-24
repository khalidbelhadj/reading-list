import Foundation
import Testing

@testable import ReadingCore

/// The ports of TypeScript logic, replayed over the inputs scripts/gen-fixtures.ts
/// ran through the originals. A port that drifts from the web fails here.
struct SRSTests {
    struct Fixture: Decodable {
        struct State: Decodable {
            let state: String
            let interval: Int
            let easeFactor: Double
            let reps: Int
            let lapses: Int
            let due: Date
        }
        let prev: State
        let rating: String
        let next: State
    }

    private func srs(_ state: Fixture.State) throws -> SrsState {
        SrsState(
            state: try #require(CardState(rawValue: state.state)), interval: state.interval,
            easeFactor: state.easeFactor, reps: state.reps, lapses: state.lapses, due: state.due)
    }

    @Test func matchesTheTypeScriptScheduler() throws {
        let fixtures: [Fixture] = try Fixtures.load("srs")
        #expect(fixtures.count == 24)
        let now = try #require(Timestamps.parse("2026-09-13T10:00:00.000Z"))
        for fixture in fixtures {
            let rating = try #require(Rating(rawValue: fixture.rating))
            let expected = try srs(fixture.next)
            let actual = SRS.schedule(try srs(fixture.prev), rating, now: now)
            let label = "\(fixture.prev.state) + \(fixture.rating)"
            #expect(actual.state == expected.state, "\(label)")
            #expect(actual.interval == expected.interval, "\(label)")
            #expect(abs(actual.easeFactor - expected.easeFactor) < 1e-9, "\(label)")
            #expect(actual.reps == expected.reps, "\(label)")
            #expect(actual.lapses == expected.lapses, "\(label)")
            #expect(abs(actual.due.timeIntervalSince(expected.due)) < 0.001, "\(label)")
        }
    }
}

struct ReviewQueueTests {
    struct Fixture: Decodable {
        struct Row: Decodable {
            let id: String
            let itemId: String?
            let due: Date
        }
        let cards: [Row]
        let order: [String]
    }

    @Test func dealsCardsAcrossItemsLikeTheWeb() throws {
        let fixture: Fixture = try Fixtures.load("review-order")
        let cards = fixture.cards.map { Card.sample(id: $0.id, itemId: $0.itemId, due: $0.due) }
        #expect(ReviewQueue.interleaveByItem(cards).map(\.id) == fixture.order)
    }

    @Test func standingQueuesSkipHiddenItemsAndKeepOrphans() {
        let now = Date(timeIntervalSince1970: 1_800_000_000)
        let past = now.addingTimeInterval(-60)
        var hidden = Item.sample(id: "h")
        hidden.hiddenFromReview = true
        let cards = [
            Card.sample(id: "a", itemId: "h", due: past), Card.sample(id: "b", itemId: "x", due: past),
            Card.sample(id: "o", itemId: nil, due: past),
            Card.sample(id: "later", itemId: "x", due: now.addingTimeInterval(60)),
        ]
        let queue = ReviewQueue(scope: .due, cards: cards, items: [hidden, .sample(id: "x")], now: now)
        #expect(Set(queue.cards.map(\.id)) == ["b", "o"])
        #expect(queue.affectsSchedule)
        #expect(ReviewQueue.dueCount(cards: cards, items: [hidden], now: now) == 2)
    }

    @Test func newScopeAndItemScopeAndCram() {
        let now = Date(timeIntervalSince1970: 1_800_000_000)
        var fresh = Card.sample(id: "n", itemId: "x", due: now)
        fresh.state = .new
        let later = Card.sample(id: "l", itemId: "x", due: now.addingTimeInterval(86_400))
        let cards = [fresh, later]
        #expect(ReviewQueue(scope: .new, cards: cards, items: [], now: now).cards.map(\.id) == ["n"])
        #expect(ReviewQueue(scope: .item("x"), cards: cards, items: [], now: now).cards.isEmpty)
        let cram = ReviewQueue(scope: .item("x"), cards: cards, items: [], cram: true, now: now)
        #expect(cram.cards.map(\.id) == ["n", "l"])
        #expect(!cram.affectsSchedule)
    }

    @Test func aListReviewsItsOwnCardsAndItsItems() {
        let now = Date(timeIntervalSince1970: 1_800_000_000)
        let past = now.addingTimeInterval(-60)
        var hidden = Item.sample(id: "h")
        hidden.hiddenFromReview = true
        let cards = [
            Card.sample(id: "own", itemId: "list", due: past), Card.sample(id: "a", itemId: "x", due: past),
            Card.sample(id: "later", itemId: "x", due: now.addingTimeInterval(60)),
            Card.sample(id: "hidden", itemId: "h", due: past), Card.sample(id: "other", itemId: "y", due: past),
            Card.sample(id: "orphan", itemId: nil, due: past),
        ]
        let scope = ReviewQueue.Scope.list("list", items: ["x", "h"])
        let due = ReviewQueue(scope: scope, cards: cards, items: [hidden], now: now)
        #expect(Set(due.cards.map(\.id)) == ["own", "a"])
        #expect(due.affectsSchedule)
        // All of them is what the list's count says, hidden ones too.
        let all = ReviewQueue(scope: scope, cards: cards, items: [hidden], cram: true, now: now)
        #expect(Set(all.cards.map(\.id)) == ["own", "a", "later", "hidden"])
    }
}

struct DateGroupTests {
    struct Fixture: Decodable {
        struct Group: Decodable {
            let key: String
            let label: String
            let entries: [Date]
        }
        let now: Date
        let groups: [Group]
    }

    @Test func bucketsDatesLikeTheWeb() throws {
        let fixture: Fixture = try Fixtures.load("date-groups")
        let items = fixture.groups.flatMap(\.entries).enumerated().map {
            Item.sample(id: "\($0.offset)", createdAt: $0.element)
        }
        let groups = DateGroup.group(items, now: fixture.now, calendar: Fixtures.utc)
        #expect(groups.map(\.group.key) == fixture.groups.map(\.key))
        #expect(groups.map(\.group.label) == fixture.groups.map(\.label))
        for (actual, expected) in zip(groups, fixture.groups) {
            #expect(actual.items.map(\.createdAt) == expected.entries.sorted(by: >), "group \(expected.key)")
        }
    }
}

struct ItemSortTests {
    struct Fixture: Decodable {
        struct Row: Decodable {
            let id: String
            let title: String
            let createdAt: Date
            let updatedAt: Date
        }
        let items: [Row]
        let createdDesc: [String]
        let createdAsc: [String]
        let updatedDesc: [String]
    }

    @Test func ordersItemsLikeTheWeb() throws {
        let fixture: Fixture = try Fixtures.load("item-sort")
        let items = fixture.items.map {
            Item(id: $0.id, title: $0.title, createdAt: $0.createdAt, updatedAt: $0.updatedAt)
        }
        #expect(items.sorted { ItemSort.compare($0, $1) }.map(\.id) == fixture.createdDesc)
        #expect(
            items.sorted { ItemSort.compare($0, $1, key: .createdAt, descending: false) }.map(\.id)
                == fixture.createdAsc)
        #expect(items.sorted { ItemSort.compare($0, $1, key: .updatedAt) }.map(\.id) == fixture.updatedDesc)
    }
}
