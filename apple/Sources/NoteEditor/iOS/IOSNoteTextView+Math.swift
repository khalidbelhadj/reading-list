#if os(iOS)
    import UIKit

    /// What the iPhone's text view does for math besides hosting it.
    extension NoteTextView {
        /// LaTeX is not prose: no correction or capitals while a formula is open, and the
        /// toolbar has the keys an iPhone keyboard hides.
        func setWritesMath(_ isOn: Bool) {
            autocorrectionType = isOn ? .no : .default
            autocapitalizationType = isOn ? .none : .sentences
            spellCheckingType = isOn ? .no : .yes
            toolbar.showsMathKeys = isOn
            if isFirstResponder { reloadInputViews() }
        }

        override func setMarkedText(_ markedText: String?, selectedRange: NSRange) {
            if markedTextRange == nil { engine.prepareForMarkedText() }
            super.setMarkedText(markedText, selectedRange: selectedRange)
        }

        func openFormula(startingAt location: Int) {
            becomeFirstResponder()
            engine.openFormula(startingAt: location)
        }

        /// Scrolls an open equation's live result into view, over the keyboard, once UIKit has
        /// scrolled to the caret.
        func showEquationResult() {
            DispatchQueue.main.async { [weak self] in
                guard let self, let manager = textLayoutManager, let result = engine.openEquationResult(in: manager)
                else { return }
                scrollRectToVisible(
                    result.offsetBy(dx: textContainerInset.left, dy: textContainerInset.top), animated: false)
            }
        }
    }
#endif
