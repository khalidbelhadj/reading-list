import DesignKit
import Foundation

#if os(macOS)
    import AppKit
#else
    import UIKit
#endif

/// Writes the styling of lines into the text storage as attributes. The text
/// itself is never touched.
@MainActor
enum StyleApplier {
    /// Restyles `lines` of `document`. `reveal` is the lines the caret or
    /// selection is on, whose markers show instead of hiding; `selection`
    /// is the caret or selection itself, for markers shown only beside it. `itemTarget` finds the
    /// item behind a link.
    static func apply(
        _ lines: [Int], document: MarkdownDocument, text: NSString, reveal: ClosedRange<Int>?, selection: NSRange,
        math: MathState, itemTarget: (String) -> ItemLinkTarget? = { _ in nil }, to storage: NSTextStorage
    ) {
        storage.beginEditing()
        let codeTokens = CodeTokenCache()
        for index in lines {
            if let equation = document.lines[index].equation {
                let line = document.lines[index]
                guard line.fullRange.length > 0, NSMaxRange(line.fullRange) <= storage.length else { continue }
                EquationStyle.apply(
                    index, equation: document.equations[equation], document: document, text: text, math: math,
                    to: storage)
                continue
            }
            let revealed = reveal?.contains(index) ?? false
            style(
                index, document: document, text: text, revealed: revealed, selection: selection,
                codeTokens: codeTokens, itemTarget: itemTarget, storage: storage)
        }
        storage.endEditing()
    }

    static func typingAttributes(
        forLine index: Int, document: MarkdownDocument, revealed: Bool
    ) -> [NSAttributedString.Key: Any] {
        var line = document.lines[index]
        // What is typed on a blank line starts a paragraph (an empty note too).
        if line.kind == .blank, !line.inCard { line.kind = .paragraph }
        var attributes = LineAppearance.attributes(for: line, index: index, revealed: revealed, decoration: nil)
        attributes[.decoration] = nil
        return attributes
    }

    private static func style(
        _ index: Int, document: MarkdownDocument, text: NSString, revealed: Bool, selection: NSRange,
        codeTokens: CodeTokenCache, itemTarget: (String) -> ItemLinkTarget?, storage: NSTextStorage
    ) {
        let line = document.lines[index]
        guard line.fullRange.length > 0, NSMaxRange(line.fullRange) <= storage.length else { return }
        let styling = MarkdownStyler.styling(forLine: index, in: document, text: text, codeTokens: codeTokens)
        let base = LineAppearance.attributes(
            for: line, index: index, revealed: revealed, decoration: styling.decoration)
        storage.setAttributes(base, range: line.fullRange)
        applyRuns(
            styling.runs, base: LineAppearance.spec(for: line), openInline: document.openInline,
            itemTarget: itemTarget, to: storage)
        applyMarkers(styling.markers, revealed: revealed, selection: selection, to: storage)
        if let gutter = styling.numberGutter {
            align(gutter, width: Metrics.orderedHang, storage: storage)
            // Numbers are the item's mark, like a bullet's dot: the same quiet colour, not faded syntax.
            storage.addAttribute(.foregroundColor, value: EditorColors.secondary, range: gutter)
        }
        if revealed, line.kind == .bullet { alignBullet(line, text: text, storage: storage) }
    }

    /// A shown "- " takes exactly the bullet dot's hang, so the item's text
    /// stays where it was when the caret arrives.
    private static func alignBullet(_ line: MarkdownLine, text: NSString, storage: NSTextStorage) {
        var start = line.range.location
        while start < line.contentStart, text.character(at: start) == 0x20 { start += 1 }
        let prefix = NSRange(location: start, length: line.contentStart - start)
        if prefix.length >= 2 { align(prefix, width: Metrics.listHang, storage: storage) }
    }

    /// Pads the space after a marker ("1.", "-") with kern so the marker and
    /// its space fill exactly `width`: "1." and "12." then start their text at the same x.
    private static func align(_ prefix: NSRange, width: CGFloat, storage: NSTextStorage) {
        guard NSMaxRange(prefix) <= storage.length else { return }
        let space = NSRange(location: NSMaxRange(prefix) - 1, length: 1)
        let number = NSRange(location: prefix.location, length: prefix.length - 1)
        let numberWidth = storage.attributedSubstring(from: number).size().width
        let spaceWidth = storage.attributedSubstring(from: space).size().width
        storage.addAttribute(.kern, value: max(0, width - numberWidth - spaceWidth), range: space)
    }

    // MARK: Inline runs

