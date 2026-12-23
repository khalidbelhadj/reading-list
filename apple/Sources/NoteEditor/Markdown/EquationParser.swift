import DesignKit
import Foundation

/// Finds the equations of a text while its lines are being classified, by the
/// rules the read-only views use (`MathScanner`).
struct EquationParser {
    private let units: [[UInt16]]
    private let lines: [MathScanner.Line]
    private let isBalanced: Bool
    private(set) var found: [Equation] = []

    /// An empty formula being typed (`$$` with the caret between) looks like a fence; it is not one.
    init(lines: [MarkdownLine], units: [[UInt16]], openInline: NSRange?) {
        self.units = units
        self.lines = zip(lines, MathScanner.classify(lines: units)).map { line, kind in
            if let openInline, NSLocationInRange(openInline.location, line.fullRange) { return .other }
            return kind
        }
        isBalanced = MathScanner.isBalanced(self.lines)
    }

    /// Marks the lines of the equation that starts at `start` and returns its last one; nil when
    /// none does. `limit` is the line it may not reach (the end of a card).
    mutating func parse(at start: Int, limit: Int, in document: inout [MarkdownLine]) -> Int? {
        if lines[start] == .other, let content = MathScanner.singleLine(units[start]) {
            let origin = document[start].range.location
            let range = NSRange(location: origin + content.lowerBound, length: content.count)
            mark(start...start, content: range, in: &document)
            document[start].kind = .equationLine
            return start
        }
        guard let end = MathScanner.closingFence(after: start, in: lines, isBalanced: isBalanced), end < limit,
            // In a card, `---` still ends the front.
            !document[start].inCard || !units[start...end].contains(where: Self.isSeparator)
        else { return nil }
        let first = NSMaxRange(document[start].fullRange)
        let last = max(first, document[end].range.location - 1)
        mark(start...end, content: NSRange(location: first, length: last - first), in: &document)
        for index in start...end {
            document[index].kind = index == start || index == end ? .equationFence : .equationBody
        }
        return end
    }

    private mutating func mark(_ span: ClosedRange<Int>, content: NSRange, in document: inout [MarkdownLine]) {
        for index in span { document[index].equation = found.count }
        let start = document[span.lowerBound].range.location
        let range = NSRange(location: start, length: NSMaxRange(document[span.upperBound].range) - start)
        found.append(Equation(lines: span.lowerBound..<(span.upperBound + 1), range: range, content: content))
    }

    private static func isSeparator(_ line: [UInt16]) -> Bool {
        line.filter { !Ch.isSpace($0) } == [Ch.dash, Ch.dash, Ch.dash]
    }
}
