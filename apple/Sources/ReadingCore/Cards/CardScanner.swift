import Foundation

/// One `key=value` attribute on a card's opening line.
public struct CardAttribute: Equatable, Hashable, Sendable {
    public let key: String
    public let value: String

    public init(key: String, value: String) {
        self.key = key
        self.value = value
    }
}

/// A card block found in notes: where it sits and what it says.
struct CardBlock: Equatable {
    /// Line indexes, opening line through closing line.
    let lines: ClosedRange<Int>
    let isLegacy: Bool
    /// The opening fence run (``` or ~~~), empty for a legacy block.
    let fence: String
    /// Every attribute in order, `id` included.
    let attributes: [CardAttribute]
    let front: String
    let back: String

    /// The id, when it is a safe one: 1 to 64 of letters, digits, `-` and `_`.
    var id: String? {
        guard let value = attributes.first(where: { $0.key == "id" })?.value,
            !value.isEmpty, value.count <= 64,
            value.allSatisfy({ $0.isASCII && ($0.isLetter || $0.isNumber || $0 == "-" || $0 == "_") })
        else { return nil }
        return value
    }
}

/// Finds the cards in a notes document, in either format. Only top-level
/// blocks count: lines inside any other code fence are content, so an
/// example card shown in a markdown block is never mistaken for a real one.
enum CardScanner {
    struct Fence {
        let character: Character
        let count: Int
        let indent: Int
        let info: String
    }

    static func lines(of notes: String) -> [String] {
        notes.components(separatedBy: "\n")
    }

    /// A line that opens a code fence (up to three spaces of indent).
    static func fenceOpening(_ line: String) -> Fence? {
        var indent = 0
        var rest = Substring(line)
        while rest.first == " ", indent < 4 {
            indent += 1
            rest = rest.dropFirst()
        }
        guard indent <= 3, let character = rest.first, character == "`" || character == "~" else { return nil }
        let count = rest.prefix { $0 == character }.count
        guard count >= 3 else { return nil }
        let info = rest.dropFirst(count).trimmingCharacters(in: .whitespaces)
        if character == "`", info.contains("`") { return nil }
        return Fence(character: character, count: count, indent: indent, info: info)
    }

    /// CommonMark's closing rule: the same character at least as many times,
    /// and nothing else on the line but spaces.
    static func closes(_ line: String, _ fence: Fence) -> Bool {
        var rest = Substring(line)
        var indent = 0
        while rest.first == " " {
            indent += 1
            rest = rest.dropFirst()
        }
        guard indent <= 3 else { return false }
        let run = rest.prefix { $0 == fence.character }.count
        return run >= fence.count && rest.dropFirst(run).allSatisfy { $0 == " " }
    }

    static func closeIndex(after open: Int, fence: Fence, in lines: [String]) -> Int? {
        guard open + 1 < lines.count else { return nil }
        return ((open + 1)..<lines.count).first { closes(lines[$0], fence) }
    }

    static func scan(_ lines: [String]) -> [CardBlock] {
        var blocks: [CardBlock] = []
        var index = 0
        while index < lines.count {
            if let fence = fenceOpening(lines[index]) {
                // A fence that never closes is ordinary text, not a code block
                // that swallows the rest of the notes.
                guard let close = closeIndex(after: index, fence: fence, in: lines) else {
                    index += 1
                    continue
                }
                if let attributes = openingAttributes(fence) {
                    let (front, back) = splitSides(Array(lines[(index + 1)..<close]))
                    blocks.append(
                        CardBlock(
                            lines: index...close, isLegacy: false,
                            fence: String(repeating: fence.character, count: fence.count), attributes: attributes,
                            front: front, back: back))
                }
                index = close + 1
            } else if let legacy = LegacyCard.block(at: index, in: lines) {
                blocks.append(legacy)
                index = legacy.lines.upperBound + 1
            } else {
                index += 1
            }
        }
        return blocks
    }

    // MARK: Opening line

    /// The attributes when this fence is a card: indent zero and the first
    /// word of the info string is `card`, in any case.
    private static func openingAttributes(_ fence: Fence) -> [CardAttribute]? {
        guard fence.indent == 0 else { return nil }
        let word = fence.info.prefix { !$0.isWhitespace }
        guard word.lowercased() == "card" else { return nil }
        return parseAttributes(String(fence.info.dropFirst(word.count)))
    }

