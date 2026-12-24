import DesignKit
import ReadingCore
import SwiftUI

/// Every item on one page, to browse freely: a thumbnail per item, grouped
/// and sorted as the settings say, Starred first as in the sidebar,
/// searchable, with grouping, sorting and read items under a view menu (the
/// toolbar's on the Mac; on iPhone, search and the menu sit in the bottom
/// bar, under the thumb, and rows swipe as the panel's do). The sidebar keeps
/// the short lists.
struct ItemsPage: View {
    @Bindable var model: AppModel
    @State private var query = ""
    /// Mac: the row the keyboard is on, and asks for the search field's focus.
    @State private var cursor: String?
    @State private var searchFocus = 0

    private typealias AppSettings = ReadingCore.Settings

    var body: some View {
        let trimmed = query.trimmingCharacters(in: .whitespaces)
        list(trimmed)
            #if os(macOS)
                .pageListKeys(keys(trimmed))
            #endif
            #if os(iOS)
                .safeAreaBar(edge: .top, spacing: 0) { PageTopBar("All items") }
                .safeAreaBar(edge: .bottom, spacing: 0) {
                    BottomBar {
                        EmptyView()
                    } center: {
                        SearchField(text: $query, placeholder: "Search items")
                    } trailing: {
                        viewMenu
                    }
                }
                .scrollEdgeEffectStyle(.soft, for: .all)
            #else
                .navigationTitle("All items")
                // The app's own field, not the system's, which draws its own blue focus ring.
                .toolbar {
                    ToolbarItem(placement: .primaryAction) { viewMenu }
                    .sharedBackgroundVisibility(.hidden)
                    ToolbarItem(placement: .primaryAction) {
                        SearchField(text: $query, placeholder: "Search items", focusToken: searchFocus)
                        .listKeys { keys(trimmed).handle($0, fromSearch: true) }
                        .frame(width: 240)
                        // Off the window's edge, as the system's own toolbar items sit.
                        .padding(.trailing, 8)
                    }
                    .sharedBackgroundVisibility(.hidden)
                }
            #endif
    }

    private static let columnWidth: CGFloat = 760
    /// The space between rows, which a list's guide runs on through.
    private static let rowGap: CGFloat = 2

    /// A row: an item, or a list's header. An item shows twice when it is starred or in two lists,
    /// so rows have ids of their own.
    private struct Row {
        let id: String
        let itemId: String
        var list: ItemGroup?
    }

    /// iPhone: a list, for the swipes. Mac: a plain column, which keeps the keyboard's cursor.
    @ViewBuilder
    private func list(_ trimmed: String) -> some View {
        #if os(iOS)
            List {
                rows(trimmed)
            }
            .listStyle(.plain)
            .scrollContentBackground(.hidden)
            // The list's own 44pt floor would space the headers out.
            .environment(\.defaultMinListRowHeight, 0)
            .contentMargins(.bottom, 24, for: .scrollContent)
            // Rows close up over a deleted item, and a starred one slides into Starred.
            .animation(Theme.layoutMotion, value: model.library?.items.map(\.id))
            .animation(Theme.layoutMotion, value: model.starredItems.map(\.id))
            .animation(Theme.layoutMotion, value: model.library?.lists.map(\.id))
            .animation(Theme.layoutMotion, value: model.library?.listMembers)
        #else
            ScrollView {
                LazyVStack(alignment: .leading, spacing: Self.rowGap) {
                    rows(trimmed)
                }
                .frame(maxWidth: Self.columnWidth)
                // Rows close up over a deleted item.
                .animation(Theme.layoutMotion, value: model.library?.items.map(\.id))
                .animation(Theme.layoutMotion, value: model.library?.lists.map(\.id))
                .animation(Theme.layoutMotion, value: model.library?.listMembers)
                .padding(.horizontal, 12)
                .padding(.bottom, 24)
                .frame(maxWidth: .infinity)
            }
        #endif
    }

    #if os(macOS)
        private func keys(_ trimmed: String) -> PageKeys {
            let rows = visibleRows(trimmed)
            return PageKeys(
                model: model, ids: rows.map(\.id), cursor: $cursor, query: $query,
                focusSearch: { searchFocus += 1 },
                open: { id in if let row = rows.first(where: { $0.id == id }) { model.openItem(row.itemId) } },
                fold: { id, isFolded in
                    guard trimmed.isEmpty, let group = rows.first(where: { $0.id == id })?.list else { return false }
                    // Left on a row lands on its list's header; Right only unfolds from there.
                    guard isFolded || id == group.id else { return true }
                    withAnimation(Theme.layoutMotion) {
                        model.expanded(group.id, in: .page).wrappedValue = !isFolded
                    }
                    cursor = group.id
                    return true
                })
        }

