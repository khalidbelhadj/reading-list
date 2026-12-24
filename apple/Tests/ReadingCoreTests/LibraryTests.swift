import Foundation
import Testing

@testable import ReadingCore

/// Every write lands in the database and the outbox together, in the shape
/// docs/sync.md describes.
@MainActor
struct LibraryTests {
    private let clock = TestClock()

    private func library() throws -> Library {
        Library(store: try LocalStore.inMemory(), now: clock.now)
    }

    private func outbox(_ library: Library) throws -> [OutboxEntry] { try library.store.outbox() }

    @Test func createItemReturnsAtOnceAndQueuesACreate() throws {
        let library = try library()
        let id = library.createItem(url: " https://example.com/a ", title: "", notes: nil)
        #expect(id == id.lowercased())
        #expect(library.items.map(\.id) == [id])
        #expect(library.items.first?.url == "https://example.com/a")
        let entry = try #require(try outbox(library).first)
        #expect(entry.kind == .createItem)
        #expect(entry.entityId == id)
        let payload = try entry.decoded(CreateItemPayload.self)
        #expect(payload == CreateItemPayload(id: id, url: "https://example.com/a", title: "", notes: nil))
    }

    @Test func addingALinkToANoteQueuesItWithATitleRefresh() throws {
        let library = try library()
        let id = library.createItem(url: "")
        library.update(id, ItemPatch(url: "https://example.com/page"))
        #expect(library.items.first?.url == "https://example.com/page")
        let entry = try #require(try outbox(library).last)
        #expect(entry.kind == .updateItem)
        #expect(try entry.decoded(ItemPatch.self) == ItemPatch(url: "https://example.com/page", refreshTitle: true))
    }

    @Test func changingTheLinkDropsTheOldFavicon() throws {
        var item = Item(
            id: "a", url: "https://old.example", faviconUrl: "https://old.example/icon.png", createdAt: Date(),
            updatedAt: Date())
        ItemPatch(url: "https://old.example").apply(to: &item, now: Date())
        #expect(item.faviconUrl == "https://old.example/icon.png")
        ItemPatch(url: "https://new.example").apply(to: &item, now: Date())
        #expect(item.faviconUrl == nil)
    }

    @Test func restoringADeletedItemBringsBackItsCardsAndSchedule() throws {
        let library = try library()
        let id = library.createItem(
            url: "https://example.com", title: "T", notes: "```card id=aaaa1111\nQ\n---\nA\n```")
        library.toggleStar(id)
        library.rate(cardId: "aaaa1111", rating: .good, affectsSchedule: true)
        let item = try #require(library.items.first)
        let cards = library.cards
        library.delete(id)
        #expect(library.items.isEmpty && library.cards.isEmpty)
        library.restore(item, cards: cards)
        #expect(library.items.first?.id == id)
        #expect(library.items.first?.starred == true)
        #expect(library.cards.first?.srs == cards.first?.srs)
        let kinds = try outbox(library).map(\.kind)
        #expect(kinds.contains(.createItem))
    }

    @Test func settingNotesNormalisesIdsAndReconcilesCards() throws {
        let library = try library()
        let id = library.createItem(url: "https://example.com", title: "T")
        library.setNotes(id, "Intro\n```card\nQ one\n---\nA one\n```\n```card id=keep0001\nQ two\n---\nA two\n```")
        let notes = try #require(library.items.first?.notes)
        let parsed = CardFormat.parse(notes)
        #expect(parsed.count == 2)
        #expect(parsed.allSatisfy { $0.id != nil })
        #expect(Set(library.cards.map(\.id)) == Set(parsed.compactMap(\.id)))
        #expect(library.cardCount(for: id) == 2)
        let entry = try #require(try outbox(library).last)
        #expect(entry.kind == .updateItem)
        #expect(try entry.decoded(ItemPatch.self) == ItemPatch(notes: notes))
    }

    @Test func editingANoteKeepsTheCardsSchedule() throws {
        let library = try library()
        let id = library.createItem(url: "u", title: "T", notes: "```card id=aaaa1111\nQ\n---\nA\n```")
        library.rate(cardId: "aaaa1111", rating: .good, affectsSchedule: true)
        let scheduled = try #require(library.cards.first)
        #expect(scheduled.state == .review)
        library.setNotes(id, "```card id=aaaa1111\nQ edited\n---\nA\n```\n\n```card id=bbbb2222\nNew\n---\nCard\n```")
        let edited = try #require(library.cards.first { $0.id == "aaaa1111" })
        #expect(edited.front == "Q edited")
        #expect(edited.srs == scheduled.srs)
        #expect(library.cards.count == 2)
        library.setNotes(id, "no cards now")
        #expect(library.cards.isEmpty)
    }

    @Test func flagsSendOnlyTheChangedField() throws {
        let library = try library()
        let id = library.createItem(url: "u", title: "T")
        library.toggleStar(id)
        library.setRead(id, true)
        library.setHiddenFromReview(id, true)
        let patches = try outbox(library).dropFirst().map { try $0.decoded(ItemPatch.self) }
        #expect(patches == [ItemPatch(starred: true), ItemPatch(read: true), ItemPatch(hiddenFromReview: true)])
        let item = try #require(library.items.first)
        #expect(item.starred && item.read && item.hiddenFromReview)
        #expect(item.readAt != nil)
    }

    @Test func changingTheUrlOfAPlaceholderTitleAsksForANewTitle() throws {
        let library = try library()
        let id = library.createItem(url: "https://old.example", title: "")
        library.update(id, ItemPatch(url: "https://new.example"))
        let patch = try #require(try outbox(library).last?.decoded(ItemPatch.self))
        #expect(patch.refreshTitle == true)
        #expect(patch.url == "https://new.example")
    }

