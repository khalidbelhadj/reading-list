import DesignKit
import Foundation
import ReadingCore

/// What the `/` menu offers. Each is an existing editor command (or a line
/// prefix), run as if the `/query` that opened the menu had never been typed.
enum SlashCommand: CaseIterable, Equatable {
    // The menu's order: the app's own blocks first, then the markdown blocks, then inline styles.
    case flashcard, sticky, itemLink
    case heading1, heading2, heading3
    case bulletList, numberedList, taskList, quote
    case codeBlock, equation, divider
    case bold, italic, inlineCode, strikethrough, link, formula

    var title: String {
        switch self {
        case .heading1: "Heading 1"
        case .heading2: "Heading 2"
        case .heading3: "Heading 3"
        case .bulletList: "Bulleted list"
        case .numberedList: "Numbered list"
        case .taskList: "Task list"
        case .quote: "Quote"
        case .codeBlock: "Code block"
        case .divider: "Divider"
        case .flashcard: "Flashcard"
        case .sticky: "Sticky"
        case .bold: "Bold"
        case .italic: "Italic"
        case .inlineCode: "Inline code"
        case .strikethrough: "Strikethrough"
        case .link: "Web link"
        case .itemLink: "Link to item"
        case .equation: "Equation"
        case .formula: "Formula"
        }
    }

    var icon: TablerIcon {
        switch self {
        case .heading1: .h1
        case .heading2: .h2
        case .heading3: .h3
        case .bulletList: .list
        case .numberedList: .listNumbers
        case .taskList: .listCheck
        case .quote: .blockquote
        case .codeBlock: .sourceCode
        case .divider: .minus
        case .flashcard: .cards
        case .sticky: .note
        case .bold: .bold
        case .italic: .italic
        case .inlineCode: .code
        case .strikethrough: .strikethrough
        case .link: .world
        case .itemLink: .link
        case .equation: .sum
        case .formula: .mathFunction
        }
    }

    /// Other names people type for it (markdown habits and other editors).
    var keywords: [String] {
        switch self {
        case .heading1: ["h1", "title"]
        case .heading2: ["h2", "subtitle"]
        case .heading3: ["h3"]
        case .bulletList: ["ul", "unordered", "bullets"]
        case .numberedList: ["ol", "ordered"]
        case .taskList: ["todo", "checkbox", "checklist"]
        case .quote: ["blockquote"]
        case .codeBlock: ["fence", "pre", "snippet"]
        case .divider: ["hr", "rule", "line", "separator"]
        case .flashcard: ["card", "question", "review"]
        case .sticky: ["note", "status", "update"]
        case .bold: ["strong"]
        case .italic: ["emphasis"]
        case .inlineCode: ["monospace"]
        case .strikethrough: ["del", "cross"]
        case .link: ["url", "href"]
        case .itemLink: ["mention", "page", "reference", "backlink"]
        case .equation: ["math", "latex", "tex", "display"]
        case .formula: ["math", "latex", "tex", "inline"]
        }
    }

    /// The key that does the same without the menu, shown beside it.
    var shortcut: String? {
        switch self {
        case .bold: "⌘B"
        case .italic: "⌘I"
        case .inlineCode: "⌘E"
        case .link: "⌘⌥K"
        case .itemLink: "[["
        case .flashcard: "⌘⇧K"
        case .formula: "⌘⇧E"
        default: nil
        }
    }

    /// A card is itself a fenced block with `---` between its sides, so
    /// fences, rules, cards and stickies cannot go inside one.
    var worksInCard: Bool {
        switch self {
        case .codeBlock, .divider, .flashcard, .sticky: false
        default: true
        }
    }

    /// Bold, italic, code, strikethrough, links and formula work where the caret is;
    /// the rest change the whole line.
    var isInline: Bool {
        switch self {
        case .bold, .italic, .inlineCode, .strikethrough, .link, .itemLink, .formula: true
        default: false
        }
    }

