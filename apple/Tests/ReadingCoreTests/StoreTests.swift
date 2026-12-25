import Foundation
import GRDB
import Testing

@testable import ReadingCore

struct StoreTests {
    private func store(_ items: [Item] = [], cards: [Card] = []) throws -> LocalStore {
        let store = try LocalStore.inMemory()
        try store.writer.write { db in
            for item in items { try item.insert(db) }
            for card in cards { try card.insert(db) }
        }
        return store
    }

    @Test func migrationsCreateEveryTable() throws {
        let store = try LocalStore.inMemory()
        let tables = try store.writer.read {
            try String.fetchAll($0, sql: "SELECT name FROM sqlite_master WHERE type = 'table'")
        }
        for name in ["item", "card", "settings", "outbox", "meta", "searchIndex", "searchTerm"] {
            #expect(tables.contains(name), "\(name)")
        }
    }

    @Test func itemsAndCardsRoundTripWithTheirDates() throws {
        let date = Date(timeIntervalSince1970: 1_700_000_000)
        let item = Item(
            id: "a", title: "T", url: "u", notes: "n", createdAt: date, updatedAt: date, baseNotes: "n",
            baseUpdatedAt: "v1")
        let store = try store([item], cards: [Card.sample(id: "c", itemId: "a", due: date)])
        #expect(try store.items() == [item])
        #expect(try store.cards().first?.due == date)
    }

    @Test func searchMatchesPrefixesOfEveryWord() throws {
        let store = try store([
            Item(
                id: "a", title: "Database internals", url: "https://db.example", notes: "storage engines",
                createdAt: .now, updatedAt: .now),
            Item(
                id: "b", title: "Cooking", url: "https://food.example", notes: "pasta", createdAt: .now, updatedAt: .now
            ),
        ])
        #expect(try store.search("data").map(\.itemId) == ["a"])
        #expect(try store.search("stor eng").map(\.itemId) == ["a"])
        #expect(try store.search("data pasta").isEmpty)
        #expect(try store.search("food.example").map(\.itemId) == ["b"])
        #expect(try store.search("").isEmpty)
        #expect(try store.search("\"(*^").isEmpty)
    }

    @Test func searchFindsCardsAndNamesTheirItem() throws {
        var card = Card.sample(id: "c1", itemId: "a")
        card.front = "What is bm25?"
        card.back = "A ranking function"
        let store = try store([.sample(id: "a", title: "Search")], cards: [card])
        let hit = try #require(try store.search("ranking").first)
        #expect(hit.cardId == "c1")
        #expect(hit.itemId == "a")
        #expect(hit.itemTitle == "Search")
        #expect(hit.snippet.contains("ranking"))
    }

    @Test func searchForgivesTyposWhenNothingMatches() throws {
        let store = try store([
            Item(id: "a", title: "Database internals", url: "", notes: "Café notes", createdAt: .now, updatedAt: .now),
            Item(id: "b", title: "Cooking", url: "", notes: "pasta", createdAt: .now, updatedAt: .now),
        ])
        let hit = try #require(try store.search("databsae intenrals").first)
        #expect(hit.itemId == "a")
        #expect(hit.matchedQuery == "database internals")
        #expect(try store.search("Data").first?.matchedQuery == "Data")
        #expect(try store.search("caffe").map(\.itemId) == ["a"])
        #expect(try store.search("databsae pasta").isEmpty)
        #expect(try store.search("zebra").isEmpty)
    }

    @Test func titleMatchesRankAboveNoteMatches() throws {
        let store = try store([
            Item(id: "notes", title: "Other", url: "", notes: "all about swift", createdAt: .now, updatedAt: .now),
            Item(id: "title", title: "Swift", url: "", notes: nil, createdAt: .now, updatedAt: .now),
        ])
        #expect(try store.search("swift").first?.itemId == "title")
    }

    @Test func theIndexFollowsEditsAndDeletes() throws {
        let store = try store([.sample(id: "a", title: "Alpha")], cards: [Card.sample(id: "c", itemId: "a")])
        try store.writer.write { try $0.execute(sql: "UPDATE item SET title = 'Beta' WHERE id = 'a'") }
        #expect(try store.search("alpha").isEmpty)
        #expect(try store.search("beta").count == 1)
        try store.writer.write { _ = try Item.deleteOne($0, key: "a") }
        #expect(try store.search("beta").isEmpty)
    }

    @Test func searchStaysFastAtScale() throws {
        let items = (0..<1_000).map {
            Item(
                id: "i\($0)", title: "Item number \($0)", url: "https://example.com/\($0)",
                notes: String(repeating: "lorem ipsum dolor ", count: 200), createdAt: .now, updatedAt: .now)
        }
        let store = try store(items)
        let start = Date()
        for query in ["lor", "item num", "ipsum dol", "exam"] { _ = try store.search(query) }
        #expect(Date().timeIntervalSince(start) < 0.5)
    }

    @Test func correctingTyposStaysFastWithManyWords() throws {
        // 30,000 different words of letters: a large vocabulary for one person's notes.
        let digits = Array("0123456789abcdefghijklmnop")
        let letters = Array("abcdefghijklmnopqrstuvwxyz")
        let words = (0..<30_000).map { number in
            // Multiplying by a number that shares no factor with 26 scatters them without repeats.
            let scattered = (number * 7_654_321) % 308_915_776
            return String(String(scattered, radix: 26).map { letters[digits.firstIndex(of: $0) ?? 0] })
        }
        let items = (0..<300).map { index in
            Item(
                id: "i\(index)", title: "Item", url: "",
                notes: (words[(index * 100)..<(index * 100 + 100)] + ["database"]).joined(separator: " "),
                createdAt: .now, updatedAt: .now)
        }
        let store = try store(items)
        let start = Date()
        #expect(try store.search("databsae").count == 50)
        // Generous: tests are not optimised, which makes this some fifteen times slower than
        // in the app, and GitHub's machines are slower again.
        #expect(Date().timeIntervalSince(start) < 3)
    }
}
