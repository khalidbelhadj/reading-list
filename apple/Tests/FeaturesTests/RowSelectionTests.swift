import DesignKit
import Testing

@testable import Features
@testable import ReadingCore

@Suite("Choosing several rows")
struct RowSelectionTests {
    private let rows = ["a", "b", "c", "d"].map { RowSelection.Row(id: $0, itemId: $0, group: "all") }

    @Test func commandClickAddsToTheHighlightedRowAndTakesAway() {
        var selection = RowSelection()
        selection.toggle(rows[2], in: .sidebar, among: rows, current: rows[0])
        #expect(selection.itemIds == ["a", "c"])
        selection.toggle(rows[0], in: .sidebar, among: rows, current: rows[0])
        #expect(selection.itemIds == ["c"])
        selection.toggle(rows[2], in: .sidebar, among: rows, current: nil)
        #expect(selection.isEmpty)
    }

    @Test func shiftClickTakesTheRangeFromTheRowClickedLast() {
        var selection = RowSelection()
        selection.toggle(rows[2], in: .page, among: rows, current: nil)
        selection.extend(to: rows[3], in: .page, among: rows, current: nil)
        #expect(selection.itemIds == ["c", "d"])
        // From the same row, the other way.
        selection.extend(to: rows[0], in: .page, among: rows, current: nil)
        #expect(selection.itemIds == ["a", "b", "c"])
    }

    @Test func oneAtATimeInTheSidebarOrThePage() {
        var selection = RowSelection()
        selection.toggle(rows[1], in: .page, among: rows, current: nil)
        selection.toggle(rows[3], in: .sidebar, among: rows, current: nil)
        #expect(!selection.isActive(in: .page))
        #expect(selection.itemIds == ["d"])
    }

    @Test func anItemListedTwiceCountsOnce() {
        let copies = ["starred-a", "a"].map { RowSelection.Row(id: $0, itemId: "a", group: $0) }
        var selection = RowSelection()
        selection.toggle(copies[0], in: .sidebar, among: copies, current: nil)
        selection.toggle(copies[1], in: .sidebar, among: copies, current: nil)
        #expect(selection.rows.count == 2)
        #expect(selection.itemIds == ["a"])
    }

    @Test func neighboursJoinInsideOneGroupOnly() {
        let other = RowSelection.Row(id: "e", itemId: "e", group: "other")
        var selection = RowSelection()
        selection.toggle(rows[2], in: .sidebar, among: rows + [other], current: nil)
        selection.extend(to: other, in: .sidebar, among: rows + [other], current: nil)
        #expect(selection.join("c", in: .sidebar) == SelectionJoin(below: true))
        #expect(selection.join("d", in: .sidebar) == SelectionJoin(above: true))
        #expect(selection.join("e", in: .sidebar) == SelectionJoin())
    }

    @Test func aRowThatLeavesTheListIsNotChosen() {
        var selection = RowSelection()
        selection.extend(to: rows[2], in: .sidebar, among: rows, current: rows[0])
        selection.keep([rows[0], rows[3]], in: .sidebar)
        #expect(selection.itemIds == ["a"])
        selection.keep([], in: .sidebar)
        #expect(selection == RowSelection())
    }
}

#if os(macOS)
    @MainActor
    @Suite("Acting on several items")
    struct SeveralItemsTests {
        private let model = AppModel(core: AppCore())
        private let library: Library
        private let items: [String]
        private let list: String

        init() throws {
            library = Library(store: try LocalStore.inMemory())
            items = ["A", "B", "C"].map { [library] in library.createItem(url: "https://\($0).example", title: $0) }
            list = library.createList(title: "Work", adding: [items[0]])
            model.core.library = library
        }

        private func target(_ destination: RowDestination) -> RowDrag.Target {
            RowDrag.Target(destination: destination, place: .sidebar)
        }

        @Test func aDropIsOfferedOnlyWhenItChangesSomething() {
            #expect(model.offer(items, on: .list(list)) == .into)
            #expect(model.offer([items[0]], on: .list(list)) == nil)
            #expect(model.offer(items, on: .starred) == .into)
            model.set(.starred, of: items, to: true)
            #expect(model.offer(items, on: .starred) == nil)
        }

        @Test func aDropAddsThemAllAndLeavesTheirOtherLists() {
            let other = library.createList(title: "Other")
            #expect(model.drop(items, on: target(.list(other))))
            #expect(library.listMembers[other] == Set(items))
            #expect(library.lists(of: items[0]).map(\.title) == ["Work", "Other"])
            #expect(model.drop(items, on: target(.starred)))
            #expect(library.items.filter(\.starred).count == 3)
        }

        @Test func aDraggedListGoesBesideAnother() {
            let other = library.createList(title: "Other")
            #expect(model.offer([other], on: .list(list)) == .beside)
            #expect(model.offer([other], on: .list(other)) == nil)
            #expect(model.offer([other], on: .starred) == nil)
            #expect(model.drop([other], on: RowDrag.Target(destination: .list(list), place: .sidebar, edge: .top)))
            #expect(library.lists.map(\.title) == ["Other", "Work"])
        }

        @Test func aMixedSelectionIsStarredBeforeItIsUnstarred() {
            model.toggleStar(items[1])
            model.toggle(.starred, of: items)
            #expect(model.allHave(.starred, items))
            model.toggle(.starred, of: items)
            #expect(library.items.allSatisfy { !$0.starred })
        }

        @Test func deletingSeveralAndPuttingThemBack() {
            let deleted = library.snapshot(of: Array(items.prefix(2)))
            model.delete(Array(items.prefix(2)))
            #expect(library.items.map(\.id) == [items[2]])
            model.restore(deleted)
            #expect(Set(library.items.map(\.id)) == Set(items))
            #expect(library.listMembers[list] == [items[0]])
        }

        @Test func thePickerTicksAListTheyAreAllIn() {
            #expect(model.listPickerRows(for: items, query: "").map(\.isChecked) == [false])
            model.toggle(items, inList: list)
            #expect(model.listPickerRows(for: items, query: "").map(\.isChecked) == [true])
            model.toggle(items, inList: list)
            #expect(library.listMembers[list]?.isEmpty != false)
        }
    }
#endif
