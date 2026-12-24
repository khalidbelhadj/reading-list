import Foundation

/// UTF-16 code units the classifier looks for.
enum Ch {
    static let space: UInt16 = 0x20
    static let tab: UInt16 = 0x09
    static let hash: UInt16 = 0x23
    static let dollar: UInt16 = 0x24
    static let star: UInt16 = 0x2A
    static let plus: UInt16 = 0x2B
    static let dash: UInt16 = 0x2D
    static let dot: UInt16 = 0x2E
    static let underscore: UInt16 = 0x5F
    static let backtick: UInt16 = 0x60
    static let tilde: UInt16 = 0x7E
    static let slash: UInt16 = 0x2F
    static let greater: UInt16 = 0x3E
    static let openBracket: UInt16 = 0x5B
    static let closeBracket: UInt16 = 0x5D
    static let openParen: UInt16 = 0x28
    static let closeParen: UInt16 = 0x29
    static let bang: UInt16 = 0x21
    static let backslash: UInt16 = 0x5C
    static let closeAngle: UInt16 = 0x3E
    static let lowerX: UInt16 = 0x78
    static let upperX: UInt16 = 0x58
    static let rightParenOrder: UInt16 = 0x29

    static func isDigit(_ unit: UInt16) -> Bool { unit >= 0x30 && unit <= 0x39 }
    static func isSpace(_ unit: UInt16) -> Bool { unit == space || unit == tab }
    static func isAlphanumeric(_ unit: UInt16) -> Bool {
        isDigit(unit) || (unit >= 0x41 && unit <= 0x5A) || (unit >= 0x61 && unit <= 0x7A) || unit > 0x7F
    }
    /// What a backslash can escape in CommonMark: ASCII punctuation.
    static func isPunctuation(_ unit: UInt16) -> Bool {
        (0x21...0x2F).contains(unit) || (0x3A...0x40).contains(unit) || (0x5B...0x60).contains(unit)
            || (0x7B...0x7E).contains(unit)
    }
}

/// A fence line: three or more backticks or tildes, then an info string.
struct Fence {
    let character: UInt16
    let count: Int
    let info: String

    var isCard: Bool {
        info.split(separator: " ").first?.lowercased() == "card"
    }

    var isSticky: Bool { language.lowercased() == "sticky" }

    var language: String {
        String(info.split(separator: " ").first ?? "")
    }

    init?(_ line: [UInt16]) {
        var index = 0
        while index < line.count, line[index] == Ch.space, index < 4 { index += 1 }
        guard index <= 3, index < line.count, line[index] == Ch.backtick || line[index] == Ch.tilde else { return nil }
        let character = line[index]
        var end = index
        while end < line.count, line[end] == character { end += 1 }
        guard end - index >= 3 else { return nil }
        let rest = Array(line[end...])
        if character == Ch.backtick, rest.contains(Ch.backtick) { return nil }
        self.character = character
        count = end - index
        info = String(decoding: rest, as: UTF16.self).trimmingCharacters(in: .whitespaces)
    }

    /// CommonMark's closing rule: the same character at least as many
    /// times, and nothing else but spaces.
    func isClosed(by line: [UInt16]) -> Bool {
        var index = 0
        while index < line.count, line[index] == Ch.space { index += 1 }
        guard index <= 3 else { return false }
        var end = index
        while end < line.count, line[end] == character { end += 1 }
        return end - index >= count && line[end...].allSatisfy { $0 == Ch.space }
    }
}

/// Block-level classification of a line that is not part of a fence.
enum LineClassifier {
    struct Result: Equatable {
        var kind: LineKind
        var depth = 0
        var contentOffset = 0
    }

    static func classify(_ line: [UInt16]) -> Result {
        if line.allSatisfy(Ch.isSpace) { return Result(kind: .blank) }
        let (indentChars, indentWidth) = indent(of: line)
        if let heading = heading(line, indentChars) { return heading }
        if isRule(line) { return Result(kind: .rule) }
        if let item = listItem(line, indentChars: indentChars, depth: indentWidth / 2) { return item }
        if let quote = quote(line, indentChars) { return quote }
        return Result(kind: .paragraph)
    }

    private static func indent(of line: [UInt16]) -> (chars: Int, width: Int) {
        var width = 0
        var chars = 0
        for unit in line {
            if unit == Ch.space {
                width += 1
            } else if unit == Ch.tab {
                width += 4
            } else {
                break
            }
            chars += 1
        }
        return (chars, width)
    }

    private static func heading(_ line: [UInt16], _ indent: Int) -> Result? {
        guard indent <= 3 else { return nil }
        var end = indent
        while end < line.count, line[end] == Ch.hash { end += 1 }
        let level = end - indent
        guard level >= 1, level <= 6, end == line.count || line[end] == Ch.space else { return nil }
        let content = end < line.count ? end + 1 : end
        return Result(kind: .heading(level: level), contentOffset: content)
    }

    private static func isRule(_ line: [UInt16]) -> Bool {
        let marks = line.filter { !Ch.isSpace($0) }
        guard marks.count >= 3, let first = marks.first,
            first == Ch.dash || first == Ch.star || first == Ch.underscore
        else { return false }
        return marks.allSatisfy { $0 == first } && line.prefix { $0 == Ch.space }.count <= 3
    }

    private static func listItem(_ line: [UInt16], indentChars: Int, depth: Int) -> Result? {
        guard indentChars < line.count else { return nil }
        let marker = line[indentChars]
        if marker == Ch.dash || marker == Ch.star || marker == Ch.plus {
            guard indentChars + 1 < line.count, line[indentChars + 1] == Ch.space else { return nil }
            if let task = task(line, from: indentChars + 2, depth: depth) { return task }
            return Result(kind: .bullet, depth: depth, contentOffset: indentChars + 2)
        }
        var end = indentChars
        while end < line.count, Ch.isDigit(line[end]), end - indentChars < 9 { end += 1 }
        guard end > indentChars, end + 1 < line.count, line[end] == Ch.dot || line[end] == Ch.rightParenOrder,
            line[end + 1] == Ch.space
        else { return nil }
        let number = Int(String(decoding: line[indentChars..<end], as: UTF16.self)) ?? 1
        return Result(kind: .ordered(number: number), depth: depth, contentOffset: end + 2)
    }

    private static func task(_ line: [UInt16], from start: Int, depth: Int) -> Result? {
        guard start + 2 < line.count, line[start] == Ch.openBracket, line[start + 2] == Ch.closeBracket else {
            return nil
        }
        let state = line[start + 1]
        guard state == Ch.space || state == Ch.lowerX || state == Ch.upperX else { return nil }
        let after = start + 3
        guard after == line.count || line[after] == Ch.space else { return nil }
        let content = after < line.count ? after + 1 : after
        return Result(kind: .task(checked: state != Ch.space), depth: depth, contentOffset: content)
    }

    private static func quote(_ line: [UInt16], _ indent: Int) -> Result? {
        guard indent <= 3, indent < line.count, line[indent] == Ch.greater else { return nil }
        var index = indent
        while index < line.count, line[index] == Ch.greater || line[index] == Ch.space {
            index += 1
            if index < line.count, line[index] == Ch.space, line[index - 1] != Ch.greater { break }
        }
        return Result(kind: .quote, contentOffset: index)
    }
}
