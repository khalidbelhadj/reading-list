import DesignKit
import Foundation

#if os(macOS)
    import AppKit
#else
    import UIKit
#endif

/// How the lines of an equation look. Closed, the first line holds the
/// typeset equation and the others fold away. Open for editing (or not
/// readable), the source shows on a code surface with the live result under it.
@MainActor
enum EquationStyle {
    static func apply(
        _ index: Int, equation: Equation, document: MarkdownDocument, text: NSString, math: MathState,
        to storage: NSTextStorage
    ) {
        let line = document.lines[index]
        let formula = MathFormula(
            latex: text.substring(with: equation.content), isEquation: true, textSize: EditorScale.body)
        let isOpen = math.open?.range.location == equation.range.location
        if !isOpen, formula.metrics != nil {
            applyClosed(line, isFirst: index == equation.lines.lowerBound, formula: formula, to: storage)
        } else {
            let preview = index == equation.lines.upperBound - 1 ? preview(formula, isOpen: isOpen, math: math) : nil
            applySource(index, preview: preview, document: document, text: text, to: storage)
        }
    }

    // MARK: Closed

    private static func applyClosed(
        _ line: MarkdownLine, isFirst: Bool, formula: MathFormula, to storage: NSTextStorage
    ) {
        let style = NSMutableParagraphStyle()
        var attributes: [NSAttributedString.Key: Any] = [.paragraphStyle: style]
        if isFirst {
            let inset = line.inCard ? Metrics.cardInset : 0
            style.firstLineHeadIndent = inset
            style.headIndent = inset
            style.tailIndent = -inset
            attributes[.font] = EditorFonts.font(FontSpec(size: EditorScale.body))
            attributes[.foregroundColor] = EditorColors.text
        } else {
            style.minimumLineHeight = 0.01
            style.maximumLineHeight = 0.01
            style.lineBreakMode = .byClipping
            attributes[.font] = EditorFonts.hidden
            attributes[.foregroundColor] = PlatformColor.clear
        }
        if line.inCard { attributes[.decoration] = BlockDecoration(container: .card) }
        storage.setAttributes(attributes, range: line.fullRange)
        if isFirst { storage.addAttribute(.math, value: MathBox(formula), range: line.range) }
    }

    // MARK: Source

    private static func applySource(
        _ index: Int, preview: EquationPreview?, document: MarkdownDocument, text: NSString, to storage: NSTextStorage
    ) {
        let line = document.lines[index]
        let styling = MarkdownStyler.styling(forLine: index, in: document, text: text)
        var decoration = styling.decoration
        decoration?.preview = preview
        if decoration?.part == .single, decoration?.container == .code {
            decoration?.preview?.sourcePadding = Metrics.linePaddingBottom
        }
        let preview = decoration?.preview
        var attributes = LineAppearance.attributes(for: line, index: index, revealed: true, decoration: decoration)
        if let style = (attributes[.paragraphStyle] as? NSParagraphStyle)?.mutableCopy() as? NSMutableParagraphStyle {
            // Long LaTeX wraps before the surface's edge, as far in as it starts.
            style.tailIndent = -style.headIndent
            if let preview { style.paragraphSpacing = preview.height }
            attributes[.paragraphStyle] = style
        }
        storage.setAttributes(attributes, range: line.fullRange)
        StyleApplier.colorLatex(in: line.range, of: storage)
        for marker in styling.markers where marker.range.length > 0 {
            storage.addAttribute(.foregroundColor, value: EditorColors.marker, range: marker.range)
        }
    }

    private static func preview(_ formula: MathFormula, isOpen: Bool, math: MathState) -> EquationPreview {
        if formula.latex.isEmpty { return EquationPreview(message: "Type LaTeX to see it here") }
        guard let problem = formula.problem else { return EquationPreview(formula: formula) }
        guard isOpen, let shown = MathDraft.readable(formula.latex, isEquation: true) ?? math.lastGood else {
            return EquationPreview(message: problem)
        }
        return EquationPreview(
            formula: MathFormula(latex: shown, isEquation: true, textSize: EditorScale.body),
            isStale: MathDraft.readable(formula.latex, isEquation: true) == nil,
            message: math.isMidCommand ? nil : problem)
    }
}