        /// The rows in the order shown: Starred, then the groups one after another.
        private func visibleRows(_ trimmed: String) -> [Row] {
            let shown = shown(trimmed)
            var rows: [Row] = []
            if isExpanded("starred", trimmed) {
                rows += shown.starred.map { Row(id: "starred-\($0.id)", itemId: $0.id) }
            }
            for group in shown.groups {
                let list = group.list.map { _ in group }
                if let item = group.list { rows.append(Row(id: group.id, itemId: item.id, list: list)) }
                guard isExpanded(group.id, trimmed) else { continue }
                rows += group.items.map { Row(id: group.rowId($0), itemId: $0.id, list: list) }
            }
            return rows
        }
    #endif

    // MARK: Lists

    /// The list, filtered to the matches while searching: the same rows, Starred and groups,
    /// without the lists nothing matches in.
    private func shown(_ trimmed: String) -> (starred: [Item], groups: [ItemGroup]) {
        guard !trimmed.isEmpty else {
            return (model.starredItems, model.groups(of: model.recentItems, everything: "All"))
        }
        let matches = Set(model.hits(for: trimmed).map(\.item.id))
        let items = model.recentItems.filter { matches.contains($0.id) }
        return (
            model.starredItems.filter { matches.contains($0.id) },
            model.groups(of: items, everything: "All").filter { !$0.items.isEmpty }
        )
    }

    /// Searching looks inside folded groups too.
    private func isExpanded(_ group: String, _ trimmed: String) -> Bool {
        !trimmed.isEmpty || model.isExpanded(group, in: .page)
    }

    private func expanded(_ group: String, _ trimmed: String) -> Binding<Bool> {
        trimmed.isEmpty ? model.expanded(group, in: .page) : .constant(true)
    }

    @ViewBuilder
    private func rows(_ trimmed: String) -> some View {
        let (starred, groups) = shown(trimmed)
        if groups.allSatisfy({ $0.items.isEmpty && $0.list == nil }) {
            Group {
                if trimmed.isEmpty {
                    EmptyState(title: "No items yet", description: "Press New to save a link.", alignment: .center)
                } else {
                    EmptyState(
                        title: "No matches", description: "Titles, links, notes and cards are all searched.",
                        alignment: .center)
                }
            }
            .frame(maxWidth: .infinity)
            .padding(.top, 40)
            .pageRow()
        } else {
            // Sections: a starred item is listed twice, and a list keeps row identities
            // apart only across sections. In one, the two rows were confused, and a newly
            // starred one was left drawn over its neighbour.
            if !starred.isEmpty {
                Section {
                    CollapsibleSectionHeader(
                        "Starred", icon: .starFilled, iconTint: Theme.starred, count: starred.count,
                        expanded: expanded("starred", trimmed)
                    )
                    .padding(.horizontal, 8)
                    .padding(.top, 12)
                    .pageRow()
                    if isExpanded("starred", trimmed) {
                        ForEach(starred) { row($0, entry: "starred-\($0.id)") }
                    }
                }
            }
            ForEach(groups) { group in
                Section { section(group, trimmed, afterStarred: !starred.isEmpty) }
            }
        }
    }

    @ViewBuilder
    private func section(_ group: ItemGroup, _ trimmed: String, afterStarred: Bool) -> some View {
        switch group.kind {
        case .list(let list):
            ListGroupHeader(
                model: model, list: list, count: group.items.count, expanded: expanded(group.id, trimmed),
                selected: cursor == group.id
            ) { model.follow(.item(list.id)) }
            .padding(.top, 12)
            .id(group.id)
            .pageRow()
        // With nothing above it, one list of everything needs no heading.
        case .everything where !afterStarred: EmptyView()
        case .date, .unlisted, .everything:
            CollapsibleSectionHeader(group.title, expanded: expanded(group.id, trimmed))
                .padding(.horizontal, 8)
                .padding(.top, 16)
                .pageRow()
        }
        if isExpanded(group.id, trimmed) || (group.id == "everything" && !afterStarred) {
            ForEach(group.items) { item in
                if let list = group.list {
                    row(item, entry: group.rowId(item), list: list, isLast: item.id == group.items.last?.id)
                } else {
                    row(item, entry: group.rowId(item))
                }
            }
        }
    }

