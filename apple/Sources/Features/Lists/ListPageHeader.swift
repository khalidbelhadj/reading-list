import DesignKit
import ReadingCore
import SwiftUI

/// Under a list's title on its page: its cards, and the items in it as a section that folds, above its note.
struct ListPageHeader: View {
    let model: AppModel
    let list: Item
    @State private var showsAll = false
    /// The page is built whole, inside the note's scroll view, so a long list starts short.
    private static let limit = 20

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if list.starred || showsCards {
                HStack(spacing: 8) {
                    if showsCards {
                        CardsChip(count: model.cardCount(for: list.id)) {
                            model.startReview(scope: .item(list.id), cram: true)
                        }
                    }
                    if list.starred { StatusChip(icon: .starFilled, label: "Starred", tint: Theme.starred) }
                }
            }
            items
        }
    }

    /// A review of just these would end the one this was opened from.
    private var showsCards: Bool { !model.isInReviewNotes && model.cardCount(for: list.id) > 0 }

    private var items: some View {
        let shown = model.itemsShown(inList: list.id)
        let hidden = (model.library?.listMembers[list.id]?.count ?? 0) - shown.count
        let expanded = model.expanded("items-\(list.id)", in: .page)
        return VStack(alignment: .leading, spacing: 0) {
            CollapsibleSectionHeader("Items", count: shown.count, expanded: expanded)
            if expanded.wrappedValue {
                VStack(alignment: .leading, spacing: 0) {
                    ForEach(showsAll ? shown : Array(shown.prefix(Self.limit))) { row($0) }
                }
                // The rows' own inset hangs in the margin, so favicons line up with the title.
                .padding(.horizontal, Theme.isPhone ? -12 : -8)
                if !showsAll, shown.count > Self.limit {
                    Button("Show all \(shown.count)") { showsAll = true }.buttonStyle(.kit(.ghost, .sm))
                }
                if let note = note(shown: shown.count, hidden: hidden) {
                    Text(note)
                        .textStyle(.small)
                        .foregroundStyle(Theme.mutedForeground)
                        .padding(.vertical, 4)
                }
            }
        }
        .animation(Theme.layoutMotion, value: shown.map(\.id))
    }

    private func note(shown: Int, hidden: Int) -> String? {
        if hidden > 0 { return hidden == 1 ? "1 read item is hidden" : "\(hidden) read items are hidden" }
        guard shown == 0 else { return nil }
        return Theme.isPhone
            ? "Nothing here yet. Swipe an item right and choose Lists to add it."
            : "Nothing here yet. Drag items onto the list in the sidebar, or press ⌘⇧A on an item."
    }

    private func row(_ item: Item) -> some View {
        SidebarItemRow(model: model, item: item, list: list) { model.follow(.item(item.id)) }
            .dragsToWindow(.item(item.id), title: item.displayTitle, model: model)
    }
}

extension AppModel {
    /// A list's items as All items shows them: sorted its way, read ones only when it shows them.
    func itemsShown(inList listId: String) -> [Item] {
        let members = library?.listMembers[listId] ?? []
        return recentItems(in: .page).filter { members.contains($0.id) }
    }
}

extension ListColorButton {
    /// The dot before a list's title, which changes its colour.
    init(model: AppModel, list: Item) {
        self.init(
            presets: ListColor.allCases.map { Preset(id: $0.rawValue, color: Theme.listColor($0.rawValue)) },
            selection: Binding(
                get: { list.listColor?.rawValue ?? "" },
                set: { name in
                    if let color = ListColor(rawValue: name) { model.library?.setColor(color, ofList: list.id) }
                }))
    }
}
