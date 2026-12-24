import SwiftUI

/// One line of inline markdown: bold, italic, code (DM Mono), links (the
/// link colour), and `$math$`, typeset on the text's baseline.
public struct MarkdownInline: View {
    let text: String
    @Environment(\.textSize) private var size

    public init(text: String) { self.text = text }

    public var body: some View { Self.styled(text, size: size) }

    /// Formulas are taken out before the markdown is read, so their `_` and `*` stay
    /// theirs, and put back where a stand-in character ended up (inside bold, say).
    private static func styled(_ source: String, size: CGFloat) -> Text {
        let (stripped, formulas) = extractMath(source)
        let attributed = attributed(stripped, size: size)
        guard !formulas.isEmpty else { return Text(attributed) }
        var result = Text(verbatim: "")
        var start = attributed.startIndex
        for index in attributed.characters.indices {
            guard let formula = formulas[attributed.characters[index]] else { continue }
            result = Text(
                "\(result)\(Text(AttributedString(attributed[start..<index])))\(text(of: formula, size: size))")
            start = attributed.characters.index(after: index)
        }
        return Text("\(result)\(Text(AttributedString(attributed[start...])))")
    }

    /// LaTeX that can't be read shows as code.
    private static func text(of latex: String, size: CGFloat) -> Text {
        if let formula = MathFormula(latex: latex, isEquation: false, textSize: size).text() { return formula }
        var code = AttributedString(latex)
        code.font = Typography.mono(size * 0.92)
        code.backgroundColor = Theme.fg(0.06)
        return Text(code)
    }

    /// The source with each formula replaced by a character from the private use area, and
    /// what each stands for.
    nonisolated static func extractMath(_ source: String) -> (String, [Character: String]) {
        guard source.contains("$") else { return (source, [:]) }
        let units = Array(source.utf16)
        var output: [UInt16] = []
        var formulas: [Character: String] = [:]
        var index = 0
        while index < units.count {
            let unit = units[index]
            if unit == 0x5C, index + 1 < units.count {
                output += units[index...(index + 1)]
                index += 2
            } else if unit == 0x60 {
                let end = codeSpanEnd(in: units, at: index)
                output += units[index..<end]
                index = end
            } else if let end = addressEnd(in: units, at: index) {
                output += units[index..<end]
                index = end
            } else if let found = MathScanner.inline(in: units, at: index, end: units.count),
                formulas.count < 0x1000, let standIn = Unicode.Scalar(0xE000 + formulas.count)
            {
                formulas[Character(standIn)] = String(decoding: units[found.content], as: UTF16.self)
                output += String(Character(standIn)).utf16
                index = found.range.upperBound
            } else if unit == 0x24 {
                // Both of a pair that opens nothing, or the second would be tried on its own.
                let run = units[index...].prefix { $0 == unit }
                output += run
                index += run.count
            } else {
                output.append(unit)
                index += 1
            }
        }
        return (String(decoding: output, as: UTF16.self), formulas)
    }

    /// Past the address that starts here: a link's `](…)` or a bare url. A dollar in one is
    /// part of it.
    private nonisolated static func addressEnd(in units: [UInt16], at start: Int) -> Int? {
        let rest = units[start...]
        if rest.starts(with: "](".utf16) {
            var depth = 0
            for index in rest.indices.dropFirst() {
                if units[index] == 0x28 { depth += 1 }
                if units[index] == 0x29 { depth -= 1 }
                if depth == 0 { return index + 1 }
            }
            return nil
        }
        guard units[start] == 0x68, rest.starts(with: "http://".utf16) || rest.starts(with: "https://".utf16)
        else { return nil }
        return rest.firstIndex { $0 == 0x20 || $0 == 0x09 || $0 == 0x3E } ?? units.count
    }

    /// Past the code span that opens at `start`, or past its ticks when it never closes.
    private nonisolated static func codeSpanEnd(in units: [UInt16], at start: Int) -> Int {
        func ticks(at index: Int) -> Int { units[index...].prefix { $0 == 0x60 }.count }
        let width = ticks(at: start)
        var index = start + width
        while index < units.count {
            guard units[index] == 0x60 else {
                index += 1
                continue
            }
            let run = ticks(at: index)
            index += run
            if run == width { return index }
        }
        return start + width
    }

    static func attributed(_ source: String, size: CGFloat) -> AttributedString {
        var attributed =
            (try? AttributedString(
                markdown: source, options: .init(interpretedSyntax: .inlineOnlyPreservingWhitespace)))
            ?? AttributedString(source)
        let runs = attributed.runs.map { ($0.range, $0.inlinePresentationIntent, $0.link) }
        for (range, intent, link) in runs {
            if let intent, intent.contains(.code) {
                attributed[range].font = Typography.mono(size * 0.92)
                attributed[range].backgroundColor = Theme.fg(0.06)
            } else if let intent, intent.contains(.stronglyEmphasized) {
                attributed[range].font = Typography.sans(size, .semibold, italic: intent.contains(.emphasized))
            } else if let intent, intent.contains(.emphasized) {
                attributed[range].font = Typography.sans(size, italic: true)
            }
            if link != nil {
                attributed[range].foregroundColor = Theme.link
                attributed[range].underlineStyle = .single
            }
        }
        return attributed
    }
}
