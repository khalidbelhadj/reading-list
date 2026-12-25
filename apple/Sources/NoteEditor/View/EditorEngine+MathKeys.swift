import Foundation

/// What Return, Escape, the delete keys and typing do in and beside math.
extension EditorEngine {
    /// Return finishes an inline formula and opens a selected one.
    func handleMathReturn() -> Bool {
        if let open = math.open {
            // A line break in a one-line `$$…$$` would stop it from being an equation.
            let isBlock = document.equations.contains { $0.range == open.range && $0.lines.count > 1 }
            guard !open.isEquation || !isBlock else { return false }
            closeFormula()
            return true
        }
        guard let selected = selectedFormula else { return false }
        open(selected)
        return true
    }

    /// Escape closes the open formula.
    func handleMathEscape() -> Bool {
        guard math.open != nil else { return false }
        closeFormula()
        return true
    }

    /// A typeset formula or a link to an item is selected first and deleted by the next press, so it is never lost
    /// (or broken into its source) by one key too many.
    func handleMathBackspace() -> Bool {
        guard let host, host.selection.length == 0 else { return false }
        let caret = host.selection.location
        if let open = math.open {
            let isEmpty = latex(of: open)?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty == true
            let start = writtenRange(of: open).location
            guard open.holds(host.selection), isEmpty || caret == start else { return false }
            // At the start of its LaTeX there is only a dollar to delete, which would break it.
            if isEmpty { run { _ in .replacing(open.range, with: "") } }
            return true
        }
        if let atom = closedAtom(beside: caret, before: true) {
            host.selection = atom.range
            return true
        }
        let line = document.lines[document.lineIndex(at: caret)]
        guard caret == line.range.location, caret > 0, let above = closedFormula(at: caret - 1), above.isEquation
        else { return false }
        host.selection = above.range
        return true
    }

    /// Forward delete selects it first too.
    func handleMathForwardDelete() -> Bool {
        guard let host, host.selection.length == 0 else { return false }
        let caret = host.selection.location
        if let open = math.open {
            // At the end of its LaTeX there is only a dollar to delete.
            return caret == NSMaxRange(writtenRange(of: open))
        }
        let line = document.lines[document.lineIndex(at: caret)]
        if let atom = closedAtom(beside: caret, before: false) {
            host.selection = atom.range
        } else if caret == NSMaxRange(line.range), let below = closedFormula(at: caret + 1), below.isEquation {
            host.selection = below.range
        } else {
            return false
        }
        return true
    }

    /// Deleting by word or to the line's edge stops at a formula or a link to an item instead of cutting
    /// into it, and selects it when there is nothing in between.
    func handleMathDeletion(of range: NSRange) -> Bool {
        guard let host, !isRunningCommand, !isBusy, host.selection.length == 0, range.length > 0,
            document.length == host.storage.length
        else { return false }
        let caret = host.selection.location
        let isBackward = range.location < caret
        let cut = isBackward ? range.location : NSMaxRange(range)
        guard let atom = closedAtom(at: cut) else { return false }
        let start = atom.range.location
        let end = NSMaxRange(atom.range)
        let kept: NSRange
        if isBackward {
            guard cut > start, end <= caret else { return false }
            let from = min(caret, atom.isEquation ? end + 1 : end)
            kept = NSRange(location: from, length: caret - from)
        } else {
            guard cut < end, caret <= start else { return false }
            let to = max(caret, atom.isEquation ? start - 1 : start)
            kept = NSRange(location: caret, length: to - caret)
        }
        if kept.length == 0 {
            host.selection = atom.range
        } else {
            run { _ in .replacing(kept, with: "") }
        }
        return true
    }

    /// Text an input method is composing goes after a selected atom, as typing does.
    func prepareForMarkedText() {
        guard let host, let selected = selectedAtom else { return }
        let end = NSMaxRange(selected.range)
        guard selected.isEquation else {
            host.selection = NSRange(location: end, length: 0)
            return
        }
        run { _ in .replacing(NSRange(location: end, length: 0), with: "\n") }
    }

    /// There is no place for the caret above an equation that starts the note until there is
    /// a line there.
    func handleMoveAboveMath() -> Bool {
        if handleMoveAboveSticky() { return true }
        guard let selected = selectedFormula, selected.isEquation, selected.range.location == 0 else { return false }
        return run { _ in
            EditorEdit(
                range: NSRange(location: 0, length: 0), replacement: "\n", selection: NSRange(location: 0, length: 0))
        }
    }

    /// Typing the closing dollar steps over the one already there; typing on a selected
    /// formula or link to an item writes after it (under an equation) instead of replacing it.
    func handleMathTyping(_ text: String) -> Bool {
        guard let host, !isRunningCommand, !text.isEmpty else { return false }
        if let open = math.open {
            guard text == "$", !open.isEquation, latex(of: open)?.isEmpty == false,
                host.selection == NSRange(location: NSMaxRange(open.content), length: 0)
            else { return false }
            closeFormula()
            return true
        }
        // The arrows select these in passing, so typing then must not wipe them.
        guard let selected = selectedAtom else { return false }
        let after = NSRange(location: NSMaxRange(selected.range), length: 0)
        run { _ in .replacing(after, with: selected.isEquation ? "\n" + text : text) }
        return true
    }

    /// Whether the caret is at the end of a `\command` that may still grow.
    var isMidCommand: Bool {
        guard let host, host.selection.location <= host.storage.length else { return false }
        let text = host.storage.string as NSString
        var index = host.selection.location - 1
        while index >= 0, Ch.isAlphanumeric(text.character(at: index)) { index -= 1 }
        return index >= 0 && text.character(at: index) == Ch.backslash
    }

    /// Done writing: closes the open formula, or ends one typed by hand with its last dollar.
    func finishFormula() {
        if math.open != nil { return closeFormula() }
        if mathPreview != nil { run { .replacing($0.selection, with: "$") } }
    }

    /// On to the next braces (from a fraction's top to its bottom), then to the LaTeX's end,
    /// then out.
    func moveToNextSlot() -> Bool {
        guard let host else { return false }
        let caret = NSMaxRange(host.selection)
        let end = math.open.map { NSMaxRange(writtenRange(of: $0)) } ?? caret
        guard caret < end else {
            finishFormula()
            return true
        }
        let text = host.storage.string as NSString
        let brace = text.rangeOfCharacter(
            from: CharacterSet(charactersIn: "{}"), range: NSRange(location: caret, length: end - caret))
        var next = brace.location == NSNotFound ? end : NSMaxRange(brace)
        if next < end, text.substring(with: NSRange(location: next - 1, length: 2)) == "}{" { next += 1 }
        host.selection = NSRange(location: next, length: 0)
        return true
    }

    /// A LaTeX key: writes `latex` around the selection's place, with the caret `caretBack`
    /// characters before its end (inside the braces).
    func typeMath(_ latex: String, caretBack: Int) {
        run { context in
            var edit = EditorEdit.replacing(context.selection, with: latex)
            edit.selection.location -= caretBack
            return edit
        }
    }
}
