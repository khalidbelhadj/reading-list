import Foundation

/// A block of markdown, the way the notes and card sides are written.
public enum MarkdownBlock {
    case heading(level: Int, text: String)
    case paragraph(String)
    case bullets([String])
    case numbered([String])
    case tasks([(done: Bool, text: String)])
    case quote(String)
    case code(language: String?, source: String)
    case math(String)
    /// A fenced block whose language is `card` (see server/docs/card-format.md).
    case card(id: String?, front: String, back: String)
}

/// A small block parser for what the notes use: headings, paragraphs, lists
/// and checklists, quotes, fenced code, `$$` math, and ```card blocks.
/// Inline markdown is left to Foundation's parser at render time.
public enum MarkdownParser {
    /// A paragraph's lines as one: a line ending in a backslash (markdown's hard
    /// break) breaks there, any other wraps with a space.
    static func joinParagraph(_ lines: [String]) -> String {
        var result = ""
        for (index, line) in lines.enumerated() {
            if line.hasSuffix("\\"), index < lines.count - 1 {
                result += line.dropLast() + "\n"
            } else {
                result += line + (index < lines.count - 1 ? " " : "")
            }
        }
        return result
    }

    public static func parse(_ text: String) -> [MarkdownBlock] {
        var blocks: [MarkdownBlock] = []
        var paragraph: [String] = []
        func flush() {
            if !paragraph.isEmpty {
                blocks.append(.paragraph(joinParagraph(paragraph)))
                paragraph = []
            }
        }
        let lines = text.components(separatedBy: "\n")
        let mathLines = MathScanner.classify(lines: lines.map { Array($0.utf16) })
        let isBalanced = MathScanner.isBalanced(mathLines)
        var index = 0
        while index < lines.count {
            let trimmed = lines[index].trimmingCharacters(in: .whitespaces)
            if let fence = Fence(opening: trimmed) {
                flush()
                let (body, next) = collect(lines, from: index + 1) { fence.closes($0) }
                blocks.append(fence.block(body: body))
                index = next
            } else if let end = MathScanner.closingFence(after: index, in: mathLines, isBalanced: isBalanced) {
                flush()
                blocks.append(.math(lines[(index + 1)..<end].joined(separator: "\n")))
                index = end + 1
            } else if let equation = singleLineEquation(lines[index]) {
                flush()
                blocks.append(.math(equation))
                index += 1
            } else if trimmed.isEmpty {
                flush()
                index += 1
            } else if let block = simpleBlock(lines, at: index, trimmed: trimmed) {
                flush()
                blocks.append(block.block)
                index = block.next
            } else {
                paragraph.append(trimmed)
                index += 1
            }
        }
        flush()
        return blocks
    }

    /// The LaTeX of a line that is all `$$…$$`.
    private static func singleLineEquation(_ line: String) -> String? {
        let units = Array(line.utf16)
        return MathScanner.singleLine(units).map { String(decoding: units[$0], as: UTF16.self) }
    }

    /// Headings, quotes and lists: blocks decided by their first line.
    private static func simpleBlock(_ lines: [String], at index: Int, trimmed: String) -> (
        block: MarkdownBlock, next: Int
    )? {
        if let heading = heading(trimmed) {
            return (.heading(level: heading.level, text: heading.text), index + 1)
        }
        if trimmed.hasPrefix("> ") {
            let (items, next) = run(lines, from: index) { $0.hasPrefix("> ") ? String($0.dropFirst(2)) : nil }
            return (.quote(items.joined(separator: " ")), next)
        }
        if task(trimmed) != nil {
            let (items, next) = run(lines, from: index, task)
            return (.tasks(items), next)
        }
        if bullet(trimmed) != nil {
            let (items, next) = run(lines, from: index, bullet)
            return (.bullets(items), next)
        }
        if numbered(trimmed) != nil {
            let (items, next) = run(lines, from: index, numbered)
            return (.numbered(items), next)
        }
        return nil
    }

    /// Lines up to (not including) the closing line; returns the index after it.
    private static func collect(_ lines: [String], from start: Int, until isEnd: (String) -> Bool) -> (String, Int) {
        var body: [String] = []
        var index = start
        while index < lines.count, !isEnd(lines[index]) {
            body.append(lines[index])
            index += 1
        }
        return (body.joined(separator: "\n"), index + 1)
    }

