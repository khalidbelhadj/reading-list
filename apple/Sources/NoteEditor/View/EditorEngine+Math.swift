import DesignKit
import Foundation

#if os(macOS)
    import AppKit
#else
    import UIKit
#endif

/// Math in the editor. A formula that can be read shows typeset and counts as
/// one character: the caret steps over it and never opens it by passing
/// through. It opens on purpose, by a click or tap, Return while it is
/// selected, or the Formula command, and closes when the caret leaves.
extension EditorEngine {
    // MARK: Where the math is

    /// The typeset formula with `location` inside it. An equation is a block of its own, so
    /// its edges count as inside too.
    func closedFormula(at location: Int) -> OpenMath? {
        guard let host, location >= 0, location <= document.length else { return nil }
        let line = document.lines[document.lineIndex(at: location)]
        if let index = line.equation {
            let equation = document.equations[index]
            guard isTypeset(equation.range.location) else { return nil }
            return OpenMath(range: equation.range, delimiter: 2, isEquation: true)
        }
        guard location > line.range.location, location < NSMaxRange(line.range) else { return nil }
        var range = NSRange()
        guard host.storage.attribute(.math, at: location, longestEffectiveRange: &range, in: line.range) != nil,
            range.location < location
        else { return nil }
        return inlineMath(range)
    }

    private func isTypeset(_ location: Int) -> Bool {
        guard let host, location < host.storage.length else { return false }
        return host.storage.attribute(.math, at: location, effectiveRange: nil) != nil
    }

    private func inlineMath(_ range: NSRange) -> OpenMath {
        let text = host?.storage.string as NSString?
        let isDouble = range.length > 4 && text?.character(at: range.location + 1) == Ch.dollar
        return OpenMath(range: range, delimiter: isDouble ? 2 : 1, isEquation: false)
    }

    /// The typeset inline formula that ends (or starts) right at the caret.
    func closedInline(beside location: Int, before: Bool) -> OpenMath? {
        guard let host else { return nil }
        let index = before ? location - 1 : location
        guard index >= 0, index < host.storage.length,
            document.lines[document.lineIndex(at: index)].equation == nil
        else { return nil }
        var range = NSRange()
        let all = NSRange(location: 0, length: host.storage.length)
        guard host.storage.attribute(.math, at: index, longestEffectiveRange: &range, in: all) != nil else {
            return nil
        }
        return inlineMath(range)
    }

    /// Math at the caret that shows its source because it is empty or can't be read. There is
    /// nothing typeset to click, so the caret alone opens it.
    private func sourceFormula(at selection: NSRange) -> OpenMath? {
        guard let host, host.hasFocus, selection.length == 0 else { return nil }
        let index = document.lineIndex(at: selection.location)
        let line = document.lines[index]
        if let equation = line.equation {
            let range = document.equations[equation].range
            return isTypeset(range.location) ? nil : OpenMath(range: range, delimiter: 2, isEquation: true)
        }
        let text = host.storage.string as NSString
        guard text.range(of: "$", range: line.range).location != NSNotFound else { return nil }
        let runs = MarkdownStyler.styling(forLine: index, in: document, text: text).runs
        let found = runs.first { run in
            guard case .math = run.style else { return false }
            return run.range.location < selection.location && selection.location < NSMaxRange(run.range)
                && !isTypeset(run.range.location)
        }
        return found.map { inlineMath($0.range) }
    }

    // MARK: The caret

    /// Where a selection may really go: out of typeset formulas, in the direction it was
    /// moving, and whole formulas for a range. Next to an equation the whole equation is
    /// selected, since there is no place for a caret on its line.
    func snapped(_ proposed: NSRange) -> NSRange {
        guard let host, !isBusy, document.length == host.storage.length else { return proposed }
        let previous = settledSelection
        if proposed.length > 0 { return snappedRange(proposed, from: previous) }
        if let past = snappedFromStickyFence(proposed) { return past }
        guard let formula = closedFormula(at: proposed.location), formula.range != math.open?.range else {
            return proposed
        }
        let start = formula.range.location
        let end = NSMaxRange(formula.range)
        if formula.isEquation {
            guard host.hasFocus else { return proposed }
            // An arrow key collapses the selected equation to its edge: carry on past it.
            if previous == formula.range {
                if proposed.location == end, end < document.length { return snappedStep(to: end + 1) }
                if proposed.location == start, start > 0 { return snappedStep(to: start - 1) }
            }
            return formula.range
        }
        let isAfter =
            previous.location >= end
            ? false
            : NSMaxRange(previous) <= start ? true : proposed.location - start > formula.range.length / 2
        return NSRange(location: isAfter ? end : start, length: 0)
    }

