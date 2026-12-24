import DesignKit
import Foundation
import Testing

@testable import Features
@testable import ReadingCore

private func list(_ id: String, _ title: String) -> Item {
    Item(
        id: id, title: title, createdAt: Date(timeIntervalSince1970: 0), updatedAt: Date(timeIntervalSince1970: 0),
        kind: .list, color: "teal", position: 1)
}

@Suite("List picker")
struct ListPickerResultsTests {
    private let lists = [list("1", "Storage engines"), list("2", "Work"), list("3", "Weekend")]

    @Test func everyListShowsInItsOrderWithTheItemsTicked() {
        let rows = ListPickerResults.rows(lists: lists, chosen: ["2"], query: " ")
        #expect(rows.map(\.id) == ["1", "2", "3"])
        #expect(rows.map(\.isChecked) == [false, true, false])
        #expect(rows.allSatisfy { $0.dot != nil })
    }

    @Test func typingFindsListsAndOffersANewOneLast() {
        let rows = ListPickerResults.rows(lists: lists, chosen: [], query: "wee")
        #expect(rows.first?.id == "3")
        #expect(rows.last?.id == ListPickerResults.createId)
        #expect(rows.last?.title == "New list “wee”")
    }

    @Test func aNameThatExistsIsNotOfferedAgain() {
        let rows = ListPickerResults.rows(lists: lists, chosen: [], query: "work")
        #expect(rows.map(\.id) == ["2"])
    }
}

@MainActor
@Suite("Folded groups")
struct ListsStateTests {
    @Test func foldingIsRememberedOnThisDevice() throws {
        let name = "lists-state-\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: name))
        defer { defaults.removePersistentDomain(forName: name) }
        let state = ListsState(defaults: defaults)
        state.fold("sidebar.starred", true)
        state.fold("page.no-list", true)
        state.fold("page.no-list", false)
        let reopened = ListsState(defaults: defaults)
        #expect(reopened.isFolded("sidebar.starred"))
        #expect(!reopened.isFolded("page.no-list"))
        #expect(!reopened.isFolded("page.starred"))
    }
}

@Suite("Lists in the palette and the keys")
struct ListCommandsTests {
    @Test func goToItemFindsAListWithItsDot() {
        let rows = PaletteResults.itemSections([list("1", "Storage engines")], query: "stor").first?.rows ?? []
        #expect(rows.map(\.id) == ["1"])
        #expect(rows.first?.dot != nil)
        #expect(rows.first?.detail == "List")
    }

    @Test func leftAndRightFoldAndUnfold() {
        #expect(ListKey(key: .leftArrow, characters: "", modifiers: [.numericPad, .function]) == .fold)
        #expect(ListKey(key: .rightArrow, characters: "", modifiers: []) == .unfold)
        #expect(ListKey(key: .leftArrow, characters: "", modifiers: .command) == nil)
        #expect(ListKey.step(.fold, in: [1, 2], from: 1) == nil)
    }

    @MainActor
    @Test func addToListHasAShortcutOfItsOwn() {
        let shortcuts = AppCommands.all.compactMap { $0.shortcut?.encoded }
        #expect(shortcuts.filter { $0 == "cmd+shift+a" }.count == 1)
    }
}

/// What the screens ask of the model: groups, drops and undo.
@MainActor
@Suite("Lists on screen")
struct ListsOnScreenTests {
    private let model = AppModel(core: AppCore())
    private let library: Library
    private let item: String
    private let ids: [String]

    init() throws {
        library = Library(store: try LocalStore.inMemory())
        item = library.createItem(url: "https://a.example", title: "A")
        ids = ["One", "Two", "Three"].map { [library] in library.createList(title: $0) }
        model.core.library = library
    }

    @Test func droppingAnItemAddsItAndLeavesItsOtherLists() {
        #expect(model.drop(item, onList: ids[0], after: false))
        #expect(model.drop(item, onList: ids[1], after: true))
        #expect(library.lists(of: item).map(\.title) == ["One", "Two"])
        #expect(!model.drop(item, onList: ids[1], after: false))
    }

    @Test func droppingAListPutsItBeforeOrAfter() {
        model.drop(ids[2], onList: ids[0], after: false)
        #expect(library.lists.map(\.title) == ["Three", "One", "Two"])
        model.drop(ids[2], onList: ids[0], after: true)
        #expect(library.lists.map(\.title) == ["One", "Three", "Two"])
        #expect(!model.drop(ids[0], onList: ids[0], after: true))
    }

