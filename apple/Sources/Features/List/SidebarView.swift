#if os(macOS)
    import DesignKit
    import NoteEditor
    import ReadingCore
    import SwiftUI

    /// The Mac sidebar: Flashcards with its due count, Open tabs (items
    /// open in a browser tab, when Connections allows reading them), Starred and Recent
    /// (or its date groups or lists) as one-line rows. A glass bar floats over the
    /// list's end: a search field that filters the list, and how it is grouped and
    /// sorted. Paste a link with ⌘V to save it.
    /// The keyboard moves through it too (`ListKey`): a move opens the row,
    /// Return goes into the page or the notes, / searches.
    public struct SidebarView: View {
        @Bindable var model: AppModel
        /// The groups whose "Show all" was pressed.
        @State private var unabridged: Set<String> = []
        /// The keyboard is on the list itself, not its search field.
        @FocusState var listFocused: Bool
        /// The row the keyboard last moved to: a starred item is listed twice, so its
        /// destination alone does not say which copy.
        @State var cursor: String?
        /// The one selection highlight, sliding from row to row as the selection moves.
        @Namespace private var selectionSpace
        @State var listDrag = ListDrag()

        public init(model: AppModel) { self.model = model }

        public var body: some View {
            // Pinned above the list, not over it: the list fades out just under their edge.
            ScrollViewReader { proxy in
                VStack(spacing: 0) {
                    pinned.padding(.bottom, 2)
                    rows
                }
                .overlay(alignment: .bottom) { bottomBar }
                .onChange(of: model.selectionDeleteRow) { _, id in
                    if let id, model.selection.isActive(in: .sidebar) { proxy.scrollTo(id) }
                }
                .onChange(of: cursor) { _, id in
                    if let id { withAnimation(Theme.selectionMotion) { proxy.scrollTo(id) } }
                }
            }
            .focusable()
            .focusEffectDisabled()
            .focused($listFocused)
            .listKeys { handle($0) }
            .onChange(of: model.sidebarFocusToken) { listFocused = true }
            .onAppear { if model.pendingFocus == nil { listFocused = true } }
            .environment(\.selectionNamespace, selectionSpace)
            .animation(Theme.selectionMotion, value: model.destination)
            // Rows close up over a deleted item, and a starred one slides into Starred.
            .animation(Theme.layoutMotion, value: model.library?.items.map(\.id))
            .animation(Theme.layoutMotion, value: model.starredItems(in: .sidebar).map(\.id))
            .animation(Theme.layoutMotion, value: model.openTabItems.map(\.item.id))
            .animation(Theme.layoutMotion, value: model.library?.lists.map(\.id))
            .animation(Theme.layoutMotion, value: model.library?.listMembers)
            .onPasteCommand(of: [.plainText]) { providers in paste(providers) }
            // Outside the animations above, which would take over how it settles.
            .overlay(alignment: .topLeading) { liftedList }
            .coordinateSpace(.named(ListDrag.space))
            #if DEBUG
                .task { if model.route.screen == "list-drag" { await listDrag.autoplay(model: model) } }
            #endif
        }

        // MARK: The list

        var content: SidebarContent {
            SidebarContent(model: model, unabridged: unabridged, query: model.searchQuery)
        }

        /// A search shows what is inside folded groups, without unfolding them for good.
        private func expanded(_ group: String, _ content: SidebarContent) -> Binding<Bool> {
            content.isFiltering ? .constant(true) : model.expanded(group, in: .sidebar)
        }

        private var rows: some View {
            let content = content
            return SidebarScroll(bottomMargin: Self.barHeight + Self.barInset * 2) {
                if content.isFiltering, content.isEmpty {
                    Text("No matches")
                        .textStyle(.small)
                        .foregroundStyle(Theme.mutedForeground)
                        .padding(8)
                }
                if !content.openTabs.isEmpty { openTabsSection(content) }
                if !content.starred.isEmpty { starredSection(content) }
                // Room above the first list. Not its own, or a group would change height with its place.
                if content.groups.first?.group.list != nil { Color.clear.frame(height: 14) }
                ForEach(listDrag.arrange(content.groups, list: \.group.list)) { section in
                    if let list = section.group.list {
                        listSection(section, list: list, content)
                            .rowDropTarget(model.rowDrag, .list(list.id), in: .sidebar)
                            .listDragSlot(listDrag, listId: list.id)
                    } else {
                        plainSection(section, content)
                    }
                }
                if !content.isFiltering, model.listOptions(in: .sidebar).groupBy == .list,
                    model.library?.lists.isEmpty == true
                {
                    Button("New list") { model.newList() }
                        .buttonStyle(.kit(.ghost, .sm))
                        .padding(.top, 8)
                }
                if let total = content.recentTotal { showAll("recent", "Show all \(total)") }
            }
            .listDragScroll(listDrag, rowDrag: model.rowDrag, in: .sidebar)
            .keepsSelection(model: model, in: .sidebar, rows: content.itemRows)
        }

        /// The list being dragged, over everything else.
        @ViewBuilder
        private var liftedList: some View {
            let content = content
            if let id = listDrag.id, let section = content.groups.first(where: { $0.group.list?.id == id }),
                let list = section.group.list
            {
                LiftedList(drag: listDrag) { listSection(section, list: list, content, slides: false) }
            }
        }

        private func showAll(_ group: String, _ title: String = "Show all") -> some View {
            Button(title) { unabridged.insert(group) }
                .buttonStyle(.kit(.ghost, .sm))
        }

        /// The items open in a browser tab, in the browsers' order. Each is in
        /// its date group too, so only that copy slides, as with Starred.
        private func openTabsSection(_ content: SidebarContent) -> some View {
            let expanded = expanded("open-tabs", content)
            return VStack(alignment: .leading, spacing: 0) {
                CollapsibleSectionHeader(
                    "Open tabs", icon: .appWindow, count: content.openTabs.count, expanded: expanded
                )
                .padding(.horizontal, 8)
                .padding(.top, 4)
                if expanded.wrappedValue {
                    ForEach(content.openTabs) { itemRow($0, entry: "tab-\($0.id)", snippet: content.snippet(for: $0)) }
                        .environment(\.selectionNamespace, nil)
                }
            }
        }

        /// Each group is one child of the lazy stack. A starred item is also
        /// in its date group, and the same item twice among the stack's own
        /// children left blanks where headers should be.
        private func starredSection(_ content: SidebarContent) -> some View {
            let expanded = expanded("starred", content)
            return VStack(alignment: .leading, spacing: 0) {
                CollapsibleSectionHeader(
                    "Starred", icon: .starFilled, iconTint: Theme.starred, count: content.starred.count,
                    expanded: expanded
                )
                .padding(.horizontal, 8)
                .dropHighlight(model.rowDrag.isTargeted(.starred, in: .sidebar))
                // Under another section, the room the date groups have.
                .padding(.top, content.openTabs.isEmpty ? 4 : 18)
                if expanded.wrappedValue {
                    // A starred item is in its date group too; only that copy slides,
                    // as one highlight cannot be in two places.
                    ForEach(content.shownStarred) {
                        itemRow($0, entry: "starred-\($0.id)", snippet: content.snippet(for: $0), showsStar: false)
                    }
                    .environment(\.selectionNamespace, nil)
                    // The header already shows the count.
                    if content.shownStarred.count < content.starred.count { showAll("starred") }
                }
            }
            .rowDropTarget(model.rowDrag, .starred, in: .sidebar)
        }

        /// Recent, a date, or the items in no list.
        private func plainSection(_ section: SidebarContent.Group, _ content: SidebarContent) -> some View {
            VStack(alignment: .leading, spacing: 0) {
                CollapsibleSectionHeader(section.group.title, expanded: expanded(section.id, content))
                    .padding(.horizontal, 8)
                    // Room above each heading, so the groups read as groups.
                    .padding(.top, 18)
                if section.isExpanded {
                    ForEach(section.shown) {
                        itemRow($0, entry: section.group.rowId($0), snippet: content.snippet(for: $0))
                    }
                    if section.hasMore { showAll(section.id, "Show all \(section.group.items.count)") }
                }
            }
        }

        /// A list: its header, and its items hanging off a guide from the header's dot.
        private func listSection(
            _ section: SidebarContent.Group, list: Item, _ content: SidebarContent, slides: Bool = true
        ) -> some View {
            VStack(alignment: .leading, spacing: 0) {
                ListGroupHeader(
                    model: model, list: list, count: section.group.items.count,
                    expanded: expanded(section.id, content), selected: model.destination == .item(list.id)
                ) {
                    cursor = section.id
                    listFocused = true
                    model.follow(.item(list.id))
                }
                .listDragHandle(
                    model: model, drag: listDrag, listId: list.id,
                    // Among a search's matches there is no telling where it would go.
                    order: content.isFiltering ? [list.id] : model.library?.lists.map(\.id) ?? []
                )
                .id(section.id)
                if section.isExpanded {
                    ForEach(section.shown) { item in
                        itemRow(
                            item, entry: section.group.rowId(item), snippet: content.snippet(for: item), list: list
                        )
                        .indentGuide(
                            isLast: !section.hasMore && item.id == section.shown.last?.id,
                            lineHeight: Theme.listRowHeight
                        )
                        // An item in two lists is shown twice, and a lifted list over its own gap;
                        // one highlight cannot be in two places.
                        .environment(
                            \.selectionNamespace,
                            slides && model.isFirstCopy(item, in: section.group) ? selectionSpace : nil)
                    }
                    if section.hasMore { showAll(section.id).indentGuide(isLast: true) }
                }
            }
            .padding(.top, 4)
        }

        private func itemRow(
            _ item: Item, entry: String, snippet: String? = nil, showsStar: Bool = true, list: Item? = nil
        ) -> some View {
            SidebarItemRow(
                model: model, item: item, snippet: snippet, showsStar: showsStar, list: list, rowId: entry
            ) {
                listFocused = true
                guard !chooses(entry) else { return }
                cursor = entry
                model.show(.item(item.id))
            }
            .rowHandle(item, id: entry, in: .sidebar, model: model)
            .id(entry)
        }

        // MARK: Pinned

        /// The main pages and New, as on the web.
        private var pinned: some View {
            VStack(spacing: 2) {
                SidebarRow(icon: .circlePlus, label: "New item", action: model.createNote) { hovering in
                    // As on the web: on hover, a link on the clipboard can be added in one click.
                    if hovering, let link = Platform.clipboardLink() {
                        Button {
                            model.createFromLink(link)
                        } label: {
                            Icon(.clipboard, size: 14)
                        }
                        .buttonStyle(.kit(.ghost, .iconSm))
                        .tooltip("Add from clipboard")
                        .accessibilityLabel("Add from clipboard")
                    }
                }
                SidebarRow(
                    icon: .list, label: "All items", count: model.allItemsCount,
                    active: model.destination == .items
                ) {
                    cursor = "items"
                    listFocused = true
                    model.follow(.items)
                }
                .dragsToWindow(.items, title: "All items", model: model)
                .id("items")
                SidebarRow(
                    icon: .cards, label: "Flashcards", count: model.dueCount > 0 ? model.dueCount : nil,
                    active: model.destination == .deck || model.destination == .review
                ) {
                    cursor = "deck"
                    listFocused = true
                    model.follow(.deck)
                }
                .dragsToWindow(.deck, title: "Flashcards", model: model)
                .id("deck")
            }
            .padding(.horizontal, 8)
        }

        // MARK: Search

        private static let barHeight: CGFloat = 28
        private static let barInset: CGFloat = 8

        /// Floats over the list, which scrolls on under it. Escape clears the
        /// search and gives the keyboard back to the list.
        private var bottomBar: some View {
            HStack(spacing: 8) {
                SearchField(text: $model.searchQuery, focusToken: model.searchFocusToken)
                    .onExitCommand {
                        model.searchQuery = ""
                        listFocused = true
                    }
                ListOptionsMenu(model: model, place: .sidebar)
            }
            .frame(height: Self.barHeight)
            .padding(Self.barInset)
        }

        private func paste(_ providers: [NSItemProvider]) {
            for provider in providers {
                _ = provider.loadObject(ofClass: NSString.self) { text, _ in
                    guard let text = text as? String else { return }
                    Task { @MainActor in _ = model.createFromPasteboard(text) }
                }
            }
        }
    }

    /// The sidebar's scrolling lists: a lazy stack, not a List, whose table
    /// draws a blue ring around any row a context menu opens on.
    private struct SidebarScroll<Content: View>: View {
        /// Room for the bar floating over the list's end.
        let bottomMargin: CGFloat
        @ViewBuilder let content: Content

        var body: some View {
            FadingScroll(fade: 16, bottomBar: bottomMargin) {
                LazyVStack(alignment: .leading, spacing: 0) { content }
                    .padding(.horizontal, 8)
            }
            // A margin, not padding: the keyboard's row stops above the bar, not under it.
            .contentMargins(.bottom, bottomMargin, for: .scrollContent)
        }
    }
#endif
