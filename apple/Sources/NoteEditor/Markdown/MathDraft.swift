import DesignKit
import Foundation

/// A formula typed by hand that has its first dollar but not its last yet.
enum MathDraft {
    private static let signs = Set("\\^_{}=+<>")

    /// `latex` as far as it can be read, for the live result: as it is, or with the braces it
    /// still has open closed (and a second argument, for a fraction whose top is being typed).
    @MainActor
    static func readable(_ latex: String, isEquation: Bool) -> String? {
        var open = 0
        var isEscaped = false
        for character in latex {
            if !isEscaped, character == "{" { open += 1 }
            if !isEscaped, character == "}" { open -= 1 }
            isEscaped = character == "\\" && !isEscaped
        }
        let closed = latex + String(repeating: "}", count: max(0, open))
        return [latex, closed, closed + "{}"].first {
            MathFormula(latex: $0, isEquation: isEquation, textSize: EditorScale.body).metrics != nil
        }
    }

    /// The text from the open dollar to the caret, when it looks like math. A price, a shell
    /// variable or a lone word after a dollar does not.
    static func find(
        at selection: NSRange, in document: MarkdownDocument, text: NSString
    ) -> (range: NSRange, latex: String)? {
        guard selection.length == 0 else { return nil }
        let index = document.lineIndex(at: selection.location)
        let line = document.lines[index]
        switch line.kind {
        case .paragraph, .heading, .quote, .bullet, .ordered, .task: break
        default: return nil
        }
        let before = NSRange(location: line.contentStart, length: max(0, selection.location - line.contentStart))
        let dollar = text.range(of: "$", options: .backwards, range: before)
        guard dollar.location != NSNotFound else { return nil }
        // The dollar may close a formula, or be inside code or a url.
        let runs = MarkdownStyler.styling(forLine: index, in: document, text: text).runs
        let isTaken = runs.contains { run in
            guard NSLocationInRange(dollar.location, run.range) else { return false }
            switch run.style {
            case .math, .link, .code: return true
            default: return false
            }
        }
        guard !isTaken else { return nil }
        let start = NSMaxRange(dollar)
        let latex = text.substring(with: NSRange(location: start, length: selection.location - start))
        guard let first = latex.first, !first.isWhitespace, !first.isNumber || latex.contains("\\"),
            latex.contains(where: signs.contains)
        else { return nil }
        return (NSRange(location: dollar.location, length: selection.location - dollar.location), latex)
    }
}
