import SwiftUI

/// One line of inline markdown: bold, italic, code (DM Mono), links (the
/// link colour), and `$math$`, which reads as code.
public struct MarkdownInline: View {
    let text: String
    @Environment(\.textSize) private var size

    public init(text: String) { self.text = text }

    public var body: some View {
        Text(MarkdownInline.attributed(text, size: size))
    }

    static func attributed(_ source: String, size: CGFloat) -> AttributedString {
        let withMath = source.replacingOccurrences(of: #"\$([^$\n]+)\$"#, with: "`$1`", options: .regularExpression)
        var attributed =
            (try? AttributedString(
                markdown: withMath, options: .init(interpretedSyntax: .inlineOnlyPreservingWhitespace)))
            ?? AttributedString(source)
        let runs = attributed.runs.map { ($0.range, $0.inlinePresentationIntent, $0.link) }
        for (range, intent, link) in runs {
            if let intent, intent.contains(.code) {
                attributed[range].font = Typography.mono(size * 0.92)
                attributed[range].backgroundColor = Theme.muted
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

/// Read-only rendered markdown, for card faces in review and previews.
/// A ```card block renders as a card (front above back), never as code;
/// `showsCards: false` is for card sides themselves.
public struct MarkdownView: View {
    let text: String
    var showsCards = true

    public init(text: String, showsCards: Bool = true) {
        self.text = text
        self.showsCards = showsCards
    }

    public var body: some View {
        let blocks = MarkdownParser.parse(text)
        VStack(alignment: .leading, spacing: 8) {
            ForEach(Array(blocks.enumerated()), id: \.offset) { _, block in
                MarkdownBlockView(block: block, showsCards: showsCards)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

private struct MarkdownBlockView: View {
    let block: MarkdownBlock
    let showsCards: Bool

    var body: some View {
        switch block {
        case .heading(let level, let text):
            MarkdownInline(text: text)
                .textStyle(level == 1 ? .heading : level == 2 ? .title : .body, .semibold)
                .padding(.top, 4)
        case .paragraph(let text):
            MarkdownInline(text: text).textStyle(.body)
        case .bullets(let items):
            list(items.map { ("•", $0) })
        case .numbered(let items):
            list(items.enumerated().map { ("\($0.offset + 1).", $0.element) })
        case .tasks(let items):
            tasks(items)
        case .quote(let text):
            HStack(alignment: .top, spacing: 10) {
                Rectangle().fill(Theme.fg(0.15)).frame(width: 2)
                MarkdownInline(text: text)
                    .textStyle(.body)
                    .foregroundStyle(Theme.mutedForeground)
            }
        case .code(let language, let source):
            codeBox(language: language, source: source)
        case .math(let source):
            codeBox(language: nil, source: source, syntax: "latex")
        case .card(_, let front, let back):
            if showsCards {
                CardBlock(front: front, back: back)
            } else {
                codeBox(language: "card", source: "\(front)\n---\n\(back)")
            }
        }
    }

    /// `syntax` colours the code when it differs from the label (math has no label).
    private func codeBox(language: String?, source: String, syntax: String? = nil) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            if let language {
                Text(language)
                    .textStyle(.micro, .medium)
                    .foregroundStyle(Theme.mutedForeground)
            }
            Text(AttributedString.highlightingCode(source, language: syntax ?? language))
                .font(Typography.mono(Theme.isPhone ? 14 : 12))
                .textSelection(.enabled)
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.fg(0.04), in: Theme.controlShape)
    }

    private func tasks(_ items: [(done: Bool, text: String)]) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            ForEach(items.indices, id: \.self) { index in
                HStack(alignment: .top, spacing: 8) {
                    Theme.shape(4)
                        .fill(items[index].done ? Theme.primary : Theme.fg(0.08))
                        .frame(width: 14, height: 14)
                        .overlay {
                            if items[index].done {
                                Icon(.checkBold, size: 10).foregroundStyle(Theme.primaryForeground)
                            }
                        }
                        .padding(.top, 2)
                    MarkdownInline(text: items[index].text)
                        .textStyle(.body)
                        .strikethrough(items[index].done)
                        .foregroundStyle(items[index].done ? Theme.mutedForeground : Theme.foreground)
                }
            }
        }
    }

    private func list(_ items: [(String, String)]) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            ForEach(items.indices, id: \.self) { index in
                HStack(alignment: .top, spacing: 6) {
                    Text(items[index].0)
                        .frame(minWidth: 12, alignment: .trailing)
                        .foregroundStyle(Theme.mutedForeground)
                    MarkdownInline(text: items[index].1)
                        // Beside the marker, the text can be measured one line high and cut off with
                        // an ellipsis; it always takes the height its lines need.
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .textStyle(.body)
            }
        }
        .padding(.leading, 4)
    }
}
