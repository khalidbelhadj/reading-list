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
        @State private var starredExpanded = true
        @State private var showsAllRecent = false
        @State private var showsAllStarred = false

        public init(model: AppModel) { self.model = model }

        private static let recentLimit = 25
        /// Few enough that Recent is on screen without scrolling.
        private static let starredLimit = 3

        /// A plain text row in the same column as the rows above it. The count
        /// is left out where the section's header already shows it.
        private func showAllButton(_ count: Int? = nil, action: @escaping () -> Void) -> some View {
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
            .plainRow(height: 44)
        }

        public var body: some View {
            Group {
                if model.searchQuery.trimmingCharacters(in: .whitespaces).isEmpty {
                    browse
                } else {
                    results
                }
            }
            .background(Theme.background)
            // A bar, not an inset: rows scroll on under the glass with the system's soft edge.
            .safeAreaBar(edge: .bottom, spacing: 0) {
                bottomBar
            }
        }

        // MARK: Browsing

        private var browse: some View {
            let starred = model.starredItems
            let recent = model.recentItems
            let shown = showsAllRecent ? recent : Array(recent.prefix(Self.recentLimit))
            return List {
                header
                    .padding(.horizontal, Theme.listInset)
                    .padding(.top, 4)
                    .plainRow(height: 56)
                if !starred.isEmpty {
                    CollapsibleSectionHeader("Starred", count: starred.count, expanded: $starredExpanded)
                        .padding(.horizontal, Theme.listInset)
                        .plainRow(height: 44)
                    if starredExpanded {
                        ForEach(showsAllStarred ? starred : Array(starred.prefix(Self.starredLimit))) { itemRow($0) }
                        if !showsAllStarred, starred.count > Self.starredLimit {
                            showAllButton { showsAllStarred = true }
                        }
                    }
                }
                Text("Recent")
                    .textStyle(.small, .medium)
                    .foregroundStyle(Theme.mutedForeground)
                    .padding(.horizontal, Theme.listInset)
                    .plainRow(height: 44)
                ForEach(shown) { itemRow($0) }
                if !showsAllRecent, recent.count > shown.count {
                    showAllButton(recent.count) { showsAllRecent = true }
                }
            }
            .panelListStyle()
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

        private var results: some View {
            let hits = model.hits(for: model.searchQuery)
            return List {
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
            .contentMargins(.top, 16, for: .scrollContent)
            .panelListStyle()
            .scrollDismissesKeyboard(.immediately)
        }

        private func itemRow(
            _ item: Item, snippet: String? = nil, source: String? = nil, highlight: String? = nil
        ) -> some View {
            Button {
                model.openItem(item.id)
            } label: {
                ItemListRow(
                    item: item, selected: model.destination == .item(item.id), snippet: snippet,
                    snippetSource: source, highlight: highlight)
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("panel-row")
            .plainRow(height: snippet == nil ? 56 : 68)
            .swipeActions(edge: .leading, allowsFullSwipe: true) {
                Button {
                    model.toggleStar(item.id)
                } label: {
                    SwipeLabel(.star(isStarred: item.starred))
                }
                .tint(SwipeKind.star(isStarred: item.starred).tint)
            }
            .swipeActions(edge: .trailing, allowsFullSwipe: true) {
                Button(role: .destructive) {
                    model.delete(item.id)
                } label: {
                    SwipeLabel(.delete)
                }
                .tint(SwipeKind.delete.tint)
                Button {
                    model.toggleRead(item.id)
                } label: {
                    SwipeLabel(.read(isRead: item.read))
                }
                .tint(SwipeKind.read(isRead: item.read).tint)
            }
            .itemContextMenu(model: model, item: item)
        }

        // MARK: Bottom bar

        private var bottomBar: some View {
            Group {
                if model.isSearchActive { searchBar } else { browseBar }
            }
        }

        /// While searching the bar is just the field and a way out, riding the keyboard.
        private var searchBar: some View {
            HStack(spacing: 10) {
                SearchField(
                    text: $model.searchQuery, focusToken: model.searchFocusToken, focusesOnAppear: true,
                    onFocusChange: searchFocusChanged)
                GlassIconButton(.x, label: "Close search") { model.endSearch() }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
        }

        private func searchFocusChanged(_ focused: Bool) {
            if focused { model.isSearchActive = true }
        }

        private var browseBar: some View {
            BottomBar {
                GlassIconButton(.settings, label: "Settings") { model.isShowingSettings = true }
            } center: {
                SearchField(
                    text: $model.searchQuery, focusToken: model.searchFocusToken,
                    onFocusChange: searchFocusChanged)
            } trailing: {
                GlassIconButton(.plus, label: "New item", prominent: true) { model.isShowingNewMenu = true }
                    .accessibilityIdentifier("panel-new")
                    .popover(isPresented: $model.isShowingNewMenu, attachmentAnchor: .rect(.bounds), arrowEdge: .bottom)
                {
                    NewItemMenu(model: model)
                }
            }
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
            listStyle(.plain).scrollContentBackground(.hidden).contentMargins(.bottom, 12, for: .scrollContent)
        }
    }
#endif
