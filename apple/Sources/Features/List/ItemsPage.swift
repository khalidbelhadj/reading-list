import DesignKit
import ReadingCore
import SwiftUI

/// Every item on one page, to browse freely: a thumbnail per item, grouped
/// and sorted its own way (the sidebar has another), Starred first,
/// searchable, with grouping, sorting and read items under a view menu (the
/// toolbar's on the Mac; on iPhone, search and the menu sit in the bottom
/// bar, under the thumb, and rows swipe as the panel's do). The sidebar keeps
/// the short lists.
struct ItemsPage: View {
    @Bindable var model: AppModel
    /// Its search, cursor and scroll, which outlive the page.
    @Bindable var place: PagePlace
    /// Mac: asks for the search field's focus.
    @State var searchFocus = 0
    @State var listDrag = ListDrag(spacing: Theme.isPhone ? Self.listGap : Self.rowGap)

    init(model: AppModel) {
        self.model = model
        place = model.itemsPlace
    }

    var body: some View {
        let trimmed = place.searchQuery.trimmingCharacters(in: .whitespaces)
        list(trimmed)
            #if os(macOS)
                .pageListKeys(keys(trimmed))
                // Outside the list's animations, which would take over how it settles.
                .overlay(alignment: .topLeading) { liftedList(trimmed) }
                .coordinateSpace(.named(ListDrag.space))
                    #if DEBUG
                        .task {
                            if model.route.screen == "list-drag:page" {
                                await listDrag.autoplay(model: model, travel: 200)
                            }
                        }
                    #endif
            #endif
            #if os(iOS)
                .safeAreaBar(edge: .top, spacing: 0) { PageTopBar("All items") }
                .safeAreaBar(edge: .bottom, spacing: 0) {
                    BottomBar {
                        EmptyView()
                    } center: {
                        SearchField(text: $place.searchQuery, placeholder: "Search items")
                    } trailing: {
                        ListOptionsMenu(model: model, place: .page)
                    }
                }
                .scrollEdgeEffectStyle(.soft, for: .all)
            #else
                .navigationTitle("All items")
                // The app's own field, not the system's, which draws its own blue focus ring.
                .toolbar {
                    ToolbarItem(placement: .primaryAction) { ListOptionsMenu(model: model, place: .page) }
                    .sharedBackgroundVisibility(.hidden)
                    ToolbarItem(placement: .primaryAction) {
                        SearchField(text: $place.searchQuery, placeholder: "Search items", focusToken: searchFocus)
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
    nonisolated static let rowGap: CGFloat = 2
    /// iPhone: the room over a list's header.
    private static let listGap: CGFloat = 14

    /// A row: an item, or a list's header. An item shows twice when it is starred or in two lists,
    /// so rows have ids of their own.
    struct Row {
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
            .restoresPlace(place)
            .scrollContentBackground(.hidden)
            // The list's own 44pt floor would space the headers out.
            .environment(\.defaultMinListRowHeight, 0)
            .contentMargins(.bottom, 24, for: .scrollContent)
            // Rows close up over a deleted item, and a starred one slides into Starred.
            .animation(Theme.layoutMotion, value: model.library?.items.map(\.id))
            .animation(Theme.layoutMotion, value: model.starredItems(in: .page).map(\.id))
            .animation(Theme.layoutMotion, value: model.library?.lists.map(\.id))
            .animation(Theme.layoutMotion, value: model.library?.listMembers)
            // Outside the list's animations, which would take over how it settles.
            .liftedListLayer(listDrag) { id in
                if let group = shown(trimmed).groups.first(where: { $0.list?.id == id }) {
                    // A screenful is enough, and quick to lift.
                    section(group, trimmed, afterStarred: true, limit: 16)
                }
            }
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
            // A page that fits stays put.
            .scrollBounceBehavior(.basedOnSize)
            .listDragScroll(listDrag, rowDrag: model.rowDrag, in: .page)
            .keepsSelection(model: model, in: .page, rows: itemRows(trimmed))
            .restoresPlace(place)
        #endif
    }

    // MARK: Lists

    /// The list, filtered to the matches while searching: the same rows, Starred and groups,
    /// without the lists nothing matches in.
    func shown(_ trimmed: String) -> (starred: [Item], groups: [ItemGroup]) {
        guard !trimmed.isEmpty else {
            return (
                model.starredItems(in: .page),
                model.groups(of: model.recentItems(in: .page), in: .page, everything: "All")
            )
        }
        let matches = Set(model.hits(for: trimmed).map(\.item.id))
        let items = model.recentItems(in: .page).filter { matches.contains($0.id) }
        return (
            model.starredItems(in: .page).filter { matches.contains($0.id) },
            model.groups(of: items, in: .page, everything: "All").filter { !$0.items.isEmpty }
        )
    }

    /// Searching looks inside folded groups too.
    func isExpanded(_ group: String, _ trimmed: String) -> Bool {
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
                    .starredTarget(model, isHeader: true)
                    .padding(.top, 12)
                    .pageRow()
                    if isExpanded("starred", trimmed) {
                        ForEach(starred) { row($0, entry: "starred-\($0.id)", trimmed).starredTarget(model) }
                    }
                }
            }
            #if os(macOS)
                // Room above the first list. Not its own, or a group would change height with its place.
                if groups.first?.list != nil { Color.clear.frame(height: 4) }
                ForEach(listDrag.arrange(groups, list: \.list)) { group in
                    if let list = group.list {
                        listGroup(group, trimmed)
                            .rowDropTarget(model.rowDrag, .list(list.id), in: .page)
                            .listDragSlot(listDrag, listId: list.id)
                    } else {
                        Section { section(group, trimmed, afterStarred: !starred.isEmpty) }
                    }
                }
            #else
                ForEach(listDrag.arrange(groups, list: \.list)) { group in
                    Section { section(group, trimmed, afterStarred: !starred.isEmpty) }
                }
            #endif
        }
    }

