import DesignKit
import Foundation

/// The block structure of a text: its lines, classified, and its fenced
/// blocks. Cheap to rebuild on every edit (a line scan), so it is never
/// patched.
struct MarkdownDocument {
    let length: Int
    var lines: [MarkdownLine]
    var blocks: [Block]
    var equations: [Equation] = []
    /// The inline formula being edited: math whatever its LaTeX looks like halfway through.
    var openInline: NSRange?

    /// What an edit can change from afar: fenced blocks and equations.
    var regions: [Block] {
        blocks + equations.map { Block(kind: .equation, lines: $0.lines, range: $0.range) }
    }

    /// The line holding a character offset. The end of the text belongs to
    /// the last line, which is empty when the text ends with a newline.
    func lineIndex(at location: Int) -> Int {
        var low = 0
        var high = lines.count - 1
        while low < high {
            let middle = (low + high + 1) / 2
            if lines[middle].fullRange.location <= location {
                low = middle
            } else {
                high = middle - 1
            }
        }
        return low
    }

    /// Every line a range touches. An empty range touches the line it is in.
    func lineIndices(touching range: NSRange) -> ClosedRange<Int> {
        let start = lineIndex(at: min(range.location, length))
        let end = lineIndex(at: min(max(range.location, NSMaxRange(range) - (range.length > 0 ? 1 : 0)), length))
        return start...max(start, end)
    }

    /// The enclosing card, when the line is inside one.
    func card(at lineIndex: Int) -> Block? {
        guard let blockIndex = lines[lineIndex].block, blocks[blockIndex].kind == .card else { return nil }
        return blocks[blockIndex]
    }

    /// The enclosing sticky, when the line is inside one (its fences included).
    func sticky(at lineIndex: Int) -> Block? {
        guard let blockIndex = lines[lineIndex].block, blocks[blockIndex].kind == .sticky else { return nil }
        return blocks[blockIndex]
    }

    /// The text of a sticky, between its fences.
    func stickyText(_ sticky: Block) -> NSRange {
        let start = lines[sticky.lines.lowerBound + 1].range.location
        return NSRange(location: start, length: NSMaxRange(lines[sticky.lines.upperBound - 2].range) - start)
    }

    /// The card block whose opening fence carries `id=<id>`.
    func cardBlock(id: String, in source: NSString) -> Block? {
        let marker = "id=\(id)"
        return blocks.first { block in
            guard block.kind == .card else { return false }
            let opening = source.substring(with: lines[block.lines.lowerBound].range)
            guard let found = opening.range(of: marker) else { return false }
            let next = opening[found.upperBound...].first
            return next == nil || next == " " || next == "\t" || next == "}"
        }
    }

    func text(of line: MarkdownLine, in source: NSString) -> String {
        source.substring(with: line.range)
    }
}

enum MarkdownParser {
    static func parse(_ text: NSString, openInline: NSRange? = nil) -> MarkdownDocument {
        var lines = splitLines(text)
        var blocks: [Block] = []
        let units = lines.map { characters(of: $0, in: text) }
        var equations = EquationParser(lines: lines, units: units, openInline: openInline)
        var index = 0
        while index < lines.count {
            if let fence = Fence(units[index]) {
                if let end = blockEnd(from: index, fence: fence, units: units) {
                    // A sticky needs its closing fence and a line to write on; until then it is code.
                    let isSticky = fence.isSticky && end > index + 1 && fence.isClosed(by: units[end])
                    let kind: BlockKind = fence.isCard ? .card : isSticky ? .sticky : .code
                    blocks.append(
                        annotate(
                            &lines, kind: kind, from: index, to: end, fence: fence, blockIndex: blocks.count,
                            units: units, equations: &equations))
                    index = end + 1
                    continue
                }
            }
            if let end = equations.parse(at: index, limit: lines.count, in: &lines) {
                index = end + 1
                continue
            }
            apply(LineClassifier.classify(units[index]), to: &lines[index])
            index += 1
        }
        let stickies = blocks.indices.filter { blocks[$0].kind == .sticky }
        for earlier in stickies.dropLast() { blocks[earlier].isCurrent = false }
        return MarkdownDocument(
            length: text.length, lines: lines, blocks: blocks, equations: equations.found, openInline: openInline)
    }

