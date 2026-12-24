import CoreGraphics
import Foundation

/// Turns a classified line into what the view layer applies: inline runs,
/// syntax markers and the decoration its layout fragment draws. Pure, so it
/// is tested without a view.
enum MarkdownStyler {
    /// `codeTokens` keeps a code block's tokens across the lines of one
    /// restyle pass, so a block is tokenized once, not once per line.
    static func styling(
        forLine index: Int, in document: MarkdownDocument, text: NSString,
        codeTokens: CodeTokenCache = CodeTokenCache()
    ) -> LineStyling {
        let line = document.lines[index]
        var styling = LineStyling()
        let leading = leadingInset(of: line)
        switch line.kind {
        case .blank:
            break
        case .codeBody:
            styling.runs = CodeRuns.runs(forLine: index, in: document, text: text, cache: codeTokens)
        case .paragraph, .heading, .quote, .bullet, .ordered, .task:
            styleText(line, document: document, text: text, into: &styling)
        case .rule:
            styling.markers = [Marker(range: line.range, mode: .hideOffLine)]
        case .codeFence, .cardOpen, .cardSeparator, .cardClose:
            styling.markers = [Marker(range: line.range, mode: .hideOffLine)]
        case .stickyOpen, .stickyClose:
            styling.markers = [Marker(range: line.range, mode: .hideAlways)]
        case .stickyBody:
            break
        // An equation's source, as it shows while it is edited (`EquationStyle` draws it closed).
        case .equationFence:
            styling.markers = [Marker(range: line.range, mode: .fadeAlways)]
        case .equationBody:
            break
        case .equationLine:
            styling.markers = equationLineMarkers(line, document: document)
        }
        styling.decoration =
            stickyDecoration(ofLine: index, in: document) ?? decoration(for: line, leading: leading, document: document)
        if let part = equationPart(ofLine: index, in: document), !line.inCard { styling.decoration?.part = part }
        if var block = styling.decoration, block.container == .code, unclosedEnd(of: line, in: document) == index {
            block.part = block.part == .top ? .single : .bottom
            styling.decoration = block
        }
        return styling
    }

    /// How far the line's text sits in from the column edge because of its
    /// container.
    static func leadingInset(of line: MarkdownLine) -> CGFloat {
        if line.inCard { return Metrics.cardInset }
        if line.kind == .stickyBody { return Metrics.stickyInset }
        if line.kind == .codeBody || line.equation != nil { return Metrics.codeInset }
        if case .codeFence = line.kind { return Metrics.codeInset }
        return 0
    }

    private static func styleText(
        _ line: MarkdownLine, document: MarkdownDocument, text: NSString, into styling: inout LineStyling
    ) {
        var units = [UInt16](repeating: 0, count: line.range.length)
        text.getCharacters(&units, range: line.range)
        let prefixLength = line.contentStart - line.range.location
        // Indentation is drawn by the paragraph style, so the spaces vanish.
        let indentChars = units.prefix { Ch.isSpace($0) }.count
        let isListItem: Bool
        switch line.kind {
        case .bullet, .ordered, .task: isListItem = true
        default: isListItem = false
        }
        if isListItem, indentChars > 0 {
            let indent = NSRange(location: line.range.location, length: indentChars)
            styling.markers.append(Marker(range: indent, mode: .hideAlways))
        }
        let prefix = NSRange(
            location: line.range.location + indentChars, length: max(0, prefixLength - indentChars))
        switch line.kind {
        case .heading, .quote, .bullet:
            styling.markers.append(Marker(range: prefix, mode: .hideOffLine))
        case .ordered:
            styling.markers.append(Marker(range: prefix, mode: .fadeAlways))
            if prefix.length >= 2 { styling.numberGutter = prefix }
        case .task:
            styling.markers.append(Marker(range: prefix, mode: .hideAlways))
        default:
            break
        }
        var parser = InlineParser(line: units, base: line.range.location, openInline: document.openInline)
        parser.parse(from: prefixLength, to: units.count)
        styling.runs = parser.runs
        styling.markers += parser.markers
    }

    private static func decoration(
        for line: MarkdownLine, leading: CGFloat, document: MarkdownDocument
    ) -> BlockDecoration? {
        var decoration = BlockDecoration()
        decoration.container = line.inCard ? .card : (isCode(line.kind) ? .code : nil)
        switch line.kind {
        case .cardOpen:
            decoration.part = .top
        case .cardSeparator:
            decoration.part = .divider
        case .cardClose:
            decoration.part = .bottom
        case .codeFence(let opening, let language):
            if !line.inCard {
                decoration.part = opening ? .top : .bottom
                decoration.label = opening && !language.isEmpty ? language : nil
            }
        case .rule:
            decoration.glyph = .rule
        case .quote:
            decoration.glyph = .quote
            decoration.glyphX = leading
        case .bullet:
            decoration.glyph = .bullet
            decoration.glyphX = leading + CGFloat(line.depth) * Metrics.listIndent
        case .task(let checked):
            decoration.glyph = .task(checked: checked)
            decoration.glyphX = leading + CGFloat(line.depth) * Metrics.listIndent
        default:
            break
        }
        return decoration == BlockDecoration() ? nil : decoration
    }

    /// A sticky of one line is a pill around its text. One of several lines (pasted, or written
    /// elsewhere) is a block as wide as the column. Its fences draw nothing.
    private static func stickyDecoration(ofLine index: Int, in document: MarkdownDocument) -> BlockDecoration? {
        guard let sticky = document.sticky(at: index), document.lines[index].kind == .stickyBody else { return nil }
        let isFirst = index == sticky.lines.lowerBound + 1
        let isLast = index == sticky.lines.upperBound - 2
        var decoration = BlockDecoration(container: .sticky, isFaded: !sticky.isCurrent)
        decoration.part = isFirst && isLast ? .single : isFirst ? .top : isLast ? .bottom : .middle
        if decoration.part == .single, document.lines[index].range.length == 0 {
            decoration.placeholder = "Write a sticky"
        }
        return decoration
    }

    /// The last line of the code block `line` is in, when that block has no
    /// closing fence (it runs to the end of the text): its surface must still
    /// close there.
    private static func unclosedEnd(of line: MarkdownLine, in document: MarkdownDocument) -> Int? {
        guard !line.inCard, let blockIndex = line.block, blockIndex < document.blocks.count else { return nil }
        let last = document.blocks[blockIndex].lines.upperBound - 1
        guard last >= 0, last < document.lines.count else { return nil }
        if case .codeFence(opening: false, _) = document.lines[last].kind { return nil }
        return last
    }

    private static func isCode(_ kind: LineKind) -> Bool {
        switch kind {
        case .codeFence, .codeBody, .equationFence, .equationBody, .equationLine: true
        default: false
        }
    }

    private static func equationPart(ofLine index: Int, in document: MarkdownDocument) -> BlockDecoration.Part? {
        guard let equation = document.lines[index].equation else { return nil }
        let lines = document.equations[equation].lines
        if lines.count == 1 { return .single }
        return index == lines.lowerBound ? .top : index == lines.upperBound - 1 ? .bottom : .middle
    }

    private static func equationLineMarkers(_ line: MarkdownLine, document: MarkdownDocument) -> [Marker] {
        guard let equation = line.equation else { return [] }
        let content = document.equations[equation].content
        let open = NSRange(location: line.range.location, length: content.location - line.range.location)
        let close = NSRange(location: NSMaxRange(content), length: NSMaxRange(line.range) - NSMaxRange(content))
        return [Marker(range: open, mode: .fadeAlways), Marker(range: close, mode: .fadeAlways)]
    }
}
