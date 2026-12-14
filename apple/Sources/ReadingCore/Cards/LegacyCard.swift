import Foundation

/// The old `<card id="…">` block with `<front>` and `<back>` tags, which is
/// read but never written. Tags only count as standalone lines and code
/// fences hide their lines, so `</card>` inside a code block cannot end a
/// card early (the rules of lib/card-parse.ts before the fenced format).
enum LegacyCard {
    private static func trimmed(_ line: String) -> String { line.trimmingCharacters(in: .whitespaces) }

    private static func isFence(_ line: String) -> Bool {
        let text = trimmed(line)
        return text.hasPrefix("```") || text.hasPrefix("~~~")
    }

    /// The opening line's attribute text, or nil when the line is not `<card …>`.
    static func openTag(_ line: String) -> String? {
        let text = trimmed(line)
        guard text.lowercased().hasPrefix("<card"), text.hasSuffix(">"), !text.contains("</") else { return nil }
        let inside = text.dropFirst(5).dropLast()
        guard inside.isEmpty || !(inside.first.map { $0.isLetter || $0.isNumber || $0 == "_" } ?? false) else {
            return nil
        }
        return inside.contains(">") ? nil : String(inside)
    }

    static func legacyId(in attributes: String) -> String? {
        guard
            let range = attributes.range(of: #"\bid\s*=\s*"([^"]+)""#, options: [.regularExpression, .caseInsensitive])
        else { return nil }
        let match = String(attributes[range])
        guard let first = match.firstIndex(of: "\""), let last = match.lastIndex(of: "\""), first < last else {
            return nil
        }
        return String(match[match.index(after: first)..<last])
    }

    static func block(at index: Int, in lines: [String]) -> CardBlock? {
        guard let attributes = openTag(lines[index]), let close = closeIndex(after: index, in: lines) else {
            return nil
        }
        let body = Array(lines[(index + 1)..<close])
        let id = legacyId(in: attributes)
        return CardBlock(
            lines: index...close, isLegacy: true, fence: "",
            attributes: id.map { [CardAttribute(key: "id", value: $0)] } ?? [],
            front: clean(side("front", in: body)), back: clean(side("back", in: body)))
    }

    private static func closeIndex(after open: Int, in lines: [String]) -> Int? {
        var fenced = false
        for index in (open + 1)..<max(open + 1, lines.count) {
            if isFence(lines[index]) {
                fenced.toggle()
            } else if !fenced, trimmed(lines[index]).lowercased() == "</card>" {
                return index
            }
        }
        return nil
    }

    private static func side(_ name: String, in body: [String]) -> String {
        var fenced = false
        var start: Int?
        for (offset, line) in body.enumerated() {
            if isFence(line) {
                fenced.toggle()
            } else if !fenced, trimmed(line).lowercased() == "<\(name)>" {
                start = offset
                break
            }
        }
        guard let start else { return "" }
        fenced = false
        for offset in (start + 1)..<max(start + 1, body.count) {
            if isFence(body[offset]) {
                fenced.toggle()
            } else if !fenced, trimmed(body[offset]).lowercased() == "</\(name)>" {
                return body[(start + 1)..<offset].joined(separator: "\n")
            }
        }
        return ""
    }

    /// Blank-line sentinels (`&nbsp;` lines) out, then trimmed.
    private static func clean(_ text: String) -> String {
        text.components(separatedBy: "\n")
            .map { line in
                let stripped = trimmed(line)
                return stripped == "&nbsp;" || stripped == "\u{00a0}" ? "" : line
            }
            .joined(separator: "\n")
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }
}
