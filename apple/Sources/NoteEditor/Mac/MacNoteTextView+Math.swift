#if os(macOS)
    import AppKit

    /// What the Mac's text view does for math besides hosting it.
    extension NoteTextView {
        /// Scrolls an open equation's live result into view, once the text view has scrolled
        /// to the caret.
        func showEquationResult() {
            DispatchQueue.main.async { [weak self] in
                guard let self, let manager = textLayoutManager, let result = engine.openEquationResult(in: manager)
                else { return }
                scrollToVisible(result.offsetBy(dx: textContainerOrigin.x, dy: textContainerOrigin.y))
            }
        }

        /// Opens the typeset formula under a click.
        func openFormula(at hit: TextHit, with event: NSEvent) -> Bool {
            guard event.modifierFlags.isDisjoint(with: [.command, .shift]), event.clickCount == 1,
                let manager = textLayoutManager, let start = hit.formulaStart(in: manager)
            else { return false }
            window?.makeFirstResponder(self)
            engine.openFormula(startingAt: start)
            return true
        }
    }
#endif