    /// `list`: the row hangs off that list's guide.
    private func row(_ item: Item, entry: String, list: Item? = nil, isLast: Bool = false) -> some View {
        Button {
            model.follow(.item(item.id))
        } label: {
            ItemRow(
                title: item.displayTitle, domain: item.domain ?? "", url: item.url,
                storedFaviconURL: item.faviconUrl, starred: item.starred, read: item.read,
                cardCount: model.cardCount(shownFor: item), meta: age(of: item), density: .preview,
                selected: cursor == entry, dot: item.dot, sticky: item.sticky)
        }
        .buttonStyle(.plain)
        #if os(iOS)
            .onAppear { model.rowAppeared(item) }
        #else
        #endif
        .modifier(PageRowGuide(isInList: list != nil, isLast: isLast, gap: Self.rowGap))
        #if os(iOS)
            .itemSwipeActions(model: model, item: item)
        #endif
        .dragsToWindow(.item(item.id), title: item.displayTitle, model: model)
        .itemContextMenu(model: model, item: item, inList: list)
        .id(entry)
        .pageRow(isInList: list != nil)
    }

    /// When it was saved or last changed, whichever the list is sorted by.
    private func age(of item: Item) -> String {
        let key = model.library?.settings.sortBy.key ?? .createdAt
        let date = key == .createdAt ? item.createdAt : item.updatedAt
        return date.formatted(.relative(presentation: .named, unitsStyle: .abbreviated))
    }

    // MARK: View menu

    private func setting<Value: Equatable>(_ keyPath: WritableKeyPath<AppSettings, Value>) -> Binding<Value> {
        Binding(
            get: { model.library?.settings[keyPath: keyPath] ?? AppSettings()[keyPath: keyPath] },
            set: { value in model.library?.updateSettings { $0[keyPath: keyPath] = value } })
    }

    private var viewMenu: some View {
        Menu {
            Picker(selection: setting(\.groupBy)) {
                MenuLabel("Date", .calendar).tag(AppSettings.GroupBy.day)
                MenuLabel("List", .listDetails).tag(AppSettings.GroupBy.list)
                MenuLabel("Nothing", .list).tag(AppSettings.GroupBy.none)
            } label: {
                MenuLabel("Group by", .layoutList)
            }
            // Named submenus: the iPhone would lay the choices out with nothing to say what they set.
            .pickerStyle(.menu)
            Picker(selection: setting(\.sortBy)) {
                Text("Newest first").tag(AppSettings.SortBy.createdDescending)
                Text("Oldest first").tag(AppSettings.SortBy.createdAscending)
                Text("Recently updated").tag(AppSettings.SortBy.updatedDescending)
                Text("Least recently updated").tag(AppSettings.SortBy.updatedAscending)
            } label: {
                MenuLabel("Sort by", .arrowsSort)
            }
            .pickerStyle(.menu)
            Divider()
            Toggle(isOn: setting(\.showRead)) { MenuLabel("Show read items", .circleCheck) }
            Divider()
            Button {
                model.newList()
            } label: {
                MenuLabel("New list", .plus)
            }
            #if os(iOS)
                if (model.library?.lists.count ?? 0) > 1 {
                    Button {
                        model.isReorderingLists = true
                    } label: {
                        MenuLabel("Reorder lists", .arrowsSort)
                    }
                }
            #endif
        } label: {
            #if os(iOS)
                RoundGlassLabel(.arrowsSort)
            #else
                Icon(.arrowsSort)
            #endif
        }
        // A button style of our own, or the toolbar draws its own empty label.
        .menuStyle(.button)
        #if os(iOS)
            .buttonStyle(.plain)
        #else
            // The ghost icon button: it answers the pointer before the click.
            .buttonStyle(.kit(.ghost, .iconMd))
        #endif
        .menuIndicator(.hidden)
        .accessibilityLabel("Group and sort")
        .help("Group and sort")
    }
}

/// A row under a list's header: indented, on its guide. On iPhone the gap
/// between rows is inside the row, as a guide can't leave its cell.
private struct PageRowGuide: ViewModifier {
    let isInList: Bool
    let isLast: Bool
    let gap: CGFloat

    func body(content: Content) -> some View {
        if !isInList {
            content
        } else if Theme.isPhone {
            content.padding(.vertical, gap).indentGuide(isLast: isLast)
        } else {
            content.indentGuide(isLast: isLast, gap: gap)
        }
    }
}

extension View {
    /// A row of the iPhone's list: the page's own spacing, no separators or row background. Nothing on the Mac.
    @ViewBuilder
    fileprivate func pageRow(isInList: Bool = false) -> some View {
        #if os(iOS)
            listRowInsets(EdgeInsets(top: isInList ? 0 : 2, leading: 8, bottom: isInList ? 0 : 2, trailing: 8))
                .listRowSeparator(.hidden)
                .listRowBackground(Color.clear)
        #else
            self
        #endif
    }
}
