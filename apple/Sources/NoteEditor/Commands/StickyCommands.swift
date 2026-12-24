import Foundation

/// Writing stickies in the notes (server/docs/sticky-format.md). The fences
/// around one never show, so the keys that would break into them do what the
/// eye expects of a pill instead. An edit that changes nothing only moves the caret.
enum StickyCommands {
    /// An empty sticky with the caret in it: in place of a blank line, or
    /// after the caret's paragraph.
    static func make(in context: EditorContext) -> EditorEdit? {
        guard CardCommands.canMakeCard(in: context), context.caretLine.equation == nil else { return nil }
        let caret = NSRange(location: context.selection.location, length: 0)
        var range = context.caretLine.range
        var lead = "\n\n"
        if CardCommands.coversWholeLines(caret, in: context) {
            lead = CardCommands.leadingBreak(before: range.location, in: context)
        } else {
            range = NSRange(location: CardCommands.paragraphEnd(after: caret, in: context), length: 0)
        }
        let opening = lead + "```sticky\n"
        let trail = CardCommands.trailingBreak(after: NSMaxRange(range), in: context)
        return EditorEdit(
            range: range, replacement: opening + "\n```" + trail,
            selection: NSRange(location: range.location + opening.utf16.count, length: 0))
    }

    /// A sticky is one line, so Return leaves it for the line below.
    static func returnKey(in context: EditorContext) -> EditorEdit? {
        let document = context.document
        guard context.selection.length == 0,
            let sticky = document.sticky(at: document.lineIndex(at: context.selection.location))
        else { return nil }
        if sticky.lines.upperBound < document.lines.count { return caret(at: NSMaxRange(sticky.range)) }
        return .replacing(NSRange(location: NSMaxRange(sticky.range), length: 0), with: "\n")
    }

    /// What deleting `range` from the caret (by character, word or line) does
    /// when it would cut into a sticky's fences; nil when it would not.
    static func deletion(of range: NSRange, in context: EditorContext) -> EditorEdit? {
        guard context.selection.length == 0, range.length > 0 else { return nil }
        let location = context.selection.location
        let isBackward = range.location < location
        if let sticky = context.document.sticky(at: context.document.lineIndex(at: location)) {
            return deletion(of: range, from: location, isBackward: isBackward, inside: sticky, in: context)
        }
        return isBackward
            ? deletionBelow(range, from: location, in: context) : deletionAbove(range, from: location, in: context)
    }

    private static func deletion(
        of range: NSRange, from location: Int, isBackward: Bool, inside sticky: Block, in context: EditorContext
    ) -> EditorEdit? {
        let text = context.document.stickyText(sticky)
        let end = NSMaxRange(text)
        guard range.location < text.location || NSMaxRange(range) > end else { return nil }
        guard isBackward else { return location >= end ? caret(at: end) : delete(from: location, to: end) }
        if location > text.location { return delete(from: text.location, to: location) }
        // At its start: an empty one goes, one with text becomes a plain paragraph.
        guard text.length > 0 else { return CardCommands.removal(of: sticky, in: context) }
        let isTerminated = sticky.lines.upperBound < context.document.lines.count
        return EditorEdit(
            range: sticky.range, replacement: context.substring(text) + (isTerminated ? "\n" : ""),
            selection: NSRange(location: sticky.range.location, length: 0))
    }

    /// Backwards from under a sticky: up to it, then into its end.
    private static func deletionBelow(_ range: NSRange, from location: Int, in context: EditorContext) -> EditorEdit? {
        let document = context.document
        guard
            let sticky = document.blocks.last(where: {
                $0.kind == .sticky && NSMaxRange($0.range) <= location && range.location < NSMaxRange($0.range)
            }), range.location > sticky.range.location
        else { return nil }
        let below = NSMaxRange(sticky.range)
        if location > below { return delete(from: below, to: location) }
        let end = NSMaxRange(document.stickyText(sticky))
        guard document.lines[sticky.lines.upperBound].range.length == 0 else { return caret(at: end) }
        return EditorEdit(
            range: NSRange(location: below - 1, length: 1), replacement: "",
            selection: NSRange(location: end, length: 0))
    }

    /// Forwards from above a sticky: never pulls its fence up onto a line of text.
    private static func deletionAbove(_ range: NSRange, from location: Int, in context: EditorContext) -> EditorEdit? {
        guard
            let sticky = context.document.blocks.first(where: {
                $0.kind == .sticky && $0.range.location > location && NSMaxRange(range) >= $0.range.location
            }), NSMaxRange(range) < NSMaxRange(sticky.range)
        else { return nil }
        let lineEnd = sticky.range.location - 1
        if location < lineEnd { return delete(from: location, to: lineEnd) }
        let isBlank = context.caretLine.range.length == 0
        return isBlank && NSMaxRange(range) == sticky.range.location ? nil : caret(at: location)
    }

    private static func delete(from start: Int, to end: Int) -> EditorEdit {
        .replacing(NSRange(location: start, length: end - start), with: "")
    }

    private static func caret(at location: Int) -> EditorEdit {
        .replacing(NSRange(location: location, length: 0), with: "")
    }
}
