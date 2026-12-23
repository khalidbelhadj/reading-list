import Foundation

/// Where math is in markdown: `$inline$` (or `$$inline$$`) inside a line, and
/// equations, either fenced by lines that are just `$$` or whole on one
/// `$$…$$` line. The notes editor and the read-only views share these rules, so
/// what renders in one renders in the other.
public enum MathScanner {
    /// What a line means for finding equations.
    public enum Line: Equatable, Sendable {
        case fence, blank, other
    }

    private static let dollar: UInt16 = 0x24
    private static let backslash: UInt16 = 0x5C

    private static func isSpace(_ unit: UInt16) -> Bool { unit == 0x20 || unit == 0x09 }
    private static func isDigit(_ unit: UInt16) -> Bool { unit >= 0x30 && unit <= 0x39 }

    // MARK: Inline

    /// A formula in a line: `content` is the LaTeX, `range` has the dollars too.
    public struct Inline: Equatable, Sendable {
        public var range: Range<Int>
        public var content: Range<Int>

        public init(range: Range<Int>, content: Range<Int>) {
            self.range = range
            self.content = content
        }
    }

    /// The formula that opens at `start`, if one does. Pandoc's rule, so prices
    /// stay prices: no space just inside either dollar, and no digit after the
    /// closing one ("$5 and $10" is not math).
    public static func inline(in units: [UInt16], at start: Int, end: Int) -> Inline? {
        guard start < end, units[start] == dollar else { return nil }
        let width = start + 1 < end && units[start + 1] == dollar ? 2 : 1
        let first = start + width
        guard first < end, !isSpace(units[first]), units[first] != dollar else { return nil }
        var index = first
        while index < end {
            if units[index] == backslash {
                index += 2
                continue
            }
            if units[index] == dollar, width == 1 || (index + 1 < end && units[index + 1] == dollar) {
                let after = index + width
                if !isSpace(units[index - 1]), after >= units.count || !isDigit(units[after]) {
                    return Inline(range: start..<after, content: first..<index)
                }
                // A dollar that can't close it: it was a price, not an opening.
                return nil
            }
            index += 1
        }
        return nil
    }

    // MARK: Equations

    /// What each line of a text means. The lines of a code block are never math; those of a
    /// card, which is a fence too, can be.
    public static func classify(lines: [[UInt16]]) -> [Line] {
        var fences: [(unit: UInt16, length: Int, isCard: Bool)] = []
        return lines.map { units in
            let run = fenceRun(units)
            if let fence = fences.last, let run, run.unit == fence.unit, run.length >= fence.length, run.info.isEmpty {
                fences.removeLast()
                return .other
            }
            if let fence = fences.last, !fence.isCard { return .other }
            guard let run else { return classify(units) }
            fences.append((run.unit, run.length, run.info.split(separator: " ").first?.lowercased() == "card"))
            return .other
        }
    }

    /// The three or more backticks or tildes a line starts with, and what follows them.
    private static func fenceRun(_ units: [UInt16]) -> (unit: UInt16, length: Int, info: String)? {
        let line = units[trim(units)]
        guard let unit = line.first, unit == 0x60 || unit == 0x7E else { return nil }
        let length = line.prefix { $0 == unit }.count
        let info = line.dropFirst(length)
        guard length >= 3, unit != 0x60 || !info.contains(0x60) else { return nil }
        return (unit, length, String(decoding: info, as: UTF16.self))
    }

    public static func classify(_ units: [UInt16]) -> Line {
        let trimmed = trim(units)
        if trimmed.isEmpty { return .blank }
        return trimmed.count == 2 && units[trimmed.lowerBound] == dollar && units[trimmed.lowerBound + 1] == dollar
            ? .fence : .other
    }

    /// The LaTeX of a line that is one whole `$$…$$` equation.
    public static func singleLine(_ units: [UInt16]) -> Range<Int>? {
        let trimmed = trim(units)
        guard trimmed.count > 4, units[trimmed.lowerBound + 1] == dollar,
            let found = inline(in: units, at: trimmed.lowerBound, end: trimmed.upperBound),
            found.range == trimmed
        else { return nil }
        return found.content
    }

    /// The fence that closes the one at `start`. With an odd number of fences one of them is
    /// unpaired (usually just typed), and pairing blindly would turn the text up to the next
    /// equation into math: then an equation may not cross a blank line.
    public static func closingFence(after start: Int, in lines: [Line], isBalanced: Bool) -> Int? {
        guard lines[start] == .fence else { return nil }
        for index in (start + 1)..<max(start + 1, lines.count) {
            switch lines[index] {
            case .fence: return index
            case .blank where !isBalanced: return nil
            default: continue
            }
        }
        return nil
    }

    public static func isBalanced(_ lines: [Line]) -> Bool {
        lines.count { $0 == .fence }.isMultiple(of: 2)
    }

    private static func trim(_ units: [UInt16]) -> Range<Int> {
        guard let first = units.firstIndex(where: { !isSpace($0) }),
            let last = units.lastIndex(where: { !isSpace($0) })
        else { return 0..<0 }
        return first..<(last + 1)
    }
}
