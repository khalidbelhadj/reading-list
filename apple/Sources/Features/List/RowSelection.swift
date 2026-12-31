import CoreGraphics
import DesignKit

/// The rows chosen with ⌘-click and shift-click, in the sidebar or in All items: one of them
/// at a time. Empty while nothing was chosen that way, whatever page is open.
struct RowSelection: Equatable {
    /// A row and the item it shows. An item can be listed more than once, so rows have ids of their own.
    struct Row: Hashable {
        let id: String
        let itemId: String
        /// The group it is under: highlights join only inside one.
        let group: String
    }

    private(set) var place: ListPlace?
    /// In the order shown.
    private(set) var rows: [Row] = []
    /// The row clicked last, where a shift-click counts from.
    private(set) var anchor: Row?
    /// How each chosen row's highlight meets its neighbours'.
    private var joins: [String: SelectionJoin] = [:]

    var isEmpty: Bool { rows.isEmpty }

    /// The chosen row to ask about them all from: the one clicked last.
    var focus: Row? { anchor.flatMap { rows.contains($0) ? $0 : nil } ?? rows.last }

    /// Each item once, though two of its rows are chosen.
    var itemIds: [String] {
        var seen = Set<String>()
        return rows.map(\.itemId).filter { seen.insert($0).inserted }
    }

    func isActive(in place: ListPlace) -> Bool { !isEmpty && self.place == place }

    func contains(_ id: String, in place: ListPlace) -> Bool {
        self.place == place && rows.contains { $0.id == id }
    }

    func join(_ id: String, in place: ListPlace) -> SelectionJoin {
        self.place == place ? joins[id] ?? SelectionJoin() : SelectionJoin()
    }

    /// ⌘-click. The first one keeps `current`, the row already highlighted.
    mutating func toggle(_ row: Row, in place: ListPlace, among visible: [Row], current: Row?) {
        var chosen = Set(isActive(in: place) ? rows : current.map { [$0] } ?? [])
        if chosen.remove(row) == nil { chosen.insert(row) }
        self.place = place
        choose(chosen, among: visible)
        anchor = row
    }

    /// Shift-click: everything from the anchor to `row`, instead of what was chosen.
    mutating func extend(to row: Row, in place: ListPlace, among visible: [Row], current: Row?) {
        let start = (self.place == place ? anchor : nil) ?? current ?? row
        guard let to = visible.firstIndex(of: row) else { return }
        let from = visible.firstIndex(of: start) ?? to
        self.place = place
        choose(Set(visible[min(from, to)...max(from, to)]), among: visible)
        anchor = visible[from]
    }

    /// The rows shown changed: one no longer there is not chosen either.
    mutating func keep(_ visible: [Row], in place: ListPlace) {
        guard isActive(in: place) else { return }
        choose(Set(rows), among: visible)
        if rows.isEmpty { clear() }
    }

    mutating func clear() { self = RowSelection() }

    private mutating func choose(_ chosen: Set<Row>, among visible: [Row]) {
        rows = visible.filter(chosen.contains)
        joins = [:]
        let gap: CGFloat = place == .page ? ItemsPage.rowGap : 0
        for (upper, lower) in zip(visible, visible.dropFirst())
        where upper.group == lower.group && chosen.contains(upper) && chosen.contains(lower) {
            joins[upper.id, default: SelectionJoin(gap: gap)].below = true
            joins[lower.id, default: SelectionJoin(gap: gap)].above = true
        }
    }
}