    /// One step past an equation, which may land on the next one.
    private func snappedStep(to location: Int) -> NSRange {
        if let next = closedFormula(at: location), next.isEquation { return next.range }
        return NSRange(location: location, length: 0)
    }

    private func snappedRange(_ proposed: NSRange, from previous: NSRange) -> NSRange {
        var start = proposed.location
        var end = NSMaxRange(proposed)
        func strictly(at location: Int) -> NSRange? {
            guard let range = closedFormula(at: location)?.range, range != math.open?.range,
                range.location < location, location < NSMaxRange(range)
            else { return nil }
            return range
        }
        // A range being made smaller lets go of the formula instead of taking it back.
        if let range = strictly(at: start) {
            let isShrinking = previous.location < start && NSMaxRange(previous) == end
            start = isShrinking ? NSMaxRange(range) : range.location
        }
        if let range = strictly(at: end) {
            let isShrinking = NSMaxRange(previous) > end && previous.location == proposed.location
            end = isShrinking ? range.location : NSMaxRange(range)
        }
        return NSRange(location: start, length: max(0, end - start))
    }

    /// Follows the selection: closes the open formula once it leaves, opens one that has no
    /// typeset form when the caret enters it. Returns what must be restyled.
    func followMath(_ selection: NSRange) -> [NSRange] {
        var dirty: [NSRange] = []
        if let open = math.open, !open.holds(selection) || host?.hasFocus != true {
            setOpen(nil)
            dirty.append(open.range)
            tidy(open)
        }
        if math.open == nil, let source = sourceFormula(at: selection) {
            setOpen(source)
            dirty.append(source.range)
        }
        return dirty
    }

    // MARK: Opening and closing

    /// Opens the typeset formula whose source starts at `location`, the caret at its end.
    func openFormula(startingAt location: Int) {
        guard isTypeset(location) else { return }
        // Inside is what counts for an inline formula, just past the edge for its first dollar.
        (closedFormula(at: location) ?? closedInline(beside: location, before: false)).map(open)
    }

    func open(_ formula: OpenMath) {
        guard let host, document.length == host.storage.length else { return }
        let previous = math.open
        setOpen(formula)
        restyleMath([previous?.range, formula.range].compactMap(\.self))
        let content = writtenRange(of: formula)
        host.selection = NSRange(location: NSMaxRange(content), length: 0)
        selectionDidChange()
        if let previous, previous.range.location != formula.range.location { tidy(previous) }
    }

    /// Closes the open formula with the caret after it: for an equation, on the line below.
    func closeFormula() {
        guard let host, let open = math.open, document.length == host.storage.length else { return }
        setOpen(nil)
        restyleMath([open.range])
        let end = NSMaxRange(open.range)
        if !open.isEquation {
            host.selection = NSRange(location: end, length: 0)
            tidy(open)
        } else if end < document.length {
            host.selection = snappedStep(to: end + 1)
        } else {
            run { _ in .replacing(NSRange(location: end, length: 0), with: "\n") }
        }
        selectionDidChange()
    }

    /// The Formula command: opens the formula beside the caret (or selected), closes the open
    /// one, or writes a new one.
    func toggleFormula() {
        guard let host else { return }
        if math.open != nil { return closeFormula() }
        if let selected = selectedFormula { return open(selected) }
        let caret = host.selection
        if caret.length == 0,
            let beside = closedInline(beside: caret.location, before: true)
                ?? closedInline(beside: caret.location, before: false)
        {
            return open(beside)
        }
        run { MathCommands.formula(in: $0) }
    }

    func insertEquation() { run { MathCommands.equation(in: $0) } }

    /// The typeset formula that is exactly what is selected.
    var selectedFormula: OpenMath? {
        guard let selection = host?.selection, selection.length > 0 else { return nil }
        if let formula = closedFormula(at: selection.location), formula.range == selection { return formula }
        guard let inline = closedInline(beside: selection.location, before: false), inline.range == selection else {
            return nil
        }
        return inline
    }

    func setOpen(_ open: OpenMath?) {
        math = MathState(open: open)
        document.openInline = open?.inlineRange
        noteGoodMath()
    }

    /// The open formula as it stands after an edit. `document` is parsed with it next.
    func moveMath(with edit: (range: NSRange, replacementLength: Int)?) {
        guard let open = math.open else { return }
        let moved = edit.flatMap { open.after(edit: $0.range, replacementLength: $0.replacementLength) }
        guard let moved, moved.isEquation || !isBroken(moved.range) else { return setOpen(nil) }
        math.open = moved
    }