    /// The edit on text the `/query` has already been taken out of.
    func edit(in context: EditorContext) -> EditorEdit? {
        switch self {
        case .heading1: LinePrefixCommands.set("# ", in: context)
        case .heading2: LinePrefixCommands.set("## ", in: context)
        case .heading3: LinePrefixCommands.set("### ", in: context)
        case .bulletList: LinePrefixCommands.set("- ", in: context)
        case .numberedList: LinePrefixCommands.set("1. ", in: context)
        case .taskList: LinePrefixCommands.set("- [ ] ", in: context)
        case .quote: LinePrefixCommands.set("> ", in: context)
        case .codeBlock: LinePrefixCommands.codeBlock(in: context)
        case .divider: LinePrefixCommands.divider(in: context)
        case .flashcard: CardCommands.make(in: context)
        case .sticky: StickyCommands.make(in: context)
        case .bold: InlineCommands.toggle("**", in: context)
        case .italic: InlineCommands.toggle("*", in: context)
        case .inlineCode: InlineCommands.toggle("`", in: context)
        case .strikethrough: InlineCommands.toggle("~~", in: context)
        case .link: InlineCommands.link(in: context)
        case .itemLink: ItemLinkCommands.begin(in: context)?.edit
        case .equation: MathCommands.equation(in: context)
        case .formula: MathCommands.formula(in: context)
        }
    }
}

/// A command the menu shows for a query, with the title's matched characters,
/// or the other name it matched by when the title shows no match.
struct SlashMatch: Equatable {
    var command: SlashCommand
    var matches: [Range<Int>]
    var keyword: String?
}

/// The `/` menu's state: the `/query` it replaces and what it shows.
struct SlashMenu: Equatable {
    var range: NSRange
    var query: String
    var items: [SlashMatch]
    var selected = 0
}

/// Finding the `/query` at the caret, matching it against the commands and
/// running the one picked.
enum SlashCommands {
    /// Longer than any title or keyword: past this the slash was not meant
    /// for the menu.
    static let maxQueryLength = 24

    /// A slash just typed opens the menu at the start of a line or after a
    /// space, outside code and stickies (`and/or` and urls stay plain).
    static func canOpen(at location: Int, in context: EditorContext) -> Bool {
        guard context.character(at: location) == Ch.slash else { return false }
        let line = context.document.lines[context.document.lineIndex(at: location)]
        if let block = line.block, context.document.blocks[block].kind != .card { return false }
        if line.equation != nil { return false }
        guard let before = context.character(at: location - 1) else { return true }
        return Ch.isSpace(before) || before == 0x0A
    }

    /// The `/query` from the slash at `anchor` to the caret, while the caret
    /// is still in it: on its line, past the slash, no space typed.
    static func query(anchor: Int, in context: EditorContext) -> (range: NSRange, query: String)? {
        let caret = context.selection.location
        guard context.selection.length == 0, caret > anchor, context.character(at: anchor) == Ch.slash,
            caret - anchor - 1 <= maxQueryLength
        else { return nil }
        let range = NSRange(location: anchor, length: caret - anchor)
        let query = String(context.substring(range).dropFirst())
        guard !query.contains(where: \.isWhitespace) else { return nil }
        return (range, query)
    }

    /// The commands for a query: titles that start with it first, then titles
    /// with a word that does, then other names that do, then (from two
    /// letters) titles that hold its letters in order.
    /// `linksItems`: whether the editor was given items to link to.
    static func matches(_ query: String, inCard: Bool, linksItems: Bool = true) -> [SlashMatch] {
        let needle = query.lowercased()
        let available = SlashCommand.allCases.filter {
            (!inCard || $0.worksInCard) && (linksItems || $0 != .itemLink)
        }
        guard !needle.isEmpty else { return available.map { SlashMatch(command: $0, matches: []) } }
        var ranked: [(tier: Int, score: Int, order: Int, match: SlashMatch)] = []
        for (order, command) in available.enumerated() {
            guard let (tier, match) = rank(command, needle) else { continue }
            // Only loose matches rank by how well the letters line up; the others keep the menu's order.
            let score = tier == 3 ? Fuzzy.match(needle, in: command.title)?.score ?? 0 : 0
            ranked.append((tier, score, order, match))
        }
        ranked.sort { ($0.tier, -$0.score, $0.order) < ($1.tier, -$1.score, $1.order) }
        return ranked.map(\.match)
    }

