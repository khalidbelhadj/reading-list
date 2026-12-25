import DesignKit
import Foundation
import ReadingCore

/// The picker for a link to an item: the `[[query` it replaces and what it offers.
struct ItemPicker: Equatable {
    /// Where the picker opened, and what for.
    struct Opening: Equatable {
        /// The `[[` and what has been typed after it.
        var range: NSRange
        /// The selected words the link is for. They stay as its words, whatever is searched for.
        var words: String?
        /// The brackets were typed, not written by a command: closing the picker leaves them.
        var isTyped = false
    }

    var query: String
    var rows: [PaletteRow]
    var selected = 0

    static let newNoteID = "new-note"
}

/// Writing a link to an item. `[[` marks the place while the item is being chosen.
enum ItemLinkCommands {
    /// Longer than people type to find an item: past this the brackets were not meant for the picker.
    static let maxQueryLength = 60

    /// The two brackets end at `location`, somewhere a link can be.
    static func opens(at location: Int, in context: EditorContext) -> Bool {
        guard context.character(at: location) == Ch.openBracket,
            context.character(at: location - 1) == Ch.openBracket
        else { return false }
        return allowsLink(at: location, in: context)
    }

    /// Links live in prose and cards: code, equations and stickies are plain text.
    static func allowsLink(at location: Int, in context: EditorContext) -> Bool {
        let line = context.document.lines[context.document.lineIndex(at: location)]
        if line.equation != nil { return false }
        switch line.kind {
        case .codeFence, .codeBody, .cardOpen, .cardSeparator, .cardClose, .stickyOpen, .stickyBody, .stickyClose:
            return false
        default: break
        }
        let runs = MarkdownStyler.styling(
            forLine: context.document.lineIndex(at: location), in: context.document, text: context.text
        ).runs
        return !runs.contains { run in
            switch run.style {
            // Between the backticks, and between the dollars.
            case .code: run.range.location <= location && location <= NSMaxRange(run.range)
            case .math: run.range.location < location && location < NSMaxRange(run.range)
            default: false
            }
        }
    }

    /// What is written after the brackets `range` starts with, while the caret is still in it.
    static func query(in range: NSRange, of context: EditorContext, maxLength: Int = maxQueryLength) -> String? {
        let caret = context.selection.location
        let start = range.location + 2
        guard context.selection.length == 0, start <= caret, caret <= NSMaxRange(range),
            NSMaxRange(range) <= context.text.length, NSMaxRange(range) - start <= maxLength,
            context.character(at: range.location) == Ch.openBracket, context.character(at: start - 1) == Ch.openBracket
        else { return nil }
        let query = context.substring(NSRange(location: start, length: NSMaxRange(range) - start))
        guard !query.hasPrefix(" "), !query.contains("\n"), !query.contains("]]"), !query.contains("](") else {
            return nil
        }
        return query
    }

    /// Writes the brackets at the caret, or before the selected words, which become the first search.
    static func begin(in context: EditorContext) -> (edit: EditorEdit, words: String?)? {
        guard allowsLink(at: context.selection.location, in: context) else { return nil }
        var selection = context.selection
        var words: String? = context.substring(selection).trimmingCharacters(in: .whitespaces)
        if let found = words, !found.isEmpty, !found.contains("\n"), !found.contains("](") {
            selection = (context.text as NSString).range(of: found, range: selection)
        } else {
            selection = NSRange(location: NSMaxRange(selection), length: 0)
            words = nil
        }
        return (.replacing(selection, with: "[[" + (words ?? "")), words)
    }

    /// The link in place of the `[[query`. Selected words keep their own formatting.
    static func link(
        to id: String, title: String, words: String?, replacing range: NSRange, in context: EditorContext
    ) -> EditorEdit {
        var link: String
        if var words, !words.contains(where: { "[]".contains($0) }) {
            // A last backslash would escape the bracket after it.
            if words.reversed().prefix(while: { $0 == "\\" }).count.isMultiple(of: 2) == false { words += "\\" }
            link = "[\(words)](\(ItemLink.url(for: id).absoluteString))"
        } else {
            link = ItemLink.markdown(title: words ?? title, id: id)
        }
        // Right before a link, `!` makes it an image and a backslash takes away its bracket.
        let before = range.location - 1
        var range = range
        if context.character(at: before) == Ch.backslash, isEscaped(range.location, in: context) {
            link = "\\" + link
        } else if context.character(at: before) == Ch.bang, !isEscaped(before, in: context) {
            link = "\\!" + link
            range = NSRange(location: before, length: range.length + 1)
        }
        return .replacing(range, with: link)
    }

    private static func isEscaped(_ location: Int, in context: EditorContext) -> Bool {
        var start = location
        while context.character(at: start - 1) == Ch.backslash { start -= 1 }
        return !(location - start).isMultiple(of: 2)
    }
}
