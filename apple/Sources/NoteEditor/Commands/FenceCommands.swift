import Foundation

/// Code fences as you type them.
enum FenceCommands {
    /// Return at the end of an opening fence that has no closing one yet
    /// closes it, with the caret on the empty line inside: an unclosed fence
    /// would turn the rest of the note into code.
    static func closeOnReturn(in context: EditorContext) -> EditorEdit? {
        let selection = context.selection
        let line = context.caretLine
        guard selection.length == 0, !line.inCard, selection.location == NSMaxRange(line.range),
            case .codeFence(opening: true, _) = line.kind,
            let blockIndex = line.block, blockIndex < context.document.blocks.count
        else { return nil }
        let last = context.document.blocks[blockIndex].lines.upperBound - 1
        if case .codeFence(opening: false, _) = context.document.lines[last].kind { return nil }
        var units = [UInt16](repeating: 0, count: line.range.length)
        context.text.getCharacters(&units, range: line.range)
        guard let fence = Fence(units) else { return nil }
        let closing = String(repeating: String(decoding: [fence.character], as: UTF16.self), count: fence.count)
        return EditorEdit(
            range: selection, replacement: "\n\n" + closing,
            selection: NSRange(location: selection.location + 1, length: 0))
    }
}
