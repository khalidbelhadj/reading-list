import Foundation

/// Block commands that change what a line is: its leading marker, or a fence
/// or rule in its place.
enum LinePrefixCommands {
    /// Gives the caret's line `prefix` in place of any heading, list or quote
    /// marker it has. Lists keep their indent; headings and quotes start at
    /// the line's edge.
    static func set(_ prefix: String, in context: EditorContext) -> EditorEdit? {
        let line = context.caretLine
        switch line.kind {
        case .cardOpen, .cardSeparator, .cardClose, .stickyOpen, .stickyBody, .stickyClose,
            .codeFence, .codeBody, .equationFence, .equationBody, .equationLine:
            return nil
        default: break
        }
        let indent = leadingSpaces(of: line, in: context)
        let keepsIndent = prefix.hasPrefix("-") || prefix.first?.isNumber == true
        let start = line.range.location + (keepsIndent ? indent : 0)
        let markerEnd = hasMarker(line.kind) ? line.contentStart : line.range.location + indent
        let change = PrefixChange(start: start, oldLength: max(0, markerEnd - start), newPrefix: prefix)
        return PrefixEditing.edit([change], in: context)
    }

    /// A fenced code block on the caret's or selected lines: empty with the
    /// caret inside, or around their text with the caret after it.
    static func codeBlock(in context: EditorContext) -> EditorEdit? {
        let lines = context.selectedLines.map { context.document.lines[$0] }
        guard lines.allSatisfy({ $0.block == nil && $0.equation == nil }), let first = lines.first,
            let last = lines.last
        else { return nil }
        let range = NSRange(location: first.range.location, length: NSMaxRange(last.range) - first.range.location)
        // Several lines may be code already: their indents matter.
        let text = context.substring(range).trimmingCharacters(in: lines.count == 1 ? .whitespaces : .newlines)
        let replacement = "```\n" + text + "\n```"
        let caret = range.location + 4 + (text as NSString).length
        return EditorEdit(range: range, replacement: replacement, selection: NSRange(location: caret, length: 0))
    }

    /// A rule: in place of a blank line, or after the caret's line, with the
    /// caret on a fresh line below it.
    static func divider(in context: EditorContext) -> EditorEdit? {
        let line = context.caretLine
        guard line.block == nil, line.equation == nil else { return nil }
        if line.kind == .blank {
            return .replacing(line.range, with: "---\n")
        }
        return .replacing(NSRange(location: NSMaxRange(line.range), length: 0), with: "\n---\n")
    }

    private static func hasMarker(_ kind: LineKind) -> Bool {
        switch kind {
        case .heading, .quote, .bullet, .ordered, .task: true
        default: false
        }
    }

    private static func leadingSpaces(of line: MarkdownLine, in context: EditorContext) -> Int {
        var count = 0
        while count < line.range.length, context.character(at: line.range.location + count) == Ch.space { count += 1 }
        return count
    }
}
