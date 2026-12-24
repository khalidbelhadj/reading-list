import Foundation
import ReadingCore

/// Making, removing and unwrapping flashcards in the notes. A card is a
/// fenced block (server/docs/card-format.md); ReadingCore writes it.
enum CardCommands {
    /// True when a card can be made at the selection: not inside another
    /// block (a card, a sticky or code).
    static func canMakeCard(in context: EditorContext) -> Bool {
        context.selectedLines.allSatisfy { context.document.lines[$0].block == nil }
    }

    /// The selection becomes the front of a new card and the caret lands in
    /// the empty back. Whole lines are converted in place. A selection inside
    /// a paragraph (or a bare caret in one) leaves the paragraph alone and puts
    /// the card right after it. A bare caret gets an empty card, with the
    /// caret in the front.
    static func make(in context: EditorContext, newID: () -> String = CardFormat.newCardId) -> EditorEdit? {
        guard canMakeCard(in: context) else { return nil }
        var range = trimmedSelection(in: context)
        let front = context.substring(range)
        var lead: String
        if coversWholeLines(range, in: context) {
            range = wholeLines(range, in: context)
            lead = leadingBreak(before: range.location, in: context)
        } else {
            range = NSRange(location: paragraphEnd(after: range, in: context), length: 0)
            lead = "\n\n"
        }
        // The format drops blank edge lines when it reads, so the editor keeps
        // empty lines for an empty side: that is where the caret goes.
        var lines = CardFormat.write(id: newID(), front: front, back: "").components(separatedBy: "\n")
        if front.isEmpty { lines.insert("", at: 1) }
        lines.insert("", at: lines.count - 1)
        let block = lines.joined(separator: "\n")
        let trail = trailingBreak(after: NSMaxRange(range), in: context)
        let caretLine = front.isEmpty ? 1 : lines.count - 2
        let caretOffset = lines.prefix(caretLine).reduce(0) { $0 + $1.utf16.count + 1 }
        let caret = range.location + lead.utf16.count + caretOffset
        return EditorEdit(
            range: range, replacement: lead + block + trail, selection: NSRange(location: caret, length: 0))
    }

    /// The lines a whole-line selection covers, without their last newline, so
    /// stray spaces at the edges go with them.
    private static func wholeLines(_ range: NSRange, in context: EditorContext) -> NSRange {
        guard range.length > 0 else { return range }
        let document = context.document
        let first = document.lines[document.lineIndex(at: range.location)]
        let last = document.lines[document.lineIndex(at: NSMaxRange(range) - 1)]
        return NSRange(location: first.range.location, length: NSMaxRange(last.range) - first.range.location)
    }

    /// A selection that starts and ends at line edges (ignoring spaces), or a
    /// caret on a blank line, can be replaced by the card directly.
    static func coversWholeLines(_ range: NSRange, in context: EditorContext) -> Bool {
        let document = context.document
        let first = document.lines[document.lineIndex(at: range.location)]
        if range.length == 0 { return first.kind == .blank }
        let last = document.lines[document.lineIndex(at: NSMaxRange(range) - 1)]
        let before = NSRange(location: first.range.location, length: range.location - first.range.location)
        let after = NSRange(location: NSMaxRange(range), length: NSMaxRange(last.range) - NSMaxRange(range))
        return context.substring(before).allSatisfy(\.isWhitespace)
            && context.substring(after).allSatisfy(\.isWhitespace)
    }

    /// The end of the paragraph the selection ends in: the last of the
    /// following non-blank lines that are not part of a fenced block.
    static func paragraphEnd(after range: NSRange, in context: EditorContext) -> Int {
        let document = context.document
        var index = document.lineIndex(at: range.length > 0 ? NSMaxRange(range) - 1 : range.location)
        while index + 1 < document.lines.count {
            let next = document.lines[index + 1]
            guard next.kind != .blank, next.block == nil else { break }
            index += 1
        }
        return NSMaxRange(document.lines[index].range)
    }

    static func delete(in context: EditorContext) -> EditorEdit? {
        guard let card = context.document.card(at: context.document.lineIndex(at: context.selection.location)) else {
            return nil
        }
        return removal(of: card, in: context)
    }

    /// Takes a whole block out, with the caret where it was.
    static func removal(of block: Block, in context: EditorContext) -> EditorEdit {
        var range = block.range
        if range.length > 0, range.location > 0, NSMaxRange(range) == context.text.length,
            context.character(at: range.location - 1) == 0x0A
        {
            range = NSRange(location: range.location - 1, length: range.length + 1)
        }
        return EditorEdit(range: range, replacement: "", selection: NSRange(location: range.location, length: 0))
    }

    /// The card's text without its fence: front, then back after a blank line.
    static func unwrap(in context: EditorContext) -> EditorEdit? {
        let document = context.document
        guard let card = document.card(at: document.lineIndex(at: context.selection.location)) else { return nil }
        let lines = document.lines
        var front: [String] = []
        var back: [String] = []
        for index in (card.lines.lowerBound + 1)..<(card.lines.upperBound - 1) {
            let line = lines[index]
            let text = unescaped(context.substring(line.range))
            switch line.kind {
            case .cardSeparator: continue
            default: if line.cardSide == .back { back.append(text) } else { front.append(text) }
            }
        }
        let parts = [trimBlank(front), trimBlank(back)].filter { !$0.isEmpty }
        let terminated = context.character(at: NSMaxRange(card.range) - 1) == 0x0A
        let replacement = parts.joined(separator: "\n\n") + (terminated ? "\n" : "")
        return EditorEdit(
            range: card.range, replacement: replacement, selection: NSRange(location: card.range.location, length: 0))
    }

    // MARK: Helpers

    private static func trimBlank(_ lines: [String]) -> String {
        var lines = lines
        while lines.first?.trimmingCharacters(in: .whitespaces).isEmpty == true { lines.removeFirst() }
        while lines.last?.trimmingCharacters(in: .whitespaces).isEmpty == true { lines.removeLast() }
        return lines.joined(separator: "\n")
    }

    private static func unescaped(_ line: String) -> String {
        line.trimmingCharacters(in: .whitespaces) == "\\---" ? "---" : line
    }

    private static func trimmedSelection(in context: EditorContext) -> NSRange {
        var start = context.selection.location
        var end = NSMaxRange(context.selection)
        func isBlank(_ unit: UInt16?) -> Bool { unit == 0x20 || unit == 0x09 || unit == 0x0A }
        while start < end, isBlank(context.character(at: start)) { start += 1 }
        while end > start, isBlank(context.character(at: end - 1)) { end -= 1 }
        return start == end
            ? NSRange(location: context.selection.location, length: 0) : NSRange(location: start, length: end - start)
    }

    /// A blank line before the card, unless one is there already.
    static func leadingBreak(before location: Int, in context: EditorContext) -> String {
        guard location > 0 else { return "" }
        let previous = context.character(at: location - 1)
        guard previous == 0x0A else { return "\n\n" }
        return context.character(at: location - 2) == 0x0A || location == 1 ? "" : "\n"
    }

    static func trailingBreak(after location: Int, in context: EditorContext) -> String {
        guard location < context.text.length else { return "" }
        guard context.character(at: location) == 0x0A else { return "\n\n" }
        if location + 1 >= context.text.length { return "" }
        return context.character(at: location + 1) == 0x0A ? "" : "\n"
    }
}
