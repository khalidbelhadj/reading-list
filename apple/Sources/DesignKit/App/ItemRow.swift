import SwiftUI

/// How much an item row shows: `compact` is one line (the Mac's dense list),
/// `comfortable` is a roomier line, `preview` adds a thumbnail with the
/// domain beneath the title (the only row that shows the domain). `single` is the iPhone panel's row: a big favicon and
/// the title on one line with a trailing ellipsis, nothing beneath it except
/// an optional one-line `snippet` (a search match).
public enum ItemRowDensity: String, CaseIterable, Sendable { case compact, comfortable, preview, single }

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
    /// A list's colour: its dot takes the favicon's place.
    var dot: Color?
    /// "13m ago": whatever the caller wants said on the right.
    var meta: String?
    var density: ItemRowDensity = .compact
    var selected = false
    var snippet: String?
    /// "Card" or "Notes": where the snippet came from, in muted text before it.
    var snippetSource: String?
    /// The search query, so matches in the title and snippet are emphasised.
    var highlight: String?
    /// The caller is drawing controls over the row's end (quick actions on hover).
    var hidesTrailing = false
    /// The item's little note, on a line of its own; a search match takes its place.
    var sticky: String?
    @State private var hovering = false

    public init(
        title: String, domain: String, url: String, storedFaviconURL: String? = nil, starred: Bool = false,
        read: Bool = false, cardCount: Int = 0, meta: String? = nil, density: ItemRowDensity = .compact,
        selected: Bool = false, snippet: String? = nil, snippetSource: String? = nil, highlight: String? = nil,
        dot: Color? = nil, hidesTrailing: Bool = false, sticky: String? = nil
    ) {
        self.dot = dot
        self.hidesTrailing = hidesTrailing
        self.sticky = sticky
        self.snippetSource = snippetSource
        self.highlight = highlight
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
        self.snippet = snippet
    }

    private var displayTitle: String { title.isEmpty ? "Untitled" : title }

    public var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            line
            // Under the whole line, so the favicon stays level with the title.
            if let sticky, snippet == nil, density != .preview {
                StickyPill(text: sticky)
                    .padding(.leading, leadingWidth + spacing)
                    // The iPhone's row is taller than its title.
                    .padding(.top, density == .single ? -6 : 0)
                    .padding(.bottom, Theme.isPhone ? 8 : 5)
            }
        }
        .foregroundStyle(Theme.foreground)
        .padding(.horizontal, Theme.isPhone ? 12 : 8)
        .selectionBackground(selected: selected, hovering: hovering)
        .animation(Theme.popMotion, value: starred)
        // A read item only has a quieter title (still AA): the favicon and the row keep full strength.
        .contentShape(Theme.controlShape)
        .onHover { hovering = $0 }
    }

    private var spacing: CGFloat { Theme.isPhone ? 12 : 8 }

    private var line: some View {
        HStack(alignment: .center, spacing: spacing) {
            leading
            VStack(alignment: .leading, spacing: 2) {
                Text(titleText)
                    .textStyle(.body)
                    .foregroundStyle(read ? Theme.mutedForeground : Theme.foreground)
                    .modifier(TitleLines(density: density))
                if let snippet, density == .single || density == .compact {
                    Text(snippetText(snippet))
                        .textStyle(Theme.isPhone ? .small : .micro).foregroundStyle(Theme.mutedForeground)
                        .lineLimit(1)
                } else if density == .preview, !domain.isEmpty {
                    detail
                }
                if let sticky, density == .preview { StickyPill(text: sticky).padding(.top, 2) }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            if hidesTrailing {
                // Room for the controls laid over the end, so the title fades out before them.
                Color.clear.frame(width: RowQuickActions.width(hasLink: !url.isEmpty) - 4, height: 1)
            } else {
                trailing
            }
        }
        .padding(.vertical, verticalPadding)
        .frame(minHeight: density == .compact ? Theme.listRowHeight : density == .single ? 40 : nil)
    }

    private var titleText: AttributedString {
        guard let highlight, !highlight.isEmpty else { return AttributedString(displayTitle) }
        return .highlighting(displayTitle, matching: highlight)
    }

    private func snippetText(_ snippet: String) -> AttributedString {
        var text = AttributedString(snippet)
        if let highlight, !highlight.isEmpty { text = .highlighting(snippet, matching: highlight) }
        guard let snippetSource else { return text }
        var label = AttributedString(snippetSource + "  ")
        label.font = nil
        return label + text
    }

    private var verticalPadding: CGFloat {
        switch density {
        case .compact: snippet == nil ? 0 : 4
        case .comfortable: Theme.isPhone ? 10 : 3
        case .single: 4
        case .preview: 6
        }
    }

    private var leadingWidth: CGFloat {
        switch density {
        case .compact: Theme.isPhone ? 28 : 16
        case .comfortable: Theme.isPhone ? 28 : 18
        case .single, .preview: 24
        }
    }

    @ViewBuilder
    private var leading: some View {
        if let dot, density == .preview {
            ListThumbnail(color: dot)
        } else if let dot {
            ListDot(dot, size: leadingWidth)
        } else if density == .preview {
            ItemThumbnail(url: url, title: title)
        } else {
            Favicon(url: url, storedFaviconURL: storedFaviconURL, size: leadingWidth)
        }
    }

    private var detail: some View {
        HStack(spacing: 6) {
            Text(domain)
                .lineLimit(1)
            if let meta {
                Text(meta).fixedSize()
            }
        }
        .textStyle(Theme.isPhone ? .small : .micro)
        .foregroundStyle(Theme.mutedForeground)
    }

    private var trailing: some View {
        HStack(spacing: 8) {
            ItemMarks(cardCount: cardCount, starred: starred)
            if let meta, density == .compact || density == .comfortable {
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
        } else if density == .single {
            content.lineLimit(1).truncationMode(.tail).frame(maxWidth: .infinity, alignment: .leading)
        } else {
            // Two lines beside a thumbnail; one elsewhere on the Mac.
            content.lineLimit(Theme.isPhone || density == .preview ? 2 : 1).frame(
                maxWidth: .infinity, alignment: .leading)
        }
    }
}

/// The marks at the end of a row, an item's or a list's: how many flashcards, and a star.
struct ItemMarks: View {
    let cardCount: Int
    let starred: Bool

    var body: some View {
        if cardCount > 0 {
            HStack(spacing: 3) {
                Icon(.cards, size: 12)
                Text(String(cardCount)).monospacedDigit()
                    .contentTransition(.numericText(value: Double(cardCount)))
                    .animation(Theme.stateMotion, value: cardCount)
            }
            .textStyle(.micro)
            .foregroundStyle(Theme.mutedForeground)
            .accessibilityLabel(cardCount == 1 ? "1 flashcard" : "\(cardCount) flashcards")
        }
        if starred {
            Icon(.starFilled, size: 12).foregroundStyle(Theme.starred)
                .transition(.pop)
                .accessibilityLabel("Starred")
        }
    }
}
