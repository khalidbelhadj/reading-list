import DesignKit
import Foundation
import Testing

@testable import Features
@testable import ReadingCore

private func item(_ id: String, _ title: String, url: String = "", updated: TimeInterval = 0) -> Item {
    let date = Date(timeIntervalSince1970: 1_700_000_000 + updated)
    return Item(id: id, title: title, url: url, createdAt: date, updatedAt: date)
}

@Suite("Palette results")
struct PaletteResultsTests {
    private let library = [
        item("1", "Two Ways To Do Dynamic Dispatch", url: "https://youtube.com/watch?v=1", updated: 1),
        item("2", "Linux Container Primitives", url: "https://youtube.com/watch?v=2", updated: 3),
        item("3", "A systematic review of fuzzing", url: "https://arxiv.org/abs/3", updated: 2),
    ]

    @Test func aLeadingPrefixPicksTheMode() {
        #expect(PaletteResults.parse(">new") == (.commands, "new"))
        #expect(PaletteResults.parse("/vtable") == (.search, "vtable"))
        #expect(PaletteResults.parse("plain") == (.items, "plain"))
        #expect(PaletteResults.parse(">") == (.commands, ""))
    }

    @Test func emptyQueryListsRecentItemsNewestFirst() {
        let sections = PaletteResults.itemSections(library, query: "")
        #expect(sections.first?.title == "Recent")
        #expect(sections.first?.rows.map(\.id) == ["2", "3", "1"])
    }

    @Test func titleMatchesAreHighlighted() {
        let rows = PaletteResults.itemSections(library, query: "two").first?.rows ?? []
        #expect(rows.first?.id == "1")
        #expect(rows.first?.matches == [0..<3])
    }

    @Test func domainsMatchToo() {
        let rows = PaletteResults.itemSections(library, query: "arxiv").first?.rows ?? []
        #expect(rows.map(\.id) == ["3"])
        #expect(rows.first?.detail == "arxiv.org")
        #expect(rows.first?.matches == [])
    }

    @Test func nothingMatchingGivesNoRows() {
        #expect(PaletteResults.itemSections(library, query: "zzzz").first?.rows.isEmpty == true)
    }

    @Test func aMistypedTitleOrDomainIsStillFound() {
        let swapped = PaletteResults.itemSections(library, query: "dipsatch").first?.rows ?? []
        #expect(swapped.map(\.id) == ["1"])
        #expect(swapped.first?.matches == [23..<31])
        #expect(PaletteResults.itemSections(library, query: "arxvi").first?.rows.map(\.id) == ["3"])
    }

    @Test func searchRowsGroupUnderTheirItemAndHighlightTheWords() {
        let results = [
            SearchResult(
                itemId: "1", cardId: nil, itemTitle: "Dynamic Dispatch", snippet: "a **vtable** pointer, the C++ way",
                matchedQuery: "vtable"),
            SearchResult(
                itemId: "2", cardId: "c", itemTitle: "Firecracker", snippet: "The vtable of the device model",
                matchedQuery: "vtable"),
            SearchResult(
                itemId: "1", cardId: "d", itemTitle: "Dynamic Dispatch", snippet: "What is a `vtable`?",
                matchedQuery: "vtable"),
        ]
        let sections = PaletteResults.searchSections(results)
        #expect(sections.map(\.title) == ["Dynamic Dispatch", "Firecracker"])
        #expect(sections.first?.rows.count == 2)
        #expect(sections.first?.rows.first?.title == "a vtable pointer, the C++ way")
        #expect(sections.first?.rows.first?.matches == [2..<8])
    }
}

@MainActor
@Suite("Commands")
struct CommandListTests {
    @Test func idsAreUnique() {
        let ids = AppCommands.all.map(\.id)
        #expect(Set(ids).count == ids.count)
    }

    @Test func shortcutsDoNotClash() {
        let shortcuts = AppCommands.all.compactMap(\.shortcut?.display)
        #expect(Set(shortcuts).count == shortcuts.count)
    }

    @Test func theCommandsTheSpecNamesExist() {
        let ids = Set(AppCommands.all.map(\.id))
        for id in [
            "go-to-item", "command-palette", "search-notes", "toggle-sidebar", "open-link", "copy-link",
            "chat-with-claude", "review", "review-item", "new-item", "settings", "shortcuts", "sign-out",
        ] {
            #expect(ids.contains(id), "missing command \(id)")
        }
    }

    @Test func commandSectionsGroupWhenEmptyAndRankWhenTyped() {
        let commands = AppCommands.all
        let grouped = PaletteResults.commandSections(commands, query: "")
        #expect(grouped.first?.title == "Item")
        let ranked = PaletteResults.commandSections(commands, query: "sidebar")
        #expect(ranked.first?.rows.first?.id == "toggle-sidebar" || ranked.first?.rows.first?.id == "search")
        #expect(ranked.first?.rows.first { $0.id == "toggle-sidebar" }?.shortcut == "⌘⌥S")
    }
}
