import SwiftUI

#if os(macOS)
    import AppKit
#endif

/// What the palette is doing, told by the query's prefix: none for items,
/// `>` for commands, `/` for search in notes. The caller parses the prefix;
/// the panel only shows which mode it is in.
public enum PaletteMode: Sendable {
    case items, commands, search

    public var prefix: String? {
        switch self {
        case .items: nil
        case .commands: ">"
        case .search: "/"
        }
    }

    var name: String {
        switch self {
        case .items: "Go to item"
        case .commands: "Commands"
        case .search: "Search notes and cards"
        }
    }
}

/// One result. `matches` are character offsets into `title` (and
/// `snippetMatches` into `snippet`) to highlight; a row shows a right-aligned
/// shortcut, or secondary text, or neither.
public struct PaletteRow: Identifiable, Equatable, Sendable {
    public let id: String
    public var title: String
    public var matches: [Range<Int>]
    public var icon: TablerIcon?
    /// Where to find a site icon to show instead of `icon`, best first.
    public var faviconURLs: [URL]
    /// A list's colour, shown as its dot instead of either.
    public var dot: Color?
    /// Ends the row with a check: the choice is on.
    public var isChecked: Bool
    public var detail: String?
    public var shortcut: String?
    public var snippet: String?
    public var snippetMatches: [Range<Int>]

    public init(
        id: String, title: String, matches: [Range<Int>] = [], icon: TablerIcon? = nil, faviconURLs: [URL] = [],
        dot: Color? = nil, isChecked: Bool = false, detail: String? = nil, shortcut: String? = nil,
        snippet: String? = nil, snippetMatches: [Range<Int>] = []
    ) {
        self.id = id
        self.title = title
        self.matches = matches
        self.icon = icon
        self.faviconURLs = faviconURLs
        self.dot = dot
        self.isChecked = isChecked
        self.detail = detail
        self.shortcut = shortcut
        self.snippet = snippet
        self.snippetMatches = snippetMatches
    }
}

public struct PaletteSection: Identifiable, Sendable {
    public let id: String
    public var title: String?
    public var rows: [PaletteRow]

    public init(id: String, title: String? = nil, rows: [PaletteRow]) {
        self.id = id
        self.title = title
        self.rows = rows
    }
}

/// The command palette's panel (VS Code style): a query field with a mode
/// indicator, sections of result rows with the matched characters
/// highlighted, and a keyboard selection. Arrows move, Return picks,
/// Escape closes. Presentation only: the caller owns the query, the mode,
/// the results and what picking does.
public struct PalettePanel: View {
    @Binding var query: String
    var mode: PaletteMode
    var placeholder: String
    var sections: [PaletteSection]
    @Binding var selection: Int
    var emptyText = "No matches"
    var onPick: (String) -> Void
    var onDismiss: () -> Void
    /// Keyed by mode: each mode's field is a new one, and asking it for
    /// focus must be a change, or the new field never gets it.
    @FocusState private var focusedMode: PaletteMode?
    /// Return only counts here; the panel picks. The Mac field keeps the `onSubmit` it had when
    /// its text last changed, so picking there took the row selected before the arrows moved.
    @State private var submissions = 0

    public init(
        query: Binding<String>, mode: PaletteMode, placeholder: String? = nil, sections: [PaletteSection],
        selection: Binding<Int>, emptyText: String = "No matches", onPick: @escaping (String) -> Void,
        onDismiss: @escaping () -> Void
    ) {
        _query = query
        self.mode = mode
        self.placeholder = placeholder ?? mode.name
        self.sections = sections
        _selection = selection
        self.emptyText = emptyText
        self.onPick = onPick
        self.onDismiss = onDismiss
    }

    private var rows: [PaletteRow] { sections.flatMap(\.rows) }
    /// The one selection highlight, sliding between rows.
    @Namespace private var selectionSpace