    @ViewBuilder
    func section(_ group: ItemGroup, _ trimmed: String, afterStarred: Bool, limit: Int = .max) -> some View {
        switch group.kind {
        case .list(let list):
            ListGroupHeader(
                model: model, list: list, place: .page, count: group.items.count,
                expanded: expanded(group.id, trimmed),
                selected: place.cursor == group.id && !model.selection.isActive(in: .page)
            ) { model.follow(.item(list.id)) }
            #if os(macOS)
                .listDragHandle(model: model, drag: listDrag, listId: list.id, order: order(list, trimmed))
            #else
                .padding(.bottom, Self.rowGap)
                .listDragHandle(
                    model: model, drag: listDrag, listId: list.id, order: order(list, trimmed),
                    entries: isExpanded(group.id, trimmed) ? group.items.map(group.rowId) : [], gap: Self.listGap
                )
                .itemSwipeActions(model: model, item: list)
            #endif
            .placeRow(group.id, in: place)
            .pageRow(isInList: true)
        // With nothing above it, one list of everything needs no heading.
        case .everything where !afterStarred: EmptyView()
        case .date, .unlisted, .everything:
            CollapsibleSectionHeader(group.title, expanded: expanded(group.id, trimmed))
                .padding(.horizontal, 8)
                .padding(.top, 16)
                .pageRow()
        }
        if isExpanded(group.id, trimmed) || (group.id == "everything" && !afterStarred) {
            ForEach(group.items.prefix(limit)) { item in
                if let list = group.list {
                    row(
                        item, entry: group.rowId(item), trimmed, list: list, isLast: item.id == group.items.last?.id)
                } else {
                    row(item, entry: group.rowId(item), trimmed)
                }
            }
        }
    }

    /// The lists a dragged one goes among: none in a search, where there is no telling its place.
    private func order(_ list: Item, _ trimmed: String) -> [String] {
        trimmed.isEmpty ? model.library?.lists.map(\.id) ?? [] : [list.id]
    }

    /// `list`: the row hangs off that list's guide.
    private func row(
        _ item: Item, entry: String, _ trimmed: String, list: Item? = nil, isLast: Bool = false
    ) -> some View {
        Button {
            #if os(macOS)
                guard !chooses(entry, trimmed) else { return }
            #endif
            model.show(.item(item.id))
        } label: {
            ItemRow(
                title: item.displayTitle, domain: item.domain ?? "", url: item.url,
                storedFaviconURL: item.faviconUrl, starred: item.starred, read: item.read,
                cardCount: model.cardCount(shownFor: item), meta: age(of: item), density: .preview,
                selected: isSelected(entry), dot: item.dot, sticky: model.sticky(of: item))
        }
        .buttonStyle(.plain)
        #if os(iOS)
            .onAppear { model.rowAppeared(item) }
        #endif
        .modifier(PageRowGuide(isInList: list != nil, isLast: isLast, gap: Self.rowGap))
        #if os(iOS)
            .itemSwipeActions(model: model, item: item)
            .listDragRow(listDrag, listId: list?.id, entry: entry)
        #endif
        .rowHandle(item, id: entry, in: .page, isPreview: true, model: model)
        .itemContextMenu(model: model, item: item, inList: list, rowId: entry, place: .page)
        .placeRow(entry, in: place)
        .pageRow(isInList: list != nil)
    }

    /// The chosen rows, else the keyboard's.
    private func isSelected(_ entry: String) -> Bool {
        model.selection.isActive(in: .page) ? model.selection.contains(entry, in: .page) : place.cursor == entry
    }

    /// When it was saved or last changed, whichever the list is sorted by.
    private func age(of item: Item) -> String {
        let key = model.listOptions(in: .page).sortBy.key
        let date = key == .createdAt ? item.createdAt : item.updatedAt
        return date.formatted(.relative(presentation: .named, unitsStyle: .abbreviated))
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
    /// Mac: Starred takes rows on its header and on any of its own, which are children of a lazy stack.
    @ViewBuilder
    fileprivate func starredTarget(_ model: AppModel, isHeader: Bool = false) -> some View {
        #if os(macOS)
            dropHighlight(isHeader && model.rowDrag.isTargeted(.starred, in: .page))
                .rowDropTarget(model.rowDrag, .starred, in: .page)
        #else
            self
        #endif
    }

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
