import Foundation

/// One text change and where the selection ends up. Every command is a pure
/// function from the text and selection to one of these, so it is tested
/// without a view and applied as a single undo step.
struct EditorEdit: Equatable {
    var range: NSRange
    var replacement: String
    var selection: NSRange
    /// The math the edit leaves open for editing.
    var opens: OpenMath?

    /// A caret after the replacement.
    static func replacing(_ range: NSRange, with replacement: String) -> EditorEdit {
        EditorEdit(
            range: range, replacement: replacement,
            selection: NSRange(location: range.location + (replacement as NSString).length, length: 0))
    }
}

/// The text, its structure and the selection a command works on.
struct EditorContext {
    let text: NSString
    let document: MarkdownDocument
    let selection: NSRange

    init(text: String, selection: NSRange) {
        let source = text as NSString
        self.text = source
        document = MarkdownParser.parse(source)
        self.selection = selection
    }

    var caretLine: MarkdownLine { document.lines[document.lineIndex(at: selection.location)] }

    var selectedLines: ClosedRange<Int> { document.lineIndices(touching: selection) }

    func substring(_ range: NSRange) -> String { text.substring(with: range) }

    func character(at location: Int) -> UInt16? {
        location >= 0 && location < text.length ? text.character(at: location) : nil
    }
}

/// Replaces the starts of some lines (list markers, indents) in one edit and
/// carries the selection along.
struct PrefixChange: Equatable {
    var start: Int
    var oldLength: Int
    var newPrefix: String
}

enum PrefixEditing {
    static func edit(_ changes: [PrefixChange], in context: EditorContext) -> EditorEdit? {
        guard let first = changes.first, let last = changes.last else { return nil }
        let spanEnd = last.start + last.oldLength
        var replacement = ""
        var cursor = first.start
        for change in changes {
            replacement += context.substring(NSRange(location: cursor, length: change.start - cursor))
            replacement += change.newPrefix
            cursor = change.start + change.oldLength
        }
        let span = NSRange(location: first.start, length: spanEnd - first.start)
        let selection = context.selection
        let start = adjust(selection.location, changes)
        let end = adjust(NSMaxRange(selection), changes)
        return EditorEdit(
            range: span, replacement: replacement, selection: NSRange(location: start, length: max(0, end - start)))
    }

    private static func adjust(_ position: Int, _ changes: [PrefixChange]) -> Int {
        var shift = 0
        for change in changes {
            let newLength = (change.newPrefix as NSString).length
            if position >= change.start + change.oldLength {
                shift += newLength - change.oldLength
            } else if position >= change.start {
                return change.start + shift + min(newLength, position - change.start)
            }
        }
        return position + shift
    }
}