    public var body: some View {
        let rows = rows
        let current = min(selection, max(0, rows.count - 1))
        VStack(spacing: 8) {
            queryField
            ScrollViewReader { proxy in
                // The last row fades out at the panel's edge instead of being cut off.
                FadingScroll(fade: 20) {
                    VStack(alignment: .leading, spacing: 2) {
                        results(rows: rows, current: current)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .environment(\.selectionNamespace, selectionSpace)
                    .animation(Theme.selectionMotion, value: current)
                }
                .frame(maxHeight: 384)
                .fixedSize(horizontal: false, vertical: true)
                .onChange(of: current) { _, index in
                    if rows.indices.contains(index) { proxy.scrollTo(rows[index].id) }
                }
            }
        }
        .padding(8)
        .frame(maxWidth: 608)
        // Mostly the surface colour, so the page behind never reads through the results.
        .background(Theme.surface.opacity(0.88), in: Theme.surfaceShape)
        .frost()
        // Up and Down, or Control-N and -P. Home, End and / stay with the query field.
        .listKeys { key in
            switch key {
            case .next: move(1, count: rows.count) == .handled
            case .previous: move(-1, count: rows.count) == .handled
            default: false
            }
        }
        .onChange(of: submissions) { if rows.indices.contains(current) { onPick(rows[current].id) } }
        .onKeyPress(.escape) {
            onDismiss()
            return .handled
        }
    }

    /// On the next run of the loop: asked for while the panel is still being
    /// added, the focus loses to whatever had it (the notes, usually).
    private func focusField() {
        Task { @MainActor in
            focusedMode = mode
            #if os(macOS)
                // Focusing selects the field's text; a typed query should read as typed.
                try? await Task.sleep(for: .milliseconds(80))
                Self.moveCaretToEnd()
            #endif
        }
    }

    #if os(macOS)
        /// Only inside a text field's editor, never the notes behind the palette.
        private static func moveCaretToEnd() {
            guard let editor = NSApp.keyWindow?.firstResponder as? NSTextView, editor.isFieldEditor else { return }
            editor.moveToEndOfDocument(nil)
        }
    #endif

    private var queryField: some View {
        HStack(spacing: 8) {
            if let prefix = mode.prefix {
                Text(prefix)
                    .textStyle(.small, .medium)
                    .foregroundStyle(Theme.primary)
                    .frame(width: 20, height: 20)
                    .background(Theme.primary.opacity(0.15), in: Theme.shape(6))
                    .accessibilityLabel(mode.name)
            } else {
                Icon(.search, size: Theme.isPhone ? 18 : 16).foregroundStyle(Theme.mutedForeground)
            }
            TextField(text: $query, prompt: Text(placeholder).foregroundStyle(Theme.mutedForeground)) {
                Text(placeholder)
            }
            .textFieldStyle(.plain)
            .textStyle(.body)
            .focusEffectDisabled()
            .focused($focusedMode, equals: mode)
            // A new field per mode: typing ">" switches mode and empties the
            // query, which an existing field would not redraw (it kept the ">").
            // The new field asks for focus again as it appears.
            .id(mode)
            .onAppear { focusField() }
            // The new field of a new mode: `onAppear` sits outside the `.id`, so it does not fire again.
            .onChange(of: mode) { focusField() }
            #if os(macOS)
                // Coming back to the app re-selects the field's text; keep the caret at the end.
                .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
                    Task { @MainActor in
                        try? await Task.sleep(for: .milliseconds(80))
                        Self.moveCaretToEnd()
                    }
                }
            #endif
            .onSubmit { submissions += 1 }
        }
        .padding(.horizontal, 10)
        .frame(height: Theme.isPhone ? 44 : 32)
        .background(Theme.fg(0.05), in: Theme.controlShape)
    }

    @ViewBuilder
    private func results(rows: [PaletteRow], current: Int) -> some View {
        if rows.isEmpty {
            Text(emptyText)
                .textStyle(.small)
                .foregroundStyle(Theme.mutedForeground)
                .padding(.horizontal, 8)
                .padding(.vertical, 12)
        }
        ForEach(sections) { section in
            if let title = section.title, !section.rows.isEmpty {
                Text(title)
                    .textStyle(.micro, .medium)
                    .foregroundStyle(Theme.mutedForeground)
                    .padding(.horizontal, 8)
                    .padding(.top, 6)
            }
            ForEach(section.rows) { row in
                let index = rows.firstIndex { $0.id == row.id } ?? 0
                PaletteRowView(row: row, selected: index == current)
                    .id(row.id)
                    .onHover { if $0 { selection = index } }
                    .onTapGesture { onPick(row.id) }
            }
        }
    }

    private func move(_ delta: Int, count: Int) -> KeyPress.Result {
        guard count > 0 else { return .handled }
        selection = (min(selection, count - 1) + delta + count) % count
        return .handled
    }
}

/// One palette row; the slash menu's rows are the same.
struct PaletteRowView: View {
    let row: PaletteRow
    let selected: Bool
    var height = Theme.listRowHeight
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: 8) {
                leading.frame(width: 14, height: 14)
                Text(highlighted(row.title, row.matches, base: Theme.foreground))
                    .textStyle(.body)
                    .lineLimit(1)
                    .frame(maxWidth: .infinity, alignment: .leading)
                if let detail = row.detail {
                    Text(detail)
                        .textStyle(.small)
                        .foregroundStyle(Theme.mutedForeground)
                        .lineLimit(1)
                }
                if let shortcut = row.shortcut { ShortcutKeys(shortcut) }
                if row.isChecked { Icon(.check, size: 14).foregroundStyle(Theme.foreground) }
            }
            .frame(height: height - (row.snippet == nil ? 0 : 6))
            if let snippet = row.snippet {
                Text(highlighted(snippet, row.snippetMatches, base: Theme.mutedForeground))
                    .textStyle(.small)
                    .lineLimit(1)
                    .padding(.leading, 22)
                    .padding(.bottom, 4)
            }
        }
        .padding(.horizontal, 8)
        .selectionBackground(selected: selected, fill: Theme.fg(scheme == .dark ? 0.08 : 0.11))
        .contentShape(Theme.controlShape)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(row.isChecked ? .isSelected : [])
    }

    @ViewBuilder
    private var leading: some View {
        if let dot = row.dot {
            ListDot(dot, size: 14)
        } else if !row.faviconURLs.isEmpty {
            CachedImage(row.faviconURLs) { phase in
                if let image = phase.image {
                    image.resizable().scaledToFit()
                } else if case .failure = phase {
                    Icon(.world).foregroundStyle(Theme.mutedForeground)
                } else {
                    Color.clear
                }
            }
            .clipShape(Theme.shape(3))
        } else if let icon = row.icon {
            Icon(icon).foregroundStyle(Theme.mutedForeground)
        }
    }
}

/// `text` with the character ranges picked out in the accent.
func highlighted(_ text: String, _ ranges: [Range<Int>], base: Color) -> AttributedString {
    var attributed = AttributedString(text)
    attributed.foregroundColor = base
    let characters = attributed.characters
    for range in ranges {
        guard range.lowerBound >= 0, range.upperBound <= characters.count else { continue }
        let start = characters.index(characters.startIndex, offsetBy: range.lowerBound)
        let end = characters.index(characters.startIndex, offsetBy: range.upperBound)
        attributed[start..<end].foregroundColor = Theme.primary
    }
    return attributed
}