    private static func rank(_ command: SlashCommand, _ needle: String) -> (Int, SlashMatch)? {
        let title = command.title.lowercased()
        let length = needle.count
        if title.hasPrefix(needle) { return (0, SlashMatch(command: command, matches: [0..<length])) }
        if let start = wordStart(of: needle, in: title) {
            return (1, SlashMatch(command: command, matches: [start..<(start + length)]))
        }
        if let keyword = command.keywords.first(where: { $0.hasPrefix(needle) }) {
            return (2, SlashMatch(command: command, matches: [], keyword: keyword))
        }
        guard length >= 2, let fuzzy = Fuzzy.match(needle, in: command.title) else { return nil }
        return (3, SlashMatch(command: command, matches: fuzzy.ranges))
    }

    /// Where a later word of `title` starts with `needle`, in characters.
    private static func wordStart(of needle: String, in title: String) -> Int? {
        var offset = 0
        for word in title.split(separator: " ", omittingEmptySubsequences: false) {
            if offset > 0, word.hasPrefix(needle) { return offset }
            offset += word.count + 1
        }
        return nil
    }

    /// Takes the `/query` out and runs the command there, as one edit of
    /// the original text. A command with nothing to do (a card inside a
    /// card) leaves just the query removed.
    static func apply(_ command: SlashCommand, replacing slash: NSRange, in context: EditorContext) -> EditorEdit {
        var slash = slash
        // "Some text /card" leaves no stray space at the end of the line.
        if !command.isInline, isLineEnd(NSMaxRange(slash), in: context) {
            while let before = context.character(at: slash.location - 1), Ch.isSpace(before) {
                slash = NSRange(location: slash.location - 1, length: slash.length + 1)
            }
        }
        let stripped = context.text.replacingCharacters(in: slash, with: "")
        let caret = NSRange(location: slash.location, length: 0)
        let inner = EditorContext(text: stripped, selection: caret)
        guard let edit = command.edit(in: inner) else {
            return EditorEdit(range: slash, replacement: "", selection: caret)
        }
        let result = (stripped as NSString).replacingCharacters(in: edit.range, with: edit.replacement)
        var whole = EditorEdit.between(context.text, and: result as NSString, selection: edit.selection)
        whole.opens = edit.opens
        return whole
    }

    private static func isLineEnd(_ location: Int, in context: EditorContext) -> Bool {
        guard let next = context.character(at: location) else { return true }
        return next == 0x0A
    }
}

extension EditorEdit {
    /// The one edit that turns `old` into `new`: what lies between their
    /// common start and common end. Never splits a surrogate pair.
    static func between(_ old: NSString, and new: NSString, selection: NSRange) -> EditorEdit {
        let shorter = min(old.length, new.length)
        var prefix = 0
        while prefix < shorter, old.character(at: prefix) == new.character(at: prefix) { prefix += 1 }
        if prefix > 0, prefix < shorter, UTF16.isLeadSurrogate(old.character(at: prefix - 1)) { prefix -= 1 }
        var suffix = 0
        while suffix < shorter - prefix,
            old.character(at: old.length - 1 - suffix) == new.character(at: new.length - 1 - suffix)
        {
            suffix += 1
        }
        if suffix > 0, suffix < shorter - prefix, UTF16.isTrailSurrogate(old.character(at: old.length - suffix)) {
            suffix -= 1
        }
        let range = NSRange(location: prefix, length: old.length - prefix - suffix)
        let replacement = new.substring(with: NSRange(location: prefix, length: new.length - prefix - suffix))
        return EditorEdit(range: range, replacement: replacement, selection: selection)
    }
}
