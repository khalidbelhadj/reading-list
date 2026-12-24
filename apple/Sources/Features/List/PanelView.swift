#if os(iOS)
    import DesignKit
    import ReadingCore
    import SwiftUI

    /// The iPhone's side panel: the title, Flashcards with its due count,
    /// Starred (collapsible) and Recent as plain one-line rows, and the
    /// bottom bar with settings, search and New. Typing in the search field
    /// swaps the lists for matches.
    public struct PanelView: View {
        @Bindable private var model: AppModel
        /// The groups whose "Show all" was pressed.
        @State private var unabridged: Set<String> = []
        @State private var listDrag = ListDrag()

        public init(model: AppModel) { self.model = model }

        private static let recentLimit = 25
        private static let listLimit = 20

        /// A plain text row in the same column as the rows above it. The count
        /// is left out where the section's header already shows it.
        private func showAllButton(
            _ count: Int? = nil, in group: ItemGroup? = nil, action: @escaping () -> Void
        ) -> some View {
            Button {
                withAnimation(Theme.layoutMotion, action)
            } label: {
                Text(count.map { "Show all \($0)" } ?? "Show all")
                    .textStyle(.small, .medium)
                    .foregroundStyle(Theme.mutedForeground)
                    .padding(.horizontal, Theme.listInset)
                    .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .listDragRow(listDrag, listId: group?.list?.id, entry: "\(group?.id ?? "")/more")
            .plainRow(height: 44)
        }

        public var body: some View {
            // One list for browsing and results: the bars attach to it, so swapping
            // lists would rebuild the search field and drop the keyboard mid-typing.
            List {
                if model.searchQuery.trimmingCharacters(in: .whitespaces).isEmpty {
                    browseRows
                } else {
                    resultRows
                }
            }
            .panelListStyle()
            .liftedListLayer(listDrag) { id in
                if let group = groups.first(where: { $0.list?.id == id }) { listRows(group) }
            }
            .scrollDismissesKeyboard(.interactively)
            .background(Theme.background)
            // A bar, not an inset: rows scroll on under the glass with the system's soft edge.
            // Bars, not insets: rows scroll on under a soft blur, with no hard edge.
            .safeAreaBar(edge: .top, spacing: 0) {
                header.padding(.horizontal, Theme.listInset + 8).padding(.vertical, 6)
            }
            .safeAreaBar(edge: .bottom, spacing: 0) {
                bottomBar
            }
            .scrollEdgeEffectStyle(.soft, for: .all)
        }

        // MARK: Browsing

        @ViewBuilder
        private var browseRows: some View {
            let starred = model.starredItems(in: .sidebar)
            let recent = model.recentItems(in: .sidebar)
            let shown = Array(recent.prefix(Self.recentLimit))
            // Sections: a starred item is listed twice, and a list keeps row identities
            // apart only across sections. In one, a newly starred row was left drawn
            // over its neighbour.
            if !starred.isEmpty {
                Section {
                    CollapsibleSectionHeader(
                        "Starred", icon: .starFilled, iconTint: Theme.starred, count: starred.count,
                        expanded: model.expanded("starred", in: .sidebar)
                    )
                    .padding(.horizontal, Theme.listInset)
                    .plainRow(height: 44)
                    if model.isExpanded("starred", in: .sidebar) {
                        ForEach(starred) { itemRow($0) }
                    }
                }
            }
            if model.listOptions(in: .sidebar).groupBy == .list {
                ForEach(listDrag.arrange(groups, list: \.list)) { group in Section { listRows(group) } }
            } else {
                recentSection(recent, shown: shown)
            }
        }

        private var groups: [ItemGroup] {
            model.groups(of: model.recentItems(in: .sidebar), in: .sidebar, everything: "Recent")
        }

        /// A list with its items on a guide, or the items in no list.
        @ViewBuilder
        private func listRows(_ group: ItemGroup) -> some View {
            let limit = unabridged.contains(group.id) ? Int.max : Self.listLimit
            let shown = Array(group.items.prefix(limit))
            let hasMore = shown.count < group.items.count
            let expanded = model.expanded(group.id, in: .sidebar)
            if let list = group.list {
                ListGroupHeader(
                    model: model, list: list, count: group.items.count, expanded: expanded,
                    selected: model.destination == .item(list.id)
                ) { model.openItem(list.id) }
                .listDragHandle(
                    model: model, drag: listDrag, listId: list.id, order: model.library?.lists.map(\.id) ?? [],
                    entries: expanded.wrappedValue
                        ? shown.map(group.rowId) + (hasMore ? ["\(group.id)/more"] : []) : []
                )
                .plainRow(height: 44)
                .itemSwipeActions(model: model, item: list)
            } else {
                CollapsibleSectionHeader(group.title, expanded: expanded)
                    .padding(.horizontal, Theme.listInset)
                    .plainRow(height: 44)
            }
            if expanded.wrappedValue {
                ForEach(shown) { item in
                    itemRow(
                        item, list: group.list, isLastInList: !hasMore && item.id == shown.last?.id,
                        entry: group.rowId(item))
                }
                if hasMore {
                    showAllButton(group.items.count, in: group) { unabridged.insert(group.id) }
                }
            }
        }

        private func recentSection(_ recent: [Item], shown: [Item]) -> some View {
            Section {
                Text("Recent")
                    .textStyle(.small, .medium)
                    .foregroundStyle(Theme.mutedForeground)
                    .padding(.horizontal, Theme.listInset)
                    .plainRow(height: 44)
                ForEach(shown) { itemRow($0) }
                // One way to everything, at the end: the All items page.
                if recent.count > shown.count {
                    showAllButton(recent.count) { model.showAllItems() }
                }
            }
        }

        /// The title, small, with All items and Flashcards as round buttons beside it.
        private var header: some View {
            HStack(spacing: 10) {
                Text("Reading List")
                    .textStyle(.heading, .semibold)
                    .foregroundStyle(Theme.foreground)
                Spacer(minLength: 8)
                GlassIconButton(.list, label: "All items") { model.showAllItems() }
                    .accessibilityIdentifier("panel-all-items")
                GlassIconButton(.cards, label: model.dueCount > 0 ? "Flashcards, \(model.dueCount) due" : "Flashcards")
                {
                    model.showDeck()
                }
                .overlay(alignment: .topTrailing) {
                    if model.dueCount > 0 {
                        Text("\(model.dueCount)")
                            .textStyle(.micro, .semibold)
                            .foregroundStyle(Theme.primaryForeground)
                            .padding(.horizontal, 5)
                            .frame(minWidth: 18, minHeight: 18)
                            .background(Theme.primary, in: Capsule())
                            .offset(x: 4, y: -4)
                            .allowsHitTesting(false)
                    }
                }
                .accessibilityIdentifier("panel-flashcards")
            }
        }

        @ViewBuilder
        private var resultRows: some View {
            let hits = model.hits(for: model.searchQuery)
            Group {
                if hits.isEmpty {
                    EmptyState(title: "No matches", description: "Nothing in your titles, links, notes or cards.")
                        .frame(maxWidth: .infinity)
                        .padding(.top, 60)
                        .plainRow(height: 160)
                }
                ForEach(hits) { hit in
                    // Every result shows a second line (the match, else the domain), so rows share a height.
                    itemRow(
                        hit.item, snippet: hit.detail ?? hit.item.domain ?? hit.item.url,
                        source: hit.detail == nil ? nil : hit.isCard ? "Card" : "Notes", highlight: model.searchQuery)
                }
            }
        }

        private func itemRow(
            _ item: Item, snippet: String? = nil, source: String? = nil, highlight: String? = nil,
            list: Item? = nil, isLastInList: Bool = false, entry: String = ""
        ) -> some View {
            Button {
                model.openItem(item.id)
            } label: {
                ItemListRow(
                    item: item, selected: model.destination == .item(item.id), snippet: snippet,
                    snippetSource: source, highlight: highlight, sticky: model.sticky(of: item))
            }
            .buttonStyle(.plain)
            .onAppear { model.rowAppeared(item) }
            .accessibilityIdentifier("panel-row")
            .modifier(PanelRowGuide(isInList: list != nil, isLast: isLastInList))
            .listDragRow(listDrag, listId: list?.id, entry: entry)
            .plainRow(height: snippet == nil ? 40 : 54)
            .itemSwipeActions(model: model, item: item)
            .itemContextMenu(model: model, item: item, inList: list)
        }

        // MARK: Bottom bar

        private func setting<Value>(_ keyPath: WritableKeyPath<ReadingCore.Settings, Value>) -> Binding<Value> {
            Binding(
                get: { model.library?.settings[keyPath: keyPath] ?? ReadingCore.Settings()[keyPath: keyPath] },
                set: { value in model.library?.updateSettings { $0[keyPath: keyPath] = value } })
        }

        /// Settings as a drop-down from the gear: theme, sounds, how the panel's list is shown, sign out.
        private var settingsMenu: some View {
            Menu {
                Picker(selection: setting(\.theme)) {
                    Text("System").tag(ReadingCore.Settings.Theme.system)
                    Text("Light").tag(ReadingCore.Settings.Theme.light)
                    Text("Dark").tag(ReadingCore.Settings.Theme.dark)
                } label: {
                    Label("Theme", systemImage: "circle.lefthalf.filled")
                }
                .pickerStyle(.menu)
                Toggle(isOn: setting(\.sounds)) { Label("Sounds", systemImage: "speaker.wave.2") }
                Toggle(isOn: setting(\.showStickies)) { Label("Show stickies", systemImage: "note.text") }
                Divider()
                ListOptionsItems(model: model, place: .sidebar)
                Divider()
                Button(role: .destructive) {
                    model.signOut()
                } label: {
                    Label("Sign out", systemImage: "rectangle.portrait.and.arrow.right")
                }
                .menuActionDismissBehavior(.enabled)
            } label: {
                RoundGlassLabel(.settings)
            }
            // Settings stay open while choosing; a tap away closes them.
            .menuActionDismissBehavior(.disabled)
            .menuStyle(.button)
            .buttonStyle(.plain)
            .accessibilityLabel("Settings")
        }

        /// One bar, one search field: searching only swaps the buttons beside
        /// the field (settings and New give way to Close), so the field keeps
        /// its focus and place and nothing jumps.
        private var bottomBar: some View {
            HStack(spacing: 10) {
                if !model.isSearchActive {
                    settingsMenu.transition(.scale(scale: 0.6).combined(with: .opacity))
                }
                SearchField(
                    text: $model.searchQuery, focusToken: model.searchFocusToken,
                    onFocusChange: searchFocusChanged)
                if model.isSearchActive {
                    GlassIconButton(.x, label: "Close search") { model.endSearch() }
                        .transition(.scale(scale: 0.6).combined(with: .opacity))
                } else {
                    // A plain system menu: paste a link, or start a note.
                    Menu {
                        Button("Paste link", systemImage: "doc.on.clipboard") {
                            if let link = Platform.clipboardLink() { model.createFromLink(link) }
                        }
                        Button("New note", systemImage: "square.and.pencil") { model.createNote() }
                    } label: {
                        RoundGlassLabel(.plus, prominent: true)
                    }
                    .accessibilityLabel("New item")
                    .accessibilityIdentifier("panel-new")
                    .transition(.scale(scale: 0.6).combined(with: .opacity))
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
            .animation(.snappy(duration: 0.3), value: model.isSearchActive)
        }

        private func searchFocusChanged(_ focused: Bool) {
            if focused { model.isSearchActive = true }
        }
    }

    private struct PanelRowGuide: ViewModifier {
        let isInList: Bool
        let isLast: Bool

        func body(content: Content) -> some View {
            if isInList { content.frame(minHeight: 40).indentGuide(isLast: isLast, lineHeight: 40) } else { content }
        }
    }

    extension View {
        /// A row of the panel's list with no chrome of its own.
        fileprivate func plainRow(height: CGFloat) -> some View {
            frame(minHeight: height)
                .listRowInsets(EdgeInsets(top: 0, leading: 8, bottom: 0, trailing: 8))
                .listRowSeparator(.hidden)
                .listRowBackground(Color.clear)
        }

        fileprivate func panelListStyle() -> some View {
            listStyle(.plain).scrollContentBackground(.hidden)
                // The list's own 44pt floor would undo the compact rows.
                .environment(\.defaultMinListRowHeight, 0).contentMargins(.bottom, 12, for: .scrollContent)
        }
    }
#endif