    /// `key=value` pairs, a value bare or double-quoted (`\"` and `\\` inside).
    /// A token that does not parse is skipped, the first value of a repeated
    /// key wins.
    static func parseAttributes(_ text: String) -> [CardAttribute] {
        var result: [CardAttribute] = []
        var rest = Substring(text)
        while !rest.isEmpty {
            rest = rest.drop { $0.isWhitespace }
            let key = rest.prefix { ($0.isASCII && $0.isLowercase) || $0.isNumber || $0 == "-" }
            rest = rest.dropFirst(key.count)
            guard !key.isEmpty, rest.first == "=" else {
                rest = rest.drop { !$0.isWhitespace }
                continue
            }
            rest = rest.dropFirst()
            let value: String?
            if rest.first == "\"" {
                rest = rest.dropFirst()
                value = quotedValue(&rest)
            } else {
                let bare = rest.prefix { !$0.isWhitespace }
                rest = rest.dropFirst(bare.count)
                value = bare.isEmpty || bare.contains("\"") ? nil : String(bare)
            }
            if let value, !result.contains(where: { $0.key == key }) {
                result.append(CardAttribute(key: String(key), value: value))
            }
        }
        return result
    }

    /// The text up to the closing quote; nil when there is none or something
    /// other than a space follows it. The rest of that token is skipped.
    private static func quotedValue(_ rest: inout Substring) -> String? {
        var value = ""
        var closed = false
        let start = rest
        while let next = rest.first {
            rest = rest.dropFirst()
            if next == "\"" {
                closed = true
                break
            }
            if next == "\\", let escaped = rest.first, escaped == "\"" || escaped == "\\" {
                value.append(escaped)
                rest = rest.dropFirst()
            } else {
                value.append(next)
            }
        }
        guard closed else {
            rest = start  // an unclosed quote swallows nothing after it
            return nil
        }
        let trailing = rest.prefix { !$0.isWhitespace }
        rest = rest.dropFirst(trailing.count)
        return trailing.isEmpty ? value : nil
    }

    // MARK: Front and back

    /// Split at the first `---` line outside an inner code block.
    static func splitSides(_ body: [String]) -> (front: String, back: String) {
        var inner: Fence?
        var separator: Int?
        for (offset, line) in body.enumerated() {
            if let open = inner {
                if closes(line, open) { inner = nil }
            } else if let fence = fenceOpening(line) {
                inner = fence
            } else if line.trimmingCharacters(in: .whitespaces) == "---" {
                separator = offset
                break
            }
        }
        guard let separator else { return (side(body), "") }
        return (side(Array(body[..<separator])), side(Array(body[(separator + 1)...])))
    }

    /// One side as text: blank-line sentinels become blank lines, a `\---`
    /// line outside a code block loses one backslash, and blank lines at
    /// either end go.
    private static func side(_ lines: [String]) -> String {
        var inner: Fence?
        var cleaned = lines.map { line -> String in
            if let open = inner {
                if closes(line, open) { inner = nil }
                return line
            }
            if let fence = fenceOpening(line) {
                inner = fence
                return line
            }
            if isSentinel(line) { return "" }
            return unescapeSeparator(line)
        }
        while cleaned.first.map(isBlank) == true { cleaned.removeFirst() }
        while cleaned.last.map(isBlank) == true { cleaned.removeLast() }
        return cleaned.joined(separator: "\n")
    }

    /// The editor's stand-in for an empty paragraph: `&nbsp;` or a real no-break space.
    private static func isSentinel(_ line: String) -> Bool {
        let trimmed = line.trimmingCharacters(in: .whitespaces)
        return line.contains("\u{00A0}") ? trimmed.isEmpty : trimmed == "&nbsp;"
    }

    /// `\---` and `\\---` (indent and trailing spaces kept) lose one backslash.
    private static func unescapeSeparator(_ line: String) -> String {
        guard let match = separatorShape(line), !match.slashes.isEmpty else { return line }
        return match.indent + String(match.slashes.dropFirst()) + match.rest
    }

    static func escapeSeparator(_ line: String) -> String {
        guard let match = separatorShape(line) else { return line }
        return match.indent + "\\" + match.slashes + match.rest
    }

    /// A line made of optional spaces, backslashes, then `---` and spaces.
    private static func separatorShape(_ line: String) -> (indent: String, slashes: String, rest: String)? {
        let indent = line.prefix { $0 == " " || $0 == "\t" }
        let afterIndent = line.dropFirst(indent.count)
        let slashes = afterIndent.prefix { $0 == "\\" }
        let tail = afterIndent.dropFirst(slashes.count)
        guard tail.hasPrefix("---"), tail.dropFirst(3).allSatisfy({ $0 == " " || $0 == "\t" }) else { return nil }
        return (String(indent), String(slashes), String(tail))
    }

    static func isBlank(_ line: String) -> Bool { line.trimmingCharacters(in: .whitespaces).isEmpty }
}
