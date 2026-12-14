import DesignKit
import ReadingCore
import SwiftUI

/// Every item on one page, to browse freely: a thumbnail per item, grouped
/// and sorted as the settings say, searchable, with grouping, sorting and
/// read items under a view menu (the toolbar's on the Mac; on iPhone, search
/// and the menu sit in the bottom bar, under the thumb). The sidebar keeps the short lists.
struct ItemsPage: View {
    @Bindable var model: AppModel
    @State private var query = ""
    /// Mac: the row the keyboard is on, and asks for the search field's focus.
    @State private var cursor: String?
    @State private var searchFocus = 0

    private typealias AppSettings = ReadingCore.Settings

    var body: some View {
        let trimmed = query.trimmingCharacters(in: .whitespaces)
        ScrollView {
            LazyVStack(alignment: .leading, spacing: Theme.isPhone ? 4 : 2) {
                #if os(iOS)
                    phoneHeader
                #endif
                if trimmed.isEmpty { browse } else { results(trimmed) }
            }
            .frame(maxWidth: Self.columnWidth)
            // Rows close up over a deleted item.
            .animation(Theme.layoutMotion, value: model.library?.items.map(\.id))
            .padding(.horizontal, Theme.isPhone ? 8 : 12)
            .padding(.bottom, 24)
            .frame(maxWidth: .infinity)
        }
        #if os(macOS)
            .pageListKeys(keys(trimmed))
        #endif
        #if os(iOS)
            .safeAreaBar(edge: .bottom, spacing: 0) {
                BottomBar {
                    EmptyView()
                } center: {
                    SearchField(text: $query, placeholder: "Search items")
                } trailing: {
                    viewMenu
                }
            }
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

    #if os(macOS)
        private func keys(_ trimmed: String) -> PageKeys {
            PageKeys(
                model: model, ids: visibleIds(trimmed), cursor: $cursor, query: $query,
                focusSearch: { searchFocus += 1 }, open: { model.openItem($0) })
        }

        /// The rows in the order shown: the date groups one after another, or the matches.
        private func visibleIds(_ trimmed: String) -> [String] {
            guard trimmed.isEmpty else { return model.hits(for: trimmed).map(\.item.id) }
            let items = model.recentItems
            guard let settings = model.library?.settings, settings.groupBy == .day else { return items.map(\.id) }
            return DateGroup.sections(of: items, key: settings.sortBy.key, now: Date()).flatMap { $0.items.map(\.id) }
        }
    #endif

    #if os(iOS)
        /// Below the shell's round buttons.
        private var phoneHeader: some View {
            LargeTitle("All items")
                .padding(.horizontal, 8)
                .padding(.top, 64)
                .padding(.bottom, 4)
        }
    #endif

    // MARK: Lists

    @ViewBuilder
    private var browse: some View {
        let items = model.recentItems
        if items.isEmpty {
            EmptyState(title: "No items yet", description: "Press New to save a link.", alignment: .center)
                .frame(maxWidth: .infinity)
                .padding(.top, 40)
        } else if let settings = model.library?.settings, settings.groupBy == .day {
            ForEach(DateGroup.sections(of: items, key: settings.sortBy.key, now: Date()), id: \.group.key) {
                section in
                header(section.group.label)
                ForEach(section.items) { row($0) }
            }
        } else {
            ForEach(items) { row($0) }
        }
    }

    @ViewBuilder
    private func results(_ trimmed: String) -> some View {
        let hits = model.hits(for: trimmed)
        if hits.isEmpty {
            EmptyState(
                title: "No matches", description: "Titles, links, notes and cards are all searched.", alignment: .center
            )
            .frame(maxWidth: .infinity)
            .padding(.top, 40)
        } else {
            header(hits.count == 1 ? "1 match" : "\(hits.count) matches")
            // A match shows where it was found, so these rows are plain lines, not previews.
            ForEach(hits) { hit in
                row(
                    hit.item, density: Theme.isPhone ? .single : .compact, snippet: hit.detail,
                    snippetSource: hit.isCard ? "Card" : nil, highlight: trimmed)
            }
        }
    }

    private func header(_ title: String) -> some View {
        Text(title)
            .textStyle(.small, .medium)
            .foregroundStyle(Theme.mutedForeground)
            .padding(.horizontal, 8)
            .padding(.top, 20)
            .padding(.bottom, 4)
    }

    private func row(
        _ item: Item, density: ItemRowDensity = .preview, snippet: String? = nil, snippetSource: String? = nil,
        highlight: String? = nil
    ) -> some View {
        Button {
            model.openItem(item.id)
        } label: {
            ItemRow(
                title: item.displayTitle, domain: item.domain ?? "", url: item.url,
                storedFaviconURL: item.faviconUrl, starred: item.starred, read: item.read,
                cardCount: model.cardCount(for: item.id), meta: snippet == nil ? age(of: item) : nil,
                density: density, selected: cursor == item.id, snippet: snippet, snippetSource: snippetSource,
                highlight: highlight)
        }
        .buttonStyle(.plain)
        .itemContextMenu(model: model, item: item)
        .id(item.id)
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
                MenuLabel("Nothing", .list).tag(AppSettings.GroupBy.none)
            } label: {
                MenuLabel("Group by", .layoutList)
            }
            Picker(selection: setting(\.sortBy)) {
                Text("Newest first").tag(AppSettings.SortBy.createdDescending)
                Text("Oldest first").tag(AppSettings.SortBy.createdAscending)
                Text("Recently updated").tag(AppSettings.SortBy.updatedDescending)
                Text("Least recently updated").tag(AppSettings.SortBy.updatedAscending)
            } label: {
                MenuLabel("Sort by", .arrowsSort)
            }
            Divider()
            Toggle(isOn: setting(\.showRead)) { MenuLabel("Show read items", .circleCheck) }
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
