import Foundation

/// Return, Tab and Backspace inside lists and quotes, and the list toggles.
/// Each returns nil when the key should do its ordinary thing.
enum ListCommands {
    enum Marker {
        case bullet, task

        var prefix: String { self == .bullet ? "- " : "- [ ] " }
    }

    // MARK: Return

    static func returnKey(in context: EditorContext) -> EditorEdit? {
        let selection = context.selection
        guard selection.length == 0 else { return nil }
        let line = context.caretLine
        guard isContinuable(line.kind), selection.location >= line.contentStart else { return nil }
        let prefixRange = NSRange(location: line.range.location, length: line.contentStart - line.range.location)
        let prefix = context.substring(prefixRange)
        let rest = context.substring(
            NSRange(location: line.contentStart, length: NSMaxRange(line.range) - line.contentStart))
        if rest.trimmingCharacters(in: .whitespaces).isEmpty {
            return endItem(line: line, prefixRange: prefixRange, in: context)
        }
        let next = "\n" + nextPrefix(after: prefix, kind: line.kind)
        return .replacing(selection, with: next)
    }

    private static func isContinuable(_ kind: LineKind) -> Bool {
        switch kind {
        case .bullet, .ordered, .task, .quote: true
        default: false
        }
    }

    /// An empty item ends the list: outdent a nested one, or drop the marker.
    private static func endItem(line: MarkdownLine, prefixRange: NSRange, in context: EditorContext) -> EditorEdit {
        if line.depth > 0, line.kind != .quote {
            let outdent = NSRange(location: line.range.location, length: min(2, line.depth * 2))
            return EditorEdit(
                range: outdent, replacement: "",
                selection: NSRange(location: context.selection.location - outdent.length, length: 0))
        }
        let whole = NSRange(location: line.range.location, length: line.range.length)
        return EditorEdit(range: whole, replacement: "", selection: NSRange(location: line.range.location, length: 0))
    }

    static func nextPrefix(after prefix: String, kind: LineKind) -> String {
        switch kind {
        case .task:
            return prefix.replacingOccurrences(of: "[x]", with: "[ ]").replacingOccurrences(of: "[X]", with: "[ ]")
        case .ordered(let number):
            let digits = String(number)
            guard let range = prefix.range(of: digits) else { return prefix }
            return prefix.replacingCharacters(in: range, with: String(number + 1))
        default:
            return prefix
        }
    }

    // MARK: Tab

    /// Indents or outdents the list items the selection touches.
    static func tab(backward: Bool, in context: EditorContext) -> EditorEdit? {
        let lines = context.selectedLines.map { context.document.lines[$0] }
        guard lines.allSatisfy({ isListItem($0.kind) }) else { return nil }
        var changes: [PrefixChange] = []
        for line in lines {
            if backward {
                let removable = leadingSpaces(of: line, in: context)
                guard removable > 0 else { continue }
                changes.append(PrefixChange(start: line.range.location, oldLength: min(2, removable), newPrefix: ""))
            } else {
                changes.append(PrefixChange(start: line.range.location, oldLength: 0, newPrefix: "  "))
            }
        }
        return PrefixEditing.edit(changes, in: context)
    }

    private static func isListItem(_ kind: LineKind) -> Bool {
        switch kind {
        case .bullet, .ordered, .task: true
        default: false
        }
    }

    private static func leadingSpaces(of line: MarkdownLine, in context: EditorContext) -> Int {
        var count = 0
        while count < line.range.length, context.character(at: line.range.location + count) == Ch.space { count += 1 }
        return count
    }

    // MARK: Backspace

    /// At the start of a list item, heading or quote's text, backspace removes
    /// the whole marker (the checkbox of a task is hidden, so there is
    /// nothing to step over).
    static func backspace(in context: EditorContext) -> EditorEdit? {
        let selection = context.selection
        let line = context.caretLine
        guard selection.length == 0, selection.location == line.contentStart, line.contentStart > line.range.location
        else { return nil }
        switch line.kind {
        case .bullet, .ordered, .task, .quote, .heading:
            let range = NSRange(location: line.range.location, length: line.contentStart - line.range.location)
            return EditorEdit(range: range, replacement: "", selection: NSRange(location: range.location, length: 0))
        default:
            return nil
        }
    }

    // MARK: Toggles

    /// Flips `[ ]` and `[x]` on a task line.
    static func toggleTask(atLine index: Int, in context: EditorContext) -> EditorEdit? {
        let line = context.document.lines[index]
        guard case .task(let checked) = line.kind else { return nil }
        let text = context.substring(line.range)
        guard let open = text.utf16.firstIndex(of: Ch.openBracket) else { return nil }
        let location = line.range.location + text.utf16.distance(from: text.utf16.startIndex, to: open) + 1
        let range = NSRange(location: location, length: 1)
        return EditorEdit(range: range, replacement: checked ? " " : "x", selection: context.selection)
    }

    /// Makes the touched lines bullets or tasks, or plain again when they all
    /// are already.
    static func toggleList(_ marker: Marker, in context: EditorContext) -> EditorEdit? {
        let single = context.selectedLines.count == 1
        let lines = context.selectedLines.map { context.document.lines[$0] }.filter { line in
            guard line.block == nil, line.equation == nil else { return false }
            return single || line.kind != .blank
        }
        guard !lines.isEmpty else { return nil }
        let allMatch = lines.allSatisfy { matches($0.kind, marker) }
        let changes = lines.map { line in
            let start = line.range.location + leadingSpaces(of: line, in: context)
            let existing = isListItem(line.kind) ? line.contentStart - start : 0
            return PrefixChange(start: start, oldLength: existing, newPrefix: allMatch ? "" : marker.prefix)
        }
        return PrefixEditing.edit(changes, in: context)
    }

    private static func matches(_ kind: LineKind, _ marker: Marker) -> Bool {
        switch (kind, marker) {
        case (.bullet, .bullet), (.task, .task): true
        default: false
        }
    }
}