    private static func applyRuns(
        _ runs: [StyledRun], base: FontSpec, openInline: NSRange?, itemTarget: (String) -> ItemLinkTarget?,
        to storage: NSTextStorage
    ) {
        guard !runs.isEmpty else { return }
        let cuts = Set(runs.flatMap { [$0.range.location, NSMaxRange($0.range)] }).sorted()
        for (start, end) in zip(cuts, cuts.dropFirst()) {
            let range = NSRange(location: start, length: end - start)
            let covering = runs.filter { NSIntersectionRange($0.range, range).length == range.length }.map(\.style)
            guard !covering.isEmpty else { continue }
            apply(covering, over: base, isOpen: range == openInline, to: range, storage: storage)
            for case .itemLink(let id, let words) in covering {
                let pill = ItemPill(id: id, words: words, target: itemTarget(id), text: spec(of: covering, over: base))
                storage.addAttribute(.itemPill, value: pill, range: range)
            }
        }
    }

    /// The font a link's pill takes after: bold and italic around it count.
    private static func spec(of styles: [InlineStyle], over base: FontSpec) -> FontSpec {
        var spec = base
        if styles.contains(.bold) { spec.weight = max(spec.weight, 650) }
        spec.italic = styles.contains(.italic)
        return spec
    }

    private static func apply(
        _ styles: [InlineStyle], over base: FontSpec, isOpen: Bool, to range: NSRange, storage: NSTextStorage
    ) {
        var spec = base
        var attributes: [NSAttributedString.Key: Any] = [:]
        for style in styles {
            switch style {
            case .bold: spec.weight = max(spec.weight, 650)
            case .italic: spec.italic = true
            case .strike: attributes[.strikethroughStyle] = NSUnderlineStyle.single.rawValue
            case .code:
                spec = FontSpec(size: base.size * 0.92, weight: spec.weight > 500 ? 500 : 400, mono: true)
                attributes[.backgroundColor] = EditorColors.inlineCode
            case .link(let url):
                attributes[.foregroundColor] = EditorColors.link
                attributes[.underlineStyle] = NSUnderlineStyle.single.rawValue
                attributes[.linkURL] = url
            case .image:
                attributes[.foregroundColor] = EditorColors.link
            case .itemLink:
                // Its pill is drawn in place of the text.
                break
            case .math(let latex):
                let formula = MathFormula(latex: latex, isEquation: false, textSize: base.size)
                if !isOpen, formula.metrics != nil {
                    attributes[.math] = MathBox(formula)
                } else {
                    // Being edited, or not readable: the source, as code.
                    spec = FontSpec(size: base.size * 0.92, mono: true)
                    attributes[.backgroundColor] = EditorColors.inlineCode
                }
            case .syntax(let kind):
                attributes[.foregroundColor] = EditorColors.syntax(kind)
            }
        }
        attributes[.font] = EditorFonts.font(spec)
        storage.addAttributes(attributes, range: range)
        if attributes[.math] == nil, styles.contains(where: { if case .math = $0 { true } else { false } }) {
            colorLatex(in: range, of: storage)
        }
    }

    /// Colours the LaTeX in `range` as a `latex` code block's. Nothing in LaTeX that has a
    /// colour spans lines, so an equation can be done a line at a time.
    static func colorLatex(in range: NSRange, of storage: NSTextStorage) {
        let source = (storage.string as NSString).substring(with: range)
        for token in CodeHighlighter.tokens(in: source, language: "latex") {
            storage.addAttribute(
                .foregroundColor, value: EditorColors.syntax(token.kind),
                range: NSRange(location: range.location + token.range.location, length: token.range.length))
        }
    }

    // MARK: Markers

    private static func applyMarkers(
        _ markers: [Marker], revealed: Bool, selection: NSRange, to storage: NSTextStorage
    ) {
        for marker in markers where marker.range.length > 0 && NSMaxRange(marker.range) <= storage.length {
            let hidden: Bool
            switch marker.mode {
            case .hideAlways: hidden = true
            case .hideOffLine: hidden = !revealed
            case .fadeAlways: hidden = false
            case .hideOutsideSpan(let span):
                hidden = !revealed || selection.location > NSMaxRange(span) || NSMaxRange(selection) < span.location
            }
            if hidden {
                storage.addAttributes(
                    [.font: EditorFonts.hidden, .foregroundColor: PlatformColor.clear], range: marker.range)
            } else {
                storage.addAttribute(.foregroundColor, value: EditorColors.marker, range: marker.range)
            }
        }
    }
}
