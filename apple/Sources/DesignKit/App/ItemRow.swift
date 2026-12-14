import SwiftUI

/// How much an item row shows: `compact` is one line (the Mac's dense list),
/// `comfortable` adds the domain beneath (the iPhone default), `preview`
/// adds a thumbnail.
public enum ItemRowDensity: String, CaseIterable, Sendable { case compact, comfortable, preview }

/// An item in a list: favicon, title, domain, and the little state it
/// carries (starred gold star, a muted read row, how many flashcards it
/// has). Presentation only; selection, swipes and menus are the caller's.
public struct ItemRow: View {
    let title: String
    let domain: String
    let url: String
    var storedFaviconURL: String?
    var starred = false
    var read = false
    var cardCount = 0
    /// "13m ago": whatever the caller wants said on the right.
    var meta: String?
    var density: ItemRowDensity = .compact
    var selected = false
    @State private var hovering = false

    public init(
        title: String, domain: String, url: String, storedFaviconURL: String? = nil, starred: Bool = false,
        read: Bool = false, cardCount: Int = 0, meta: String? = nil, density: ItemRowDensity = .compact,
        selected: Bool = false
    ) {
        self.title = title
        self.domain = domain
        self.url = url
        self.storedFaviconURL = storedFaviconURL
        self.starred = starred
        self.read = read
        self.cardCount = cardCount
        self.meta = meta
        self.density = density
        self.selected = selected
    }

    private var displayTitle: String { title.isEmpty ? "Untitled" : title }

    public var body: some View {
        HStack(alignment: .center, spacing: Theme.isPhone ? 12 : 8) {
            leading
            VStack(alignment: .leading, spacing: 2) {
                Text(displayTitle)
                    .textStyle(.body)
                    .modifier(TitleLines(density: density))
                if density != .compact { detail }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            trailing
        }
        .foregroundStyle(Theme.foreground)
        .padding(.horizontal, Theme.isPhone ? 12 : 8)
        .padding(.vertical, verticalPadding)
        .frame(minHeight: density == .compact ? Theme.listRowHeight : nil)
        .background(selected ? Theme.fg(0.07) : hovering ? Theme.fg(0.05) : .clear, in: Theme.controlShape)
        .opacity(read ? 0.5 : 1)
        .contentShape(Theme.controlShape)
        .onHover { hovering = $0 }
    }

    private var verticalPadding: CGFloat {
        switch density {
        case .compact: 0
        case .comfortable: Theme.isPhone ? 10 : 6
        case .preview: 6
        }
    }

    @ViewBuilder
    private var leading: some View {
        switch density {
        case .compact:
            Favicon(url: url, storedFaviconURL: storedFaviconURL, size: Theme.isPhone ? 20 : 14)
        case .comfortable:
            Favicon(url: url, storedFaviconURL: storedFaviconURL, size: Theme.isPhone ? 24 : 18)
        case .preview:
            ItemThumbnail(url: url, title: title)
        }
    }

    private var detail: some View {
        HStack(spacing: 6) {
            Text(domain)
                .lineLimit(1)
            if let meta, density == .comfortable || density == .preview {
                Text(meta).fixedSize()
            }
        }
        .textStyle(Theme.isPhone ? .small : .micro)
        .foregroundStyle(Theme.mutedForeground)
    }

    private var trailing: some View {
        HStack(spacing: 8) {
            if cardCount > 0 {
                HStack(spacing: 3) {
                    Icon(.cards, size: 12)
                    Text(String(cardCount)).monospacedDigit()
                }
                .textStyle(.micro)
                .foregroundStyle(Theme.mutedForeground)
                .accessibilityLabel("\(cardCount) flashcards")
            }
            if starred {
                Icon(.starFilled, size: 12).foregroundStyle(Theme.starred)
                    .accessibilityLabel("Starred")
            }
            if let meta, density == .compact {
                Text(meta)
                    .textStyle(.small)
                    .monospacedDigit()
                    .foregroundStyle(Theme.mutedForeground)
                    .fixedSize()
            }
        }
    }
}

/// Compact titles fade out at the right edge; roomier rows wrap to two lines.
private struct TitleLines: ViewModifier {
    let density: ItemRowDensity

    func body(content: Content) -> some View {
        if density == .compact {
            content.fadeRight()
        } else {
            content.lineLimit(2).frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}