    @Test func ratingMovesTheScheduleAtOnceAndQueuesTheRating() throws {
        let library = try library()
        let id = library.createItem(url: "u", title: "T", notes: "```card id=aaaa1111\nQ\n---\nA\n```")
        _ = id
        let before = try #require(library.cards.first)
        library.rate(cardId: "aaaa1111", rating: .good, affectsSchedule: true)
        let after = try #require(library.cards.first)
        let expected = SRS.schedule(before.srs, .good, now: clock.date)
        #expect(after.srs == expected)
        #expect(after.lastReviewedAt == clock.date)
        let entry = try #require(try outbox(library).last)
        #expect(entry.kind == .rateCard)
        #expect(try entry.decoded(RateCardPayload.self) == RateCardPayload(rating: .good, affectsSchedule: true))
    }

    @Test func cramRatingsLeaveTheScheduleAlone() throws {
        let library = try library()
        library.createItem(url: "u", title: "T", notes: "```card id=aaaa1111\nQ\n---\nA\n```")
        let before = try #require(library.cards.first)
        library.rate(cardId: "aaaa1111", rating: .easy, affectsSchedule: false)
        #expect(library.cards.first == before)
        let payload = try #require(try outbox(library).last?.decoded(RateCardPayload.self))
        #expect(!payload.affectsSchedule)
    }

    @Test func deleteDropsEditsButKeepsTheCreate() throws {
        let library = try library()
        let id = library.createItem(url: "u", title: "T", notes: "```card id=aaaa1111\nQ\n---\nA\n```")
        library.toggleStar(id)
        library.rate(cardId: "aaaa1111", rating: .good, affectsSchedule: true)
        library.delete(id)
        #expect(library.items.isEmpty && library.cards.isEmpty)
        #expect(try outbox(library).map(\.kind) == [.createItem, .deleteItem])
    }

    @Test func makeCardAppendsABlockToTheNotes() throws {
        let library = try library()
        let id = library.createItem(url: "u", title: "T", notes: "Some notes")
        let cardId = library.makeCard(in: id, front: "Q", back: "A")
        #expect(library.cards.map(\.id) == [cardId])
        #expect(library.items.first?.notes == "Some notes\n\n```card id=\(cardId)\nQ\n---\nA\n```\n")
    }

    @Test func settingsKeepUnknownKeysAndSendOnlyChanges() throws {
        let library = try library()
        library.updateSettings { $0.sounds = false }
        #expect(!library.settings.sounds)
        let changes = try #require(try outbox(library).last?.decoded([String: JSONValue].self))
        #expect(changes == ["sounds": .bool(false)])
        library.updateSettings { $0.sidebar.groupBy = .list }
        let sidebarChanges = try #require(try outbox(library).last?.decoded([String: JSONValue].self))
        #expect(sidebarChanges == ["sidebarGroupBy": .string("list")])
        let blob = #"{"theme":"dark","mathsRuns":[{"at":"x"}],"showOpenTabs":false}"#
        let settings = Settings(json: try JSONDecoder().decode([String: JSONValue].self, from: Data(blob.utf8)))
        #expect(settings.theme == .dark)
        #expect(settings.extras["showOpenTabs"] == .bool(false))
        #expect(settings.json["mathsRuns"] != nil)
    }

    @Test func searchSeesWritesImmediately() throws {
        let library = try library()
        let id = library.createItem(url: "u", title: "Quantum computing")
        #expect(library.search("quan").first?.itemId == id)
    }
}

struct OutboxMergeTests {
    private func entry(_ kind: OutboxKind, _ id: String, _ patch: ItemPatch = ItemPatch()) throws -> OutboxEntry {
        try OutboxEntry(kind: kind, entityId: id, payload: patch, now: .now)
    }

    @Test func consecutiveUpdatesForOneItemMerge() throws {
        let entries = [
            try entry(.updateItem, "a", ItemPatch(title: "one", notes: "n1", baseUpdatedAt: "v1")),
            try entry(.updateItem, "a", ItemPatch(notes: "n2", starred: true)),
            try entry(.updateItem, "a", ItemPatch(title: "three")),
            try entry(.updateItem, "b", ItemPatch(title: "other")),
        ]
        let merged = try #require(try OutboxEntry.mergedRun(entries))
        #expect(merged.run.count == 3)
        #expect(merged.patch.title == "three")
        #expect(merged.patch.notes == "n2")
        #expect(merged.patch.starred == true)
        #expect(merged.patch.baseUpdatedAt == "v1")
    }

    @Test func aDifferentOperationEndsTheRun() throws {
        let entries = [
            try entry(.updateItem, "a", ItemPatch(title: "one")),
            try entry(.deleteItem, "a"),
            try entry(.updateItem, "a", ItemPatch(title: "two")),
        ]
        #expect(try OutboxEntry.mergedRun(entries)?.run.count == 1)
        #expect(try OutboxEntry.mergedRun([entries[1]]) == nil)
    }
}

@Suite("Date sections")
struct DateSectionTests {
    @Test func sectionsFollowTheOrderGiven() {
        let now = Date(timeIntervalSince1970: 1_800_000_000)
        let hour: TimeInterval = 3600
        let items = [
            Item.sample(id: "a", createdAt: now.addingTimeInterval(-hour)),
            Item.sample(id: "b", createdAt: now.addingTimeInterval(-2 * hour)),
            Item.sample(id: "c", createdAt: now.addingTimeInterval(-40 * 24 * hour)),
        ]
        let sections = DateGroup.sections(of: items, key: .createdAt, now: now, calendar: Fixtures.utc)
        #expect(sections.map(\.items.count) == [2, 1])
        #expect(sections.first?.group.key == "today")
        #expect(sections.map { $0.items.map(\.id) } == [["a", "b"], ["c"]])
    }
}
