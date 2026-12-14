import DesignKit
import ReadingCore
import SwiftUI

/// Every item on one page, to browse freely: grouped and sorted as the
/// settings say, searchable, with grouping, sorting and read items under
/// the toolbar's view menu. The sidebar keeps the short lists.
struct ItemsPage: View {
    @Bindable var model: AppModel
    @State private var query = ""

    private typealias AppSettings = ReadingCore.Settings

    var body: some View {
        let trimmed = query.trimmingCharacters(in: .whitespaces)
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 0) {
                if trimmed.isEmpty { browse } else { results(trimmed) }
            }
            .frame(maxWidth: Self.columnWidth)
            .padding(.horizontal, 32)
            .padding(.bottom, 24)
            .frame(maxWidth: .infinity)
        }
        .navigationTitle("All items")
        .searchable(text: $query, placement: .toolbar, prompt: "Search items")
        .toolbar {
            ToolbarItem(placement: .primaryAction) { viewMenu }
                .sharedBackgroundVisibility(.hidden)
        }
    }

    private static let columnWidth: CGFloat = 760

    // MARK: Lists

    @ViewBuilder
    private var browse: some View {
        let items = model.recentItems
        if items.isEmpty {
            EmptyState(title: "No items yet", description: "Press New to save a link.")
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
            EmptyState(title: "No matches", description: "Titles, links, notes and cards are all searched.")
                .padding(.top, 40)
        } else {
            header(hits.count == 1 ? "1 match" : "\(hits.count) matches")
            ForEach(hits) { hit in
                row(hit.item, snippet: hit.detail, snippetSource: hit.isCard ? "Card" : nil, highlight: trimmed)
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
        _ item: Item, snippet: String? = nil, snippetSource: String? = nil, highlight: String? = nil
    ) -> some View {
        Button {
            model.openItem(item.id)
        } label: {
            ItemRow(
                title: item.displayTitle, domain: item.domain ?? "", url: item.url,
                storedFaviconURL: item.faviconUrl, starred: item.starred, read: item.read,
                cardCount: model.cardCount(for: item.id), meta: snippet == nil ? age(of: item) : nil,
                density: .comfortable, snippet: snippet, snippetSource: snippetSource, highlight: highlight)
        }
        .buttonStyle(.plain)
        .itemContextMenu(model: model, item: item)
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
            Picker("Group by", selection: setting(\.groupBy)) {
                Text("Date").tag(AppSettings.GroupBy.day)
                Text("Nothing").tag(AppSettings.GroupBy.none)
            }
            Picker("Sort by", selection: setting(\.sortBy)) {
                Text("Newest first").tag(AppSettings.SortBy.createdDescending)
                Text("Oldest first").tag(AppSettings.SortBy.createdAscending)
                Text("Recently updated").tag(AppSettings.SortBy.updatedDescending)
                Text("Least recently updated").tag(AppSettings.SortBy.updatedAscending)
            }
            Divider()
            Toggle("Show read items", isOn: setting(\.showRead))
        } label: {
            Icon(.arrowsSort).foregroundStyle(Theme.mutedForeground)
        }
        // A plain button style, or the toolbar draws its own empty label.
        .menuStyle(.button)
        .buttonStyle(.plain)
        .menuIndicator(.hidden)
        .accessibilityLabel("Group and sort")
        .help("Group and sort")
    }
}