    // MARK: Lines

    private static func splitLines(_ text: NSString) -> [MarkdownLine] {
        var lines: [MarkdownLine] = []
        var start = 0
        let length = text.length
        var location = 0
        let newline = UInt16(0x0A)
        while location < length {
            if text.character(at: location) == newline {
                lines.append(line(start, location, terminated: true))
                start = location + 1
            }
            location += 1
        }
        lines.append(line(start, length, terminated: false))
        return lines
    }

    private static func line(_ start: Int, _ end: Int, terminated: Bool) -> MarkdownLine {
        MarkdownLine(
            range: NSRange(location: start, length: end - start),
            fullRange: NSRange(location: start, length: end - start + (terminated ? 1 : 0)),
            contentStart: start)
    }

    private static func characters(of line: MarkdownLine, in text: NSString) -> [UInt16] {
        var buffer = [UInt16](repeating: 0, count: line.range.length)
        text.getCharacters(&buffer, range: line.range)
        return buffer
    }

    private static func apply(_ result: LineClassifier.Result, to line: inout MarkdownLine) {
        line.kind = result.kind
        line.depth = result.depth
        line.contentStart = line.range.location + result.contentOffset
    }

    // MARK: Blocks

    /// The index of the line that ends a block starting at `start`, or nil
    /// when it is not a block: an unclosed card is plain text, while an
    /// unclosed code block runs to the end of the text.
    private static func blockEnd(from start: Int, fence: Fence, units: [[UInt16]]) -> Int? {
        if start + 1 < units.count {
            for index in (start + 1)..<units.count where fence.isClosed(by: units[index]) { return index }
        }
        return fence.isCard ? nil : units.count - 1
    }

    private static func annotate(
        _ lines: inout [MarkdownLine], kind: BlockKind, from start: Int, to end: Int, fence: Fence,
        blockIndex: Int, units: [[UInt16]], equations: inout EquationParser
    ) -> Block {
        for index in start...end {
            lines[index].block = blockIndex
            lines[index].inCard = kind == .card
        }
        if kind == .card {
            annotateCard(&lines, from: start, to: end, units: units, equations: &equations)
        } else if kind == .sticky {
            for index in start...end { lines[index].kind = .stickyBody }
            lines[start].kind = .stickyOpen
            lines[end].kind = .stickyClose
        } else {
            lines[start].kind = .codeFence(opening: true, language: fence.language)
            let closed = end > start && fence.isClosed(by: units[end])
            if end > start {
                for index in (start + 1)...end {
                    lines[index].kind = closed && index == end ? .codeFence(opening: false, language: "") : .codeBody
                }
            }
        }
        let range = NSRange(
            location: lines[start].fullRange.location,
            length: NSMaxRange(lines[end].fullRange) - lines[start].fullRange.location)
        return Block(kind: kind, lines: start..<(end + 1), range: range)
    }

    private static func annotateCard(
        _ lines: inout [MarkdownLine], from start: Int, to end: Int, units: [[UInt16]],
        equations: inout EquationParser
    ) {
        lines[start].kind = .cardOpen
        lines[end].kind = .cardClose
        var side = CardSide.front
        var inner: Fence?
        for index in (start + 1)..<end {
            lines[index].cardSide = side
            // Already part of an equation that began above.
            if lines[index].equation != nil { continue }
            if let open = inner {
                lines[index].kind =
                    open.isClosed(by: units[index]) ? .codeFence(opening: false, language: "") : .codeBody
                if open.isClosed(by: units[index]) { inner = nil }
            } else if let fence = Fence(units[index]) {
                inner = fence
                lines[index].kind = .codeFence(opening: true, language: fence.language)
            } else if side == .front, isSeparator(units[index]) {
                lines[index].kind = .cardSeparator
                side = .back
                lines[index].cardSide = nil
            } else if equations.parse(at: index, limit: end, in: &lines) != nil {
                continue
            } else {
                apply(LineClassifier.classify(units[index]), to: &lines[index])
            }
        }
    }

    private static func isSeparator(_ line: [UInt16]) -> Bool {
        let trimmed = line.filter { !Ch.isSpace($0) }
        return trimmed == [Ch.dash, Ch.dash, Ch.dash]
    }
}
