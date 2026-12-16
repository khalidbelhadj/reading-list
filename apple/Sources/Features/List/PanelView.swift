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

        public init(model: AppModel) { self.model = model }

        private static let recentLimit = 25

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
            let starred = model.starredItems
            let recent = model.recentItems
            let shown = Array(recent.prefix(Self.recentLimit))
            Group {
                if !starred.isEmpty {
                    CollapsibleSectionHeader("Starred", count: starred.count, expanded: $starredExpanded)
                        .padding(.horizontal, Theme.listInset)
                        .plainRow(height: 44)
                    if starredExpanded {
                        ForEach(starred) { itemRow($0) }
                    }
                }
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
            .onAppear { model.rowAppeared(item) }
            .accessibilityIdentifier("panel-row")
            .plainRow(height: snippet == nil ? 40 : 54)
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

        private func setting<Value>(_ keyPath: WritableKeyPath<ReadingCore.Settings, Value>) -> Binding<Value> {
            Binding(
                get: { model.library?.settings[keyPath: keyPath] ?? ReadingCore.Settings()[keyPath: keyPath] },
                set: { value in model.library?.updateSettings { $0[keyPath: keyPath] = value } })
        }

        /// Settings as a drop-down from the gear: theme, sounds, read items, sign out.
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
                Toggle(isOn: setting(\.showRead)) { Label("Show read items", systemImage: "checkmark.circle") }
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
