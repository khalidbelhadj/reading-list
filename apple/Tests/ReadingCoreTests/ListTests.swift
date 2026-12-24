import Foundation
import ReadingAPI
import Testing

@testable import ReadingCore

/// Lists: local writes, their order, grouping, and syncing them.
@MainActor
struct ListTests {
    private let clock = TestClock()
    private let server = FakeServer()
    private let recorder = Recorder()
    private let library: Library
    private let engine: SyncEngine

    init() throws {
        let store = try LocalStore.inMemory()
        library = Library(store: store, now: clock.now)
        engine = SyncEngine(
            store: store, transport: server.transport, reporter: recorder.reporter, now: clock.now)
    }

    private func sync() async {
        await engine.syncNow()
        library.reload()
    }
    private var outboxKinds: [OutboxKind] { (try? library.store.outbox().map(\.kind)) ?? [] }

    // MARK: Local

    @Test func aListIsNotAnItem() throws {
        let item = library.createItem(url: "https://a.example", title: "A")
        let list = library.createList(title: "Work", adding: [item])
        #expect(library.items.map(\.id) == [item])
        #expect(library.lists.map(\.id) == [list])
        #expect(library.item(list)?.title == "Work")
        #expect(library.lists(of: item).map(\.id) == [list])
    }

    @Test func newListsTakeTheLeastUsedColourAndTheLastPlace() {
        for title in ["One", "Two", "Three"] { library.createList(title: title) }
        #expect(library.lists.map(\.title) == ["One", "Two", "Three"])
        #expect(library.lists.map(\.color) == ["blue", "orange", "green"])
        library.setColor(.blue, ofList: library.lists[1].id)
        library.createList(title: "Four")
        #expect(library.lists.last?.color == "orange")
    }

    @Test func movingAListWritesOnlyThatListAndIsNotAnEdit() throws {
        let ids = ["One", "Two", "Three"].map { library.createList(title: $0) }
        let edited = library.lists.map(\.updatedAt)
        library.moveList(ids[2], to: 0)
        #expect(library.lists.map(\.title) == ["Three", "One", "Two"])
        library.moveList(ids[2], to: 1)
        #expect(library.lists.map(\.title) == ["One", "Three", "Two"])
        library.moveList(ids[0], to: 2)
        #expect(library.lists.map(\.title) == ["Three", "Two", "One"])
        #expect(Set(library.lists.map(\.updatedAt)) == Set(edited))
    }

    @Test func aListsNoteHasCards() {
        let list = library.createList(title: "Biology")
        library.setNotes(list, "Intro\n\n```card id=abcd1234\nFront\n---\nBack\n```\n")
        #expect(library.cards.map(\.itemId) == [list])
        #expect(library.cardCount(for: list) == 1)
    }

    @Test func onlyAnItemGoesInAList() {
        let first = library.createList(title: "One")
        let second = library.createList(title: "Two")
        library.setItem(second, inList: first, true)
        library.setItem("missing", inList: first, true)
        #expect(library.listMembers.isEmpty)
    }

    @Test func deletingAListLeavesItsItemsAndUndoBringsItBack() async throws {
        let item = library.createItem(url: "https://a.example", title: "A")
        let id = library.createList(title: "Work", color: .teal, adding: [item])
        library.setNotes(id, "About work")
        await sync()
        let list = try #require(library.item(id))
        let members = library.memberships(involving: id)
        library.delete(id)
        await sync()
        #expect(library.lists.isEmpty)
        #expect(library.items.map(\.id) == [item])
        #expect(server.memberships.isEmpty)
        library.restore(list, memberships: members)
        await sync()
        #expect(library.lists.first?.notes == "About work")
        #expect(server.items[id]?.isList == true)
        #expect(server.items[id]?.color == "teal")
        #expect(server.items[id]?.position == list.position)
        #expect(server.memberships == [ListMembership(listId: id, itemId: item)])
    }

