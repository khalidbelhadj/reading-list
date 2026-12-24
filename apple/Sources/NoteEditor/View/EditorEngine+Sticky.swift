import Foundation

/// The caret and keys in and around stickies, whose fences never show.
extension EditorEngine {
    /// Out of a sticky's hidden fence rows: an arrow key carries on past them,
    /// a click on the pill's edge goes to its text. Nil when the caret is not on one.
    func snappedFromStickyFence(_ proposed: NSRange) -> NSRange? {
        let line = document.lines[document.lineIndex(at: proposed.location)]
        guard line.kind == .stickyOpen || line.kind == .stickyClose, let index = line.block else { return nil }
        let sticky = document.blocks[index]
        let text = document.stickyText(sticky)
        let wasInside = settledSelection.location >= text.location && settledSelection.location <= NSMaxRange(text)
        if line.kind == .stickyOpen {
            guard wasInside, sticky.range.location > 0 else { return NSRange(location: text.location, length: 0) }
            return snapped(NSRange(location: sticky.range.location - 1, length: 0))
        }
        guard wasInside, sticky.lines.upperBound < document.lines.count else {
            return NSRange(location: NSMaxRange(text), length: 0)
        }
        return snapped(NSRange(location: NSMaxRange(sticky.range), length: 0))
    }

    func handleStickyReturn() -> Bool { performSticky { StickyCommands.returnKey(in: $0) } }

    /// Deleting from the caret, before the text view does it: true when it was handled here.
    func handleDeletion(of range: NSRange) -> Bool {
        guard !isRunningCommand, !isBusy else { return false }
        return performSticky { StickyCommands.deletion(of: range, in: $0) } || handleMathDeletion(of: range)
    }

    /// There is no place for the caret above a sticky that starts the note until there is a line there.
    func handleMoveAboveSticky() -> Bool {
        guard let host, host.selection.length == 0, let sticky = document.sticky(at: 0),
            host.selection.location == document.stickyText(sticky).location
        else { return false }
        return run { _ in
            EditorEdit(
                range: NSRange(location: 0, length: 0), replacement: "\n", selection: NSRange(location: 0, length: 0))
        }
    }

    private func performSticky(_ edit: (EditorContext) -> EditorEdit?) -> Bool {
        guard document.blocks.contains(where: { $0.kind == .sticky }), let context = context(),
            let result = edit(context)
        else { return false }
        if result.range.length == 0, result.replacement.isEmpty {
            select(result.selection)
        } else {
            run { _ in result }
        }
        return true
    }
}
