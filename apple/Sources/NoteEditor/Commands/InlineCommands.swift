import Foundation

/// Bold, italic, code, strikethrough and link, as markdown around the
/// selection.
enum InlineCommands {
    /// Wraps the selection in `marker`, or unwraps it when it already is.
    /// With no selection the word under the caret is wrapped, or an empty
    /// pair is inserted with the caret between.
    static func toggle(_ marker: String, in context: EditorContext) -> EditorEdit {
        let width = (marker as NSString).length
        var selection = context.selection
        if selection.length == 0, let word = wordRange(at: selection.location, in: context) {
            selection = word
        }
        selection = trimmed(selection, in: context)
        if selection.length == 0 { return togglePair(marker, width: width, in: context, at: selection.location) }
        let selected = context.substring(selection)
        if selected.count >= 2 * marker.count, selected.hasPrefix(marker), selected.hasSuffix(marker),
            isExact(marker, at: selection.location, in: context),
            isExact(marker, at: NSMaxRange(selection) - width, in: context)
        {
            let inner = NSRange(location: selection.location + width, length: selection.length - 2 * width)
            return EditorEdit(
                range: selection, replacement: context.substring(inner),
                selection: NSRange(location: selection.location, length: inner.length))
        }
        let before = NSRange(location: selection.location - width, length: width)
        let after = NSRange(location: NSMaxRange(selection), length: width)
        if before.location >= 0, after.location + width <= context.text.length,
            context.substring(before) == marker, context.substring(after) == marker,
            isExact(marker, at: before.location, in: context), isExact(marker, at: after.location, in: context)
        {
            let outer = NSRange(location: before.location, length: selection.length + 2 * width)
            return EditorEdit(
                range: outer, replacement: selected,
                selection: NSRange(location: before.location, length: selection.length))
        }
        return EditorEdit(
            range: selection, replacement: marker + selected + marker,
            selection: NSRange(location: selection.location + width, length: selection.length))
    }

    /// `[selection]()` with the caret in the url, or `[](url)` with the caret
    /// in the text when the selection is a url already.
    static func link(in context: EditorContext) -> EditorEdit {
        let selection = trimmed(context.selection, in: context)
        let selected = context.substring(selection)
        if selected.isEmpty {
            return EditorEdit(
                range: selection, replacement: "[]()", selection: NSRange(location: selection.location + 1, length: 0))
        }
        if looksLikeURL(selected) {
            return EditorEdit(
                range: selection, replacement: "[](\(selected))",
                selection: NSRange(location: selection.location + 1, length: 0))
        }
        let urlStart = selection.location + (selected as NSString).length + 3
        return EditorEdit(
            range: selection, replacement: "[\(selected)]()", selection: NSRange(location: urlStart, length: 0))
    }

    /// Pasting a url over a selection makes the selection a link to it.
    static func linkSelection(to url: String, in context: EditorContext) -> EditorEdit? {
        let selection = context.selection
        guard selection.length > 0, looksLikeURL(url) else { return nil }
        let selected = context.substring(selection)
        guard !selected.contains("\n") else { return nil }
        let replacement = "[\(selected)](\(url))"
        return EditorEdit.replacing(selection, with: replacement)
    }

    static func looksLikeURL(_ text: String) -> Bool {
        let trimmed = text.trimmingCharacters(in: .whitespaces)
        guard !trimmed.contains(where: \.isWhitespace),
            trimmed.hasPrefix("http://") || trimmed.hasPrefix("https://")
        else { return false }
        return URL(string: trimmed) != nil
    }

    // MARK: Helpers

    private static func togglePair(_ marker: String, width: Int, in context: EditorContext, at caret: Int) -> EditorEdit
    {
        let before = NSRange(location: caret - width, length: width)
        let after = NSRange(location: caret, length: width)
        if before.location >= 0, after.location + width <= context.text.length,
            context.substring(before) == marker, context.substring(after) == marker
        {
            return EditorEdit(
                range: NSRange(location: before.location, length: 2 * width), replacement: "",
                selection: NSRange(location: before.location, length: 0))
        }
        return EditorEdit(
            range: NSRange(location: caret, length: 0), replacement: marker + marker,
            selection: NSRange(location: caret + width, length: 0))
    }

    /// A single `*` must not match half of a `**`.
    private static func isExact(_ marker: String, at location: Int, in context: EditorContext) -> Bool {
        guard let unit = marker.utf16.first, marker.utf16.allSatisfy({ $0 == unit }) else { return true }
        let width = marker.utf16.count
        let before = context.character(at: location - 1)
        let after = context.character(at: location + width)
        return before != unit && after != unit
    }

    private static func trimmed(_ range: NSRange, in context: EditorContext) -> NSRange {
        var start = range.location
        var end = NSMaxRange(range)
        while start < end, isWhitespace(context.character(at: start)) { start += 1 }
        while end > start, isWhitespace(context.character(at: end - 1)) { end -= 1 }
        return start == end && range.length > 0
            ? NSRange(location: range.location, length: 0) : NSRange(location: start, length: end - start)
    }

    private static func isWhitespace(_ unit: UInt16?) -> Bool {
        guard let unit else { return false }
        return unit == 0x20 || unit == 0x09 || unit == 0x0A
    }

    private static func wordRange(at location: Int, in context: EditorContext) -> NSRange? {
        var start = location
        var end = location
        while let unit = context.character(at: start - 1), Ch.isAlphanumeric(unit) { start -= 1 }
        while let unit = context.character(at: end), Ch.isAlphanumeric(unit) { end += 1 }
        return end > start ? NSRange(location: start, length: end - start) : nil
    }
}