    @Test func groupsFollowTheListsAndEndWithTheRest() {
        let ids = ["a", "b", "c"].map { library.createItem(url: "https://\($0).example", title: $0) }
        let one = library.createList(title: "One", adding: [ids[0], ids[1]])
        library.createList(title: "Empty")
        library.createList(title: "Two", adding: [ids[0]])
        let sections = ListSection.sections(of: library.items, lists: library.lists, members: library.listMembers)
        #expect(sections.map { $0.list?.title } == ["One", "Empty", "Two", nil])
        #expect(sections.map { Set($0.items.map(\.title)) } == [["a", "b"], [], ["a"], ["c"]])
        library.setItem(ids[1], inList: one, false)
        #expect(library.listMembers[one] == [ids[0]])
    }

    // MARK: Sync

    @Test func aListAndItsItemsReachTheServerInOrder() async {
        let item = library.createItem(url: "https://a.example", title: "A")
        let list = library.createList(title: "Work", adding: [item])
        await sync()
        #expect(server.log.filter { $0 != "pull" } == ["create:\(item)", "create:\(list)", "add:\(list)/\(item)"])
        #expect(server.items[list]?.color == "blue")
        #expect(outboxKinds.isEmpty)
        #expect(library.lists(of: item).map(\.id) == [list])
    }

    @Test func anotherDevicesChangesArrive() async {
        server.put("item", title: "A")
        server.put("list", title: "Work", kind: .list, color: "pink", position: 3)
        server.setMembership("list", "item", true)
        server.setMembership("list", "unknown", true)
        await sync()
        #expect(library.listMembers == ["list": ["item"]])
        #expect(library.lists.first?.listColor == .pink)
        server.setMembership("list", "item", false)
        await sync()
        #expect(library.listMembers.isEmpty)
    }

    @Test func waitingChangesWinOverAPull() async {
        server.put("a", title: "A")
        server.put("b", title: "B")
        server.put("list", title: "Work", kind: .list, color: "pink", position: 1)
        server.setMembership("list", "a", true)
        await sync()
        library.setItem("a", inList: "list", false)
        library.setItem("b", inList: "list", true)
        // The first send fails, so both are still waiting when a pull lands.
        server.fail("membership", with: APIFailure(message: "boom", status: 503))
        await sync()
        #expect(library.listMembers == ["list": ["b"]])
        await sync()
        #expect(server.memberships == [ListMembership(listId: "list", itemId: "b")])
        await engine.stop()
    }

    @Test func addingToAListDeletedElsewhereIsDroppedQuietly() async {
        server.put("item", title: "A")
        server.put("list", title: "Work", kind: .list, color: "pink", position: 1)
        await sync()
        library.setItem("item", inList: "list", true)
        server.remove("list")
        await sync()
        await sync()
        #expect(outboxKinds.isEmpty)
        #expect(library.lists.isEmpty)
        #expect(library.listMembers.isEmpty)
        #expect(recorder.notices.isEmpty)
    }

    @Test func aDuplicateLinkPutsTheExistingItemInTheList() async {
        server.put("existing", title: "Saved earlier", url: "https://dup.example")
        server.put("list", title: "Work", kind: .list, color: "pink", position: 1)
        await sync()
        let id = library.createItem(url: "https://dup.example", title: "")
        library.setItem(id, inList: "list", true)
        await sync()
        await sync()
        #expect(server.memberships == [ListMembership(listId: "list", itemId: "existing")])
        #expect(library.listMembers == ["list": ["existing"]])
    }

    @Test func aListDeletedElsewhereWhileEditedComesBackWhole() async {
        server.put("item", title: "A")
        server.put("list", title: "Work", kind: .list, color: "pink", position: 4)
        server.setMembership("list", "item", true)
        await sync()
        library.setNotes("list", "Written offline")
        server.remove("list")
        await sync()
        await sync()
        let back = server.items["list"]
        #expect(back?.isList == true)
        #expect(back?.color == "pink")
        #expect(back?.position == 4)
        #expect(back?.notes == "Written offline")
        #expect(server.memberships == [ListMembership(listId: "list", itemId: "item")])
        #expect(library.listMembers == ["list": ["item"]])
    }
}
