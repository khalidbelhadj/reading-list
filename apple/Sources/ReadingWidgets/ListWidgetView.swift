import DesignKit
import ReadingCore
import SwiftUI
import WidgetKit

/// The reading list as clean rows: favicon, title, site. Every row opens its
/// item; the large size ends in a New button.
public struct ListWidgetView: View {
    let entry: ListEntry
    let family: WidgetFamily
    private let scheme = AppConfig.urlScheme()

    public init(entry: ListEntry, family: WidgetFamily) {
        self.entry = entry
        self.family = family
    }

    private var heading: String {
        switch entry.source {
        case .recent: "Reading list"
        case .starred: "Starred"
        case .unread: "Unread"
        }
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .center) {
                Text(heading).textStyle(.small, .medium).foregroundStyle(Theme.mutedForeground)
                Spacer(minLength: 0)
                if family == .systemMedium {
                    Link(destination: DeepLink.capture.url(scheme: scheme)) {
                        Icon(.plus, size: 15).foregroundStyle(Theme.mutedForeground)
                            .frame(width: 28, height: 18, alignment: .trailing)
                    }
                }
            }
            .padding(.bottom, 6)
            if let rows = entry.rows {
                if rows.isEmpty {
                    emptyNote
                } else {
                    ForEach(rows) { row in
                        Link(destination: DeepLink.item(row.id).url(scheme: scheme)) { rowView(row) }
                    }
                }
            } else {
                Text("Open the app to sign in.").textStyle(.title, .medium).foregroundStyle(Theme.foreground)
            }
            Spacer(minLength: 0)
            if family == .systemLarge { newButton }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .padding(.horizontal, 16)
        .padding(.top, 14)
        .padding(.bottom, family == .systemLarge ? 14 : 8)
    }

    private func rowView(_ row: ListRow) -> some View {
        HStack(spacing: 12) {
            SiteMark(domain: row.domain, favicon: row.favicon, size: 24)
            VStack(alignment: .leading, spacing: 0) {
                Text(row.title).textStyle(.small, .medium).foregroundStyle(Theme.foreground).lineLimit(1)
                Text(row.domain).textStyle(.micro).foregroundStyle(Theme.mutedForeground).lineLimit(1)
            }
            Spacer(minLength: 0)
            if row.starred { Icon(.starFilled, size: 12).foregroundStyle(Theme.starred) }
        }
        .frame(height: family == .systemLarge ? 44 : 38)
        .contentShape(Rectangle())
    }

    private var emptyNote: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(entry.source == .starred ? "Nothing starred" : "Nothing here yet")
                .font(Typography.sans(22, .regular)).tracking(-0.3).foregroundStyle(Theme.foreground)
            Text(entry.source == .starred ? "Star an item to keep it here." : "Save a link to start your list.")
                .textStyle(.small).foregroundStyle(Theme.mutedForeground)
        }
        .padding(.top, 10)
    }

    private var newButton: some View {
        Link(destination: DeepLink.capture.url(scheme: scheme)) {
            HStack(spacing: 6) {
                Icon(.plus, size: 14)
                Text("New").textStyle(.small, .medium)
            }
            .foregroundStyle(Theme.foreground)
            .frame(maxWidth: .infinity)
            .frame(height: 36)
            .background(Theme.fg(0.07), in: Capsule())
        }
    }
}
