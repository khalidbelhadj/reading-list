import Foundation

/// A card read out of notes.
public struct ParsedCard: Equatable, Sendable {
    /// Nil when the block was written by hand without a (safe) one.
    public let id: String?
    public let front: String
    public let back: String
    /// Every attribute besides `id`, in order, kept whenever the card is rewritten.
    public let attributes: [CardAttribute]
}

/// Cards live in notes as fenced `card` blocks (server/docs/card-format.md): this
/// reads them (and the legacy `<card>` form), and writes only the new form.
public enum CardFormat {
    /// Eight lowercase hex characters, as lib/card-id.ts.
    public static func newCardId() -> String {
        String(UUID().uuidString.replacingOccurrences(of: "-", with: "").lowercased().prefix(8))
    }

    public static func parse(_ notes: String) -> [ParsedCard] {
        CardScanner.scan(CardScanner.lines(of: notes)).map { block in
            ParsedCard(
                id: block.id, front: block.front, back: block.back,
                attributes: block.attributes.filter { $0.key != "id" })
        }
    }

    /// A new card block with a fresh id, ready to insert into notes.
    public static func makeCard(front: String, back: String) -> (id: String, block: String) {
        let id = newCardId()
        return (id, write(id: id, front: front, back: back))
    }

    /// The canonical text of one card: the same card always serialises the
    /// same way. An empty side writes no line.
    public static func write(id: String, front: String, back: String, attributes: [CardAttribute] = []) -> String {
        let frontLines = sideLines(front)
        let backLines = sideLines(back)
        let longestRun = (frontLines + backLines).map { $0.drop { $0 == " " }.prefix { $0 == "`" }.count }.max() ?? 0
        let fence = String(repeating: "`", count: max(3, longestRun + 1))
        let opening = ["\(fence)card", serializeAttributes([CardAttribute(key: "id", value: id)] + attributes)]
            .joined(separator: " ")
        return ([opening] + frontLines + ["---"] + backLines + [fence]).joined(separator: "\n")
    }

    /// `id=… key=value …`: bare values where possible, quoted otherwise.
    /// Attributes that could not be read back (bad key, a newline in the
    /// value, a repeated key) are left out.
    static func serializeAttributes(_ attributes: [CardAttribute]) -> String {
        var seen = Set<String>()
        var parts: [String] = []
        for attribute in attributes {
            let validKey =
                !attribute.key.isEmpty
                && attribute.key.allSatisfy { ($0.isASCII && $0.isLowercase) || $0.isNumber || $0 == "-" }
            guard validKey, !attribute.value.contains("\n"), seen.insert(attribute.key).inserted else { continue }
            let value = attribute.value
            let bare = !value.isEmpty && !value.contains { $0.isWhitespace || $0 == "\"" }
            let text =
                bare
                ? value
                : "\""
                    + value.replacingOccurrences(of: "\\", with: "\\\\")
                    .replacingOccurrences(of: "\"", with: "\\\"") + "\""
            parts.append("\(attribute.key)=\(text)")
        }
        return parts.joined(separator: " ")
    }

    /// Fresh ids for cards with none (or an unsafe one), or with one an earlier
    /// card already has; legacy blocks are rewritten in the new form.
    /// Everything else is kept byte for byte.
    public static func normalizeIds(_ notes: String, newId: () -> String = newCardId) -> String {
        var lines = CardScanner.lines(of: notes)
        var seen = Set<String>()
        var replacements: [(ClosedRange<Int>, String)] = []
        for block in CardScanner.scan(lines) {
            let needsNew = block.id.map { seen.contains($0) } ?? true
            let id = needsNew ? newId() : (block.id ?? newId())
            seen.insert(id)
            if block.isLegacy {
                replacements.append((block.lines, write(id: id, front: block.front, back: block.back)))
            } else if needsNew {
                replacements.append((block.lines.lowerBound...block.lines.lowerBound, reopened(block, id: id)))
            }
        }
        for (range, text) in replacements.reversed() {
            lines.replaceSubrange(range, with: text.components(separatedBy: "\n"))
        }
        return lines.joined(separator: "\n")
    }

    /// The notes with one card's sides rewritten, by id; nil when no card
    /// has that id. A legacy block becomes the new form. Unknown attributes
    /// stay, and everything outside the card is kept byte for byte.
    public static func replaceCard(id: String, front: String, back: String, in notes: String) -> String? {
        var lines = CardScanner.lines(of: notes)
        guard let block = CardScanner.scan(lines).first(where: { $0.id == id }) else { return nil }
        let extras = block.attributes.filter { $0.key != "id" }
        lines.replaceSubrange(
            block.lines, with: write(id: id, front: front, back: back, attributes: extras).components(separatedBy: "\n")
        )
        return lines.joined(separator: "\n")
    }

    /// The notes without one card's block, by id (the deck's delete); nil when
    /// no card has that id. A blank line left doubled by the removal is closed.
    public static func removeCard(id: String, from notes: String) -> String? {
        var lines = CardScanner.lines(of: notes)
        guard let block = CardScanner.scan(lines).first(where: { $0.id == id }) else { return nil }
        lines.removeSubrange(block.lines)
        let index = block.lines.lowerBound
        if index > 0, index < lines.count, lines[index - 1].isEmpty, lines[index].isEmpty { lines.remove(at: index) }
        return lines.joined(separator: "\n")
    }

    // MARK: Helpers

    /// The opening line with its id replaced (or added first), other
    /// attributes and the fence kept.
    private static func reopened(_ block: CardBlock, id: String) -> String {
        var attributes = block.attributes
        if let index = attributes.firstIndex(where: { $0.key == "id" }) {
            attributes[index] = CardAttribute(key: "id", value: id)
        } else {
            attributes.insert(CardAttribute(key: "id", value: id), at: 0)
        }
        return "\(block.fence)card \(serializeAttributes(attributes))"
    }

    /// One side as lines to write: blank edges dropped, a `---` line escaped
    /// outside code blocks, and a code block left open closed again so it
    /// cannot swallow the separator.
    private static func sideLines(_ text: String) -> [String] {
        var lines = text.components(separatedBy: "\n")
        while lines.first.map(CardScanner.isBlank) == true { lines.removeFirst() }
        while lines.last.map(CardScanner.isBlank) == true { lines.removeLast() }
        var inner: CardScanner.Fence?
        var result = lines.map { line -> String in
            if let open = inner {
                if CardScanner.closes(line, open) { inner = nil }
                return line
            }
            if let fence = CardScanner.fenceOpening(line) {
                inner = fence
                return line
            }
            return CardScanner.escapeSeparator(line)
        }
        if let open = inner {
            result.append(String(repeating: open.character, count: open.count))
        }
        return result
    }
}
