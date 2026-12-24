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
