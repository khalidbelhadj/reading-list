import DesignKit
import Foundation

/// Formulas and equations as edits. Each leaves the new math open, with the
/// caret in it.
enum MathCommands {
    /// `$selection$`, or an empty pair with the caret between.
    static func formula(in context: EditorContext) -> EditorEdit? {
        guard allowsMath(context.caretLine), context.selectedLines.count == 1 else { return nil }
        let selected = context.substring(context.selection)
        // Dollars inside dollars would be neither formula.
        guard !selected.contains("$") else { return nil }
        let latex = selected.trimmingCharacters(in: .whitespaces)
        let start = context.selection.location + (latex.isEmpty ? 0 : selected.prefix { $0 == " " || $0 == "\t" }.count)
        let length = (latex as NSString).length
        return EditorEdit(
            range: latex.isEmpty ? context.selection : NSRange(location: start, length: length),
            replacement: "$" + latex + "$",
            selection: NSRange(location: start + 1 + length, length: 0),
            opens: OpenMath(range: NSRange(location: start, length: length + 2), delimiter: 1, isEquation: false))
    }

    /// An equation block in place of a blank line or of the selected lines, or a blank
    /// line below the caret's.
    static func equation(in context: EditorContext) -> EditorEdit? {
        let lines = context.selectedLines.map { context.document.lines[$0] }
        guard lines.allSatisfy({ allowsMath($0) }), let first = lines.first, let last = lines.last else { return nil }
        let isWrapping = context.selection.length > 0
        let whole = NSRange(location: first.range.location, length: NSMaxRange(last.range) - first.range.location)
        let body = isWrapping ? context.substring(whole).trimmingCharacters(in: .whitespacesAndNewlines) : ""
        let replacesLine = isWrapping || first.kind == .blank
        let range = replacesLine ? whole : NSRange(location: NSMaxRange(first.range), length: 0)
        let lead = replacesLine ? "" : "\n\n"
        let start = range.location + (lead as NSString).length
        let block = "$$\n" + body + "\n$$"
        return EditorEdit(
            range: range, replacement: lead + block,
            selection: NSRange(location: start + 3 + (body as NSString).length, length: 0),
            opens: OpenMath(
                range: NSRange(location: start, length: (block as NSString).length), delimiter: 2, isEquation: true))
    }

    /// Return after a `$$` that nothing closes yet closes it, with the caret inside.
    static func closeOnReturn(in context: EditorContext) -> EditorEdit? {
        let selection = context.selection
        let line = context.caretLine
        guard selection.length == 0, selection.location == NSMaxRange(line.range), isFence(line, in: context),
            !MathScanner.isBalanced(context.document.lines.map { isFence($0, in: context) ? .fence : .other })
        else { return nil }
        return EditorEdit(
            range: selection, replacement: "\n\n$$",
            selection: NSRange(location: selection.location + 1, length: 0),
            opens: OpenMath(
                range: NSRange(location: line.range.location, length: line.range.length + 4), delimiter: 2,
                isEquation: true))
    }

    private static func isFence(_ line: MarkdownLine, in context: EditorContext) -> Bool {
        guard allowsMath(line) || line.equation != nil, line.range.length >= 2, line.range.length < 16
        else { return false }
        return context.substring(line.range).trimmingCharacters(in: .whitespaces) == "$$"
    }

    private static func allowsMath(_ line: MarkdownLine) -> Bool {
        switch line.kind {
        case .codeFence, .codeBody, .cardOpen, .cardSeparator, .cardClose, .equationFence, .equationBody,
            .equationLine:
            false
        default: true
        }
    }
}