    @Test func theMenuMovesAListOnePlaceAndStopsAtTheEnds() {
        #expect(!model.canMoveList(ids[0], by: -1))
        model.moveList(ids[0], by: 1)
        #expect(library.lists.map(\.title) == ["Two", "One", "Three"])
        #expect(!model.canMoveList(ids[2], by: 1))
    }

    @Test func aDraggedListLandsBesideItsNeighbourThoughTheOthersChanged() {
        // Dragged below Two while another device deleted One.
        model.library?.delete(ids[0])
        model.moveList(ids[2], asIn: [ids[0], ids[2], ids[1]])
        #expect(library.lists.map(\.title) == ["Three", "Two"])
        model.moveList(ids[2], asIn: [ids[0], ids[1], ids[2]])
        #expect(library.lists.map(\.title) == ["Two", "Three"])
    }

    @Test func groupingByListShowsAnItemInEachAndEmptyListsToo() {
        library.updateSettings { $0.page.groupBy = .list }
        model.toggle(item, inList: ids[0])
        model.toggle(item, inList: ids[1])
        let loose = library.createItem(url: "https://b.example", title: "B")
        let groups = model.groups(of: library.items, in: .page, everything: "Items")
        #expect(groups.map(\.title) == ["One", "Two", "Three", "No list"])
        #expect(groups.map { $0.items.map(\.id) } == [[item], [item], [], [loose]])
        #expect(Set(groups.flatMap { group in group.items.map(group.rowId) }).count == 3)
    }

    @Test func aListCountsItsOwnCardsAndItsItems() throws {
        library.setNotes(ids[0], "```card id=aaaaaaaa\nQ\n---\nA\n```\n")
        library.setNotes(item, "```card id=bbbbbbbb\nQ\n---\nA\n```\n")
        library.setItem(item, inList: ids[0], true)
        let shown = try [ids[0], item, ids[1]].map { model.cardCount(shownFor: try #require(library.item($0))) }
        #expect(shown == [2, 1, 0])
    }

    @Test func starredListsComeBeforeStarredItems() {
        model.toggleStar(item)
        model.toggleStar(ids[2])
        #expect(model.starredItems(in: .sidebar).map(\.id) == [ids[2], item])
        #expect(model.recentItems(in: .sidebar).map(\.id) == [item])
    }

    @Test func theSidebarAndAllItemsAreShownTheirOwnWay() {
        library.setRead(item, true)
        library.updateSettings {
            $0.sidebar.showRead = true
            $0.sidebar.groupBy = .none
        }
        #expect(model.recentItems(in: .sidebar).map(\.id) == [item])
        #expect(model.recentItems(in: .page).isEmpty)
        #expect(model.listOptions(in: .page).groupBy == .day)
    }

    #if os(macOS)
        @Test func searchingTheSidebarKeepsOnlyItsMatchingRows() {
            library.updateSettings { $0.sidebar.groupBy = .list }
            library.createItem(url: "https://b.example", title: "Quantum computing")
            model.toggle(item, inList: ids[0])
            model.expanded("no-list", in: .sidebar).wrappedValue = false
            let found = SidebarContent(model: model, unabridged: [], query: "quantum")
            #expect(found.groups.map(\.id) == ["no-list"])
            // Folded, but a search looks inside; the pages are not matches.
            #expect(found.entries.count == 1)
            // A list's own name finds it.
            let byName = SidebarContent(model: model, unabridged: [], query: "Three")
            #expect(byName.groups.map(\.id) == ["list-\(ids[2])"])
            #expect(SidebarContent(model: model, unabridged: [], query: "zzz").isEmpty)
            model.expanded("no-list", in: .sidebar).wrappedValue = true
        }

        @Test func hoveringSaysWhatADropWouldDo() {
            model.rowDragged(.item(item), .initial)
            #expect(model.dropPreview(onList: ids[0], fraction: 0.9) == .add)
            library.setItem(item, inList: ids[0], true)
            #expect(model.dropPreview(onList: ids[0], fraction: 0.9) == nil)
            model.rowDragged(.item(ids[1]), .active)
            #expect(model.dropPreview(onList: ids[0], fraction: 0.2) == .before)
            #expect(model.dropPreview(onList: ids[0], fraction: 0.8) == .after)
            #expect(model.dropPreview(onList: ids[1], fraction: 0.8) == nil)
            model.rowDragged(.item(ids[1]), .ended(.move))
            #expect(model.dropPreview(onList: ids[0], fraction: 0.2) == nil)
        }
    #endif
}