    /// Consecutive lines that match, mapped; returns the index after them.
    private static func run<T>(_ lines: [String], from start: Int, _ match: (String) -> T?) -> ([T], Int) {
        var items: [T] = []
        var index = start
        while index < lines.count, let item = match(lines[index].trimmingCharacters(in: .whitespaces)) {
            items.append(item)
            index += 1
        }
        return (items, index)
    }

    private static func heading(_ line: String) -> (level: Int, text: String)? {
        let hashes = line.prefix { $0 == "#" }.count
        guard hashes > 0, hashes <= 3, line.dropFirst(hashes).hasPrefix(" ") else { return nil }
        return (hashes, String(line.dropFirst(hashes + 1)))
    }

    private static func task(_ line: String) -> (done: Bool, text: String)? {
        if line.hasPrefix("- [ ] ") { return (false, String(line.dropFirst(6))) }
        if line.hasPrefix("- [x] ") || line.hasPrefix("- [X] ") { return (true, String(line.dropFirst(6))) }
        return nil
    }

    private static func bullet(_ line: String) -> String? {
        guard task(line) == nil else { return nil }
        if line.hasPrefix("- ") || line.hasPrefix("* ") { return String(line.dropFirst(2)) }
        return nil
    }

    private static func numbered(_ line: String) -> String? {
        let digits = line.prefix { $0.isNumber }
        guard !digits.isEmpty, line.dropFirst(digits.count).hasPrefix(". ") else { return nil }
        return String(line.dropFirst(digits.count + 2))
    }
}

/// An opening code fence: three or more backticks or tildes and an info
/// string. It closes on a line of the same character, at least as long
/// (the CommonMark rule, which the card format uses too).
struct Fence {
    let character: Character
    let length: Int
    let info: String

    init?(opening line: String) {
        guard let first = line.first, first == "`" || first == "~" else { return nil }
        let run = line.prefix { $0 == first }.count
        guard run >= 3 else { return nil }
        character = first
        length = run
        info = String(line.dropFirst(run)).trimmingCharacters(in: .whitespaces)
        // A backtick fence's info string may not contain backticks.
        if first == "`", info.contains("`") { return nil }
    }

    func closes(_ line: String) -> Bool {
        let trimmed = line.trimmingCharacters(in: .whitespaces)
        return trimmed.count >= length && trimmed.allSatisfy { $0 == character }
    }

    func block(body: String) -> MarkdownBlock {
        let words = info.split(separator: " ", maxSplits: 1).map(String.init)
        guard words.first?.lowercased() == "card" else {
            return .code(language: words.first, source: body)
        }
        let (front, back) = CardSplit.split(body)
        return .card(id: Self.attribute("id", in: words.count > 1 ? words[1] : ""), front: front, back: back)
    }

    private static func attribute(_ key: String, in attributes: String) -> String? {
        for part in attributes.split(separator: " ") where part.hasPrefix("\(key)=") {
            return String(part.dropFirst(key.count + 1)).trimmingCharacters(in: CharacterSet(charactersIn: "\""))
        }
        return nil
    }
}

/// Splits a card's body at the first line that is exactly `---` outside a
/// code block inside the card; `\---` on either side reads back as `---`.
enum CardSplit {
    static func split(_ body: String) -> (front: String, back: String) {
        var front: [String] = []
        var back: [String] = []
        var inner: Fence?
        var seenSeparator = false
        for line in body.components(separatedBy: "\n") {
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            if let open = inner {
                if open.closes(line) { inner = nil }
            } else if let open = Fence(opening: trimmed) {
                inner = open
            } else if trimmed == "---", !seenSeparator {
                seenSeparator = true
                continue
            }
            let text = trimmed == "\\---" ? "---" : line
            if seenSeparator { back.append(text) } else { front.append(text) }
        }
        return (clean(front), clean(back))
    }

    private static func clean(_ lines: [String]) -> String {
        lines.joined(separator: "\n").trimmingCharacters(in: .whitespacesAndNewlines)
    }
}
