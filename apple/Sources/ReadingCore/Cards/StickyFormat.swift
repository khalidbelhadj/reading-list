import Foundation

/// Stickies are short notes written in an item's notes as fenced `sticky`
/// blocks (server/docs/sticky-format.md). Nothing else stores them: the last
/// one is read out of the notes and shown under the item in the lists.
public enum StickyFormat {
    /// The last sticky as one line; nil when there is none or it is empty, so
    /// an empty sticky clears the row and keeps the earlier ones.
    public static func current(in notes: String?) -> String? {
        // Most notes have none, and this runs for every row drawn.
        guard let notes, notes.range(of: "sticky", options: .caseInsensitive) != nil else { return nil }
        let lines = CardScanner.lines(of: notes)
        guard let block = blocks(in: lines).last else { return nil }
        let text = lines[block].dropFirst().dropLast()
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
            .joined(separator: " ")
        return text.isEmpty ? nil : text
    }

    /// The line ranges of the stickies, fences included. As with cards, only
    /// closed, top-level blocks count.
    static func blocks(in lines: [String]) -> [ClosedRange<Int>] {
        var found: [ClosedRange<Int>] = []
        var index = 0
        while index < lines.count {
            if let fence = CardScanner.fenceOpening(lines[index]),
                let close = CardScanner.closeIndex(after: index, fence: fence, in: lines)
            {
                let word = fence.info.prefix { !$0.isWhitespace }
                if fence.indent == 0, word.lowercased() == "sticky" { found.append(index...close) }
                index = close + 1
            } else if let legacy = LegacyCard.block(at: index, in: lines) {
                index = legacy.lines.upperBound + 1
            } else {
                index += 1
            }
        }
        return found
    }
}

extension Item {
    /// What its last sticky says, for its row in the lists.
    public var sticky: String? { StickyFormat.current(in: notes) }
}
