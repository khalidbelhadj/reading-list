import Foundation
import GRDB
import ReadingAPI
import Testing

@testable import ReadingCore

/// The sync engine against a fake server that follows the real one's rules.
@MainActor
struct SyncTests {
    private let clock = TestClock()
    private let server = FakeServer()
    private let recorder = Recorder()
    private let library: Library
    private let engine: SyncEngine

    init() throws {
        let store = try LocalStore.inMemory()
        library = Library(store: store, now: clock.now)
        // The first retry never comes during a test, however slow the machine.
        engine = SyncEngine(
            store: store, transport: server.transport, reporter: recorder.reporter, firstBackoff: .seconds(100),
            now: clock.now)
    }

    private func sync() async { await engine.syncNow() }
    private var outboxKinds: [OutboxKind] { (try? library.store.outbox().map(\.kind)) ?? [] }

    // MARK: Sending

    @Test func sendsInOrderAndMergesTypingIntoOneRequest() async throws {
        let id = library.createItem(url: "https://a.example", title: "A")
        library.setNotes(id, "h")
        library.setNotes(id, "he")
        library.setNotes(id, "hello")
        await sync()
        #expect(server.log.filter { $0 != "pull" } == ["create:\(id)", "update:\(id):hello:-"])
        #expect(outboxKinds.isEmpty)
        #expect(server.items[id]?.notes == "hello")
        #expect(recorder.states.last == .idle)
    }

    @Test func aPullAfterTheDrainBringsTheServersVersion() async throws {
        let id = library.createItem(url: "https://a.example", title: "")
        await sync()
        server.edit(id, notes: "elsewhere")
        await sync()
        library.reload()
        #expect(library.items.first?.notes == "elsewhere")
        #expect(try library.store.meta("lastPullAt") != nil)
    }

    @Test func aServerErrorKeepsTheOperationAndBacksOff() async throws {
        let id = library.createItem(url: "https://a.example", title: "A")
        server.fail("create", with: APIFailure(message: "boom", status: 503))
        await sync()
        #expect(outboxKinds == [.createItem])
        #expect(try library.store.outbox().first?.attempts == 1)
        #expect(recorder.states.last == .error("boom"))
        #expect(await engine.backoff == .seconds(200))
        await sync()
        #expect(outboxKinds.isEmpty)
        #expect(server.items[id] != nil)
        await engine.stop()
    }

    @Test func aRejectedChangeIsDroppedAndTheServersTruthReturns() async throws {
        let id = library.createItem(url: "https://a.example", title: "A")
        await sync()
        library.update(id, ItemPatch(title: "Bad title"))
        server.fail("update", with: APIFailure(message: "Title too long", status: 400))
        await sync()
        #expect(outboxKinds.isEmpty)
        library.reload()
        #expect(library.items.first?.title == "A")
        #expect(recorder.notices.contains { $0.isError && $0.message.contains("Title too long") })
    }

    @Test func a401RefreshesTheSessionOnceAndRetries() async throws {
        library.createItem(url: "https://a.example", title: "A")
        server.fail("create", with: APIFailure(message: "Unauthorized", status: 401))
        await sync()
        #expect(server.log.contains("refresh"))
        #expect(outboxKinds.isEmpty)
    }

    @Test func aDuplicateLinkMergesNotesIntoTheExistingItem() async throws {
        server.put("existing", title: "Saved earlier", url: "https://dup.example", notes: "old notes")
        await sync()
        let id = library.createItem(url: "https://dup.example", title: "", notes: "my notes")
        await sync()
        await sync()
        library.reload()
        #expect(library.items.map(\.id) == ["existing"])
        #expect(server.items["existing"]?.notes == "old notes\n\nmy notes")
        #expect(server.items[id] == nil)
        #expect(recorder.notices.contains { $0.message == "Already saved: Saved earlier" })
    }

    @Test func deletingSendsTheDelete() async throws {
        let id = library.createItem(url: "https://a.example", title: "A")
        await sync()
        library.delete(id)
        await sync()
        #expect(server.items[id] == nil)
    }

    // MARK: Pull

    @Test func aPullKeepsRowsWithPendingLocalChanges() async throws {
        server.put("a", title: "Server title", url: "u1", notes: "n")
        server.put("b", title: "Other", url: "u2")
        await sync()
        library.update("a", ItemPatch(title: "Local title"))
        let pending = library.createItem(url: "https://pending.example", title: "Pending")
        server.remove("b")
        try await engine.pull()  // the pushes have not happened (yet): the pull must not undo them
        library.reload()
        let ids = Set(library.items.map(\.id))
        #expect(ids == ["a", pending])
        #expect(library.items.first { $0.id == "a" }?.title == "Local title")
    }

    @Test func pendingFlagsSitOnTopOfTheServersOtherFields() async throws {
        server.put("a", title: "Old", url: "u", notes: "n")
        await sync()
        library.toggleStar("a")
        server.edit("a", notes: "changed elsewhere")
        try await engine.pull()
        library.reload()
        #expect(library.items.first?.starred == true)
        #expect(library.items.first?.notes == "changed elsewhere")
    }