    /// A line break ends an inline formula.
    private func isBroken(_ range: NSRange) -> Bool {
        guard let text = host?.storage.string as NSString?, NSMaxRange(range) <= text.length else { return true }
        return text.range(of: "\n", range: range).location != NSNotFound
    }

    /// After a parse: an open equation is wherever its block now is, or gone.
    func settleMath() {
        if let open = math.open, open.isEquation {
            if let found = document.equations.first(where: { $0.range.location == open.range.location }) {
                math.open?.range = found.range
            } else {
                setOpen(nil)
            }
        }
        noteGoodMath()
        math.isMidCommand = isMidCommand
    }

    private func noteGoodMath() {
        guard let open = math.open, let latex = latex(of: open) else { return }
        if let readable = MathDraft.readable(latex, isEquation: open.isEquation) { math.lastGood = readable }
    }

    /// Its LaTeX without the line breaks an equation has next to its dollars.
    func writtenRange(of open: OpenMath) -> NSRange {
        document.equations.first { $0.range == open.range }.map(\.content) ?? open.content
    }

    func latex(of open: OpenMath) -> String? {
        guard let text = host?.storage.string as NSString?, NSMaxRange(open.range) <= text.length else { return nil }
        return text.substring(with: open.content)
    }

    /// A formula left empty is removed, and one left with a space inside its dollars, which
    /// would stop it from being math, loses the space. After this turn of the run loop: the
    /// text can't change while its selection is changing.
    private func tidy(_ closed: OpenMath) {
        guard !closed.isEquation, let latex = latex(of: closed) else { return }
        let trimmed = latex.trimmingCharacters(in: .whitespaces)
        guard trimmed != latex || trimmed.isEmpty, let before = host?.storage.string else { return }
        DispatchQueue.main.async { [weak self] in
            guard let self, let host, host.storage.string == before,
                math.open?.range.location != closed.range.location
            else { return }
            let dollars = String(repeating: "$", count: closed.delimiter)
            let replacement = trimmed.isEmpty ? "" : dollars + trimmed + dollars
            let removed = closed.range.length - (replacement as NSString).length
            var selection = host.selection
            if selection.location >= NSMaxRange(closed.range) {
                selection.location -= removed
            } else if selection.location > closed.range.location {
                selection = NSRange(location: closed.range.location, length: 0)
            }
            run { _ in EditorEdit(range: closed.range, replacement: replacement, selection: selection) }
        }
    }

    // MARK: The live result

    /// The box of the open equation's last row, which has its live result under it, in the
    /// text container's coordinates.
    func openEquationResult(in manager: NSTextLayoutManager) -> CGRect? {
        guard let open = math.open, open.isEquation, let content = manager.textContentManager,
            let location = content.location(content.documentRange.location, offsetBy: NSMaxRange(open.range) - 1),
            let range = NSTextRange(location: location, end: nil)
        else { return nil }
        manager.ensureLayout(for: range)
        return manager.textLayoutFragment(for: location)?.layoutFragmentFrame
    }

    /// The result under the inline formula being written, whether opened or typed from its
    /// first dollar. Equations draw their own, under their source.
    func updateMathPreview() {
        if math.open?.isEquation == true { onEquationEdit() }
        let preview = currentPreview()
        let isWriting = math.open != nil || preview != nil
        if isWriting != isWritingMath {
            isWritingMath = isWriting
            onWritingMathChange(isWriting)
        }
        guard preview != mathPreview else { return }
        mathPreview = preview
        onMathPreviewChange(preview)
    }

    private func currentPreview() -> InlineMathPreview? {
        guard let host, host.hasFocus else { return nil }
        if let open = math.open, let latex = latex(of: open) {
            guard !open.isEquation else { return nil }
            let problem = MathFormula(latex: latex, isEquation: false, textSize: EditorScale.body).problem
            let readable = problem == nil ? latex : MathDraft.readable(latex, isEquation: false)
            return InlineMathPreview(
                range: open.range, latex: readable ?? math.lastGood ?? "", isStale: readable == nil,
                problem: isMidCommand ? nil : problem)
        }
        guard let draft = MathDraft.find(at: host.selection, in: document, text: host.storage.string as NSString)
        else { return nil }
        if let readable = MathDraft.readable(draft.latex, isEquation: false) {
            return InlineMathPreview(range: draft.range, latex: readable)
        }
        // Halfway through a command: keep what was there.
        guard let last = mathPreview, last.range.location == draft.range.location else { return nil }
        return InlineMathPreview(range: draft.range, latex: last.latex)
    }
}
