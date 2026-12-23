#if os(iOS)
    import UIKit

    /// The caret fitted to its text, as on the Mac (`NoteTextView.caretRect(around:)`).
    extension NoteTextView {
        /// A tap in the empty space under the last line starts editing at the
        /// end of the note, as it would in any notes app.
        func focusAtEnd(ifBelowTextAt location: CGPoint) {
            guard !isFirstResponder, let manager = textLayoutManager else { return }
            manager.ensureLayout(for: manager.documentRange)
            let textBottom = manager.usageBoundsForTextContainer.maxY + textContainerInset.top
            guard location.y > textBottom else { return }
            selectedRange = NSRange(location: textStorage.length, length: 0)
            becomeFirstResponder()
        }

        override func caretRect(for position: UITextPosition) -> CGRect {
            let rect = super.caretRect(for: position)
            let offset = self.offset(from: beginningOfDocument, to: position)
            guard let font = caretFont(at: offset) else { return rect }
            let size = font.pointSize
            let baseline = caretBaseline(at: offset) ?? rect.maxY + font.descender
            return CGRect(
                x: rect.minX, y: (baseline - size * 0.95).rounded(), width: rect.width, height: (size * 1.2).rounded())
        }

        /// The font of the text at the caret, skipping hidden markers and line ends.
        private func caretFont(at location: Int) -> UIFont? {
            let text = textStorage.string as NSString
            for index in [location - 1, location] where index >= 0 && index < text.length {
                guard text.character(at: index) != 0x0A,
                    let font = textStorage.attribute(.font, at: index, effectiveRange: nil) as? UIFont,
                    font.pointSize >= 1
                else { continue }
                return font
            }
            return typingAttributes[.font] as? UIFont
        }

        private func caretBaseline(at offset: Int) -> CGFloat? {
            guard let manager = textLayoutManager, let content = manager.textContentManager else { return nil }
            let start = content.documentRange.location
            guard let location = content.location(start, offsetBy: offset),
                let fragment = manager.textLayoutFragment(for: location)
            else { return nil }
            let local = offset - content.offset(from: start, to: fragment.rangeInElement.location)
            let lines = fragment.textLineFragments
            guard let line = lines.last(where: { $0.characterRange.location <= local }) ?? lines.first else {
                return nil
            }
            return textContainerInset.top + fragment.layoutFragmentFrame.minY + line.typographicBounds.minY
                + line.glyphOrigin.y
        }
    }
#endif