    @Test func serverDeletedRowsDisappear() async throws {
        server.put("a", title: "A")
        await sync()
        server.remove("a")
        await sync()
        library.reload()
        #expect(library.items.isEmpty)
    }

    // MARK: Conflicts

    @Test func aStaleNotesEditMergesWithTheServersOnA409() async throws {
        server.put("a", title: "Paper", url: "u", notes: "one\ntwo\nthree")
        await sync()
        library.setNotes("a", "ONE\ntwo\nthree")
        server.edit("a", notes: "one\ntwo\nTHREE")
        await sync()
        library.reload()
        #expect(server.items["a"]?.notes == "ONE\ntwo\nTHREE")
        #expect(library.items.first?.notes == "ONE\ntwo\nTHREE")
        #expect(recorder.notices.contains { $0.message == "Merged changes from another device into Paper" })
        #expect(outboxKinds.isEmpty)
    }

    @Test func overlappingStaleEditsKeepBothVersions() async throws {
        server.put("a", title: "Paper", url: "u", notes: "line")
        await sync()
        library.setNotes("a", "mine")
        server.edit("a", notes: "theirs")
        await sync()
        #expect(server.items["a"]?.notes == "mine\n\ntheirs")
    }

    @Test func aPullMergesImmediatelyWhenTheServerMovedOn() async throws {
        server.put("a", title: "Paper", url: "u", notes: "one\ntwo\nthree")
        await sync()
        library.setNotes("a", "ONE\ntwo\nthree")
        server.edit("a", notes: "one\ntwo\nTHREE")
        try await engine.pull()  // sees the divergence before any push
        library.reload()
        #expect(library.items.first?.notes == "ONE\ntwo\nTHREE")
        #expect(recorder.notices.contains { $0.message.hasPrefix("Merged changes") })
        let pendingNotes = try #require(try library.store.outbox().first?.decoded(ItemPatch.self).notes)
        #expect(pendingNotes == "ONE\ntwo\nTHREE")
    }

    @Test func anEditToAnItemDeletedElsewhereRecreatesIt() async throws {
        server.put("a", title: "Gone soon", url: "https://gone.example", notes: "text")
        await sync()
        library.setNotes("a", "text, edited")
        server.remove("a")
        await sync()
        #expect(server.items["a"]?.notes == "text, edited")
        library.reload()
        #expect(library.items.map(\.id) == ["a"])
        #expect(recorder.notices.contains { $0.message == "Restored Gone soon, which was deleted on another device" })
    }
}

@MainActor
struct RatingUndoTests {
    private let clock = TestClock()
    private let server = FakeServer()
    private let library: Library
    private let engine: SyncEngine

    init() throws {
        let store = try LocalStore.inMemory()
        library = Library(store: store, now: clock.now)
        engine = SyncEngine(store: store, transport: server.transport, now: clock.now)
        library.createItem(url: "u", title: "T", notes: "```card id=aaaa1111\nQ\n---\nA\n```")
        _ = server.put(library.items[0].id)
        _ = try? library.store.transaction { try OutboxEntry.deleteAll($0) }
    }

    @Test func aHeldRatingIsWrittenAtOnceButNotSent() async throws {
        let before = try #require(library.cards.first)
        let receipt = try #require(library.rate(cardId: "aaaa1111", rating: .good, affectsSchedule: true, hold: true))
        #expect(library.cards.first?.srs != before.srs)
        #expect(try library.store.outbox().map(\.kind) == [.rateCard])
        await engine.syncNow()
        #expect(!server.log.contains { $0.hasPrefix("rate") })
        library.release(receipt)
        await engine.syncNow()
        #expect(server.log.contains { $0.hasPrefix("rate") })
        #expect(try library.store.outbox().isEmpty)
    }

    @Test func undoRestoresTheScheduleAndDropsTheRating() async throws {
        let before = try #require(library.cards.first)
        let receipt = try #require(library.rate(cardId: "aaaa1111", rating: .again, affectsSchedule: true, hold: true))
        #expect(library.undoRating(receipt))
        #expect(library.cards.first == before)
        #expect(try library.store.outbox().isEmpty)
        await engine.syncNow()
        #expect(!server.log.contains { $0.hasPrefix("rate") })
    }

    @Test func undoAfterReleaseIsRefused() throws {
        let receipt = try #require(library.rate(cardId: "aaaa1111", rating: .good, affectsSchedule: true, hold: true))
        library.release(receipt)
        #expect(!library.undoRating(receipt))
    }

    @Test func anUnreleasedRatingSurvivesAsAnOrdinaryOutboxEntry() throws {
        library.rate(cardId: "aaaa1111", rating: .good, affectsSchedule: true, hold: true)
        // A relaunched process starts with no holds, so the entry is sendable.
        #expect(RatingHolds().filter(try library.store.outbox()).count == 1)
        #expect(try library.store.sendableOutbox().isEmpty)
    }
}
