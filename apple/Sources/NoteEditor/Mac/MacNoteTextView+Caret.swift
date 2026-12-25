#if os(macOS)
    import AppKit

    /// The caret and spelling marks, fitted to the styled markdown.
    extension NoteTextView {
        /// The caret spans its text, about 1.2em around the baseline, not the
        /// whole line: lines are set taller than their text, and a caret
        /// beside a hidden marker would otherwise take the marker's near-zero
        /// font.
        func caretRect(around rect: NSRect) -> NSRect {
            guard let font = caretFont() else { return rect }
            let size = font.pointSize
            let baseline = caretBaseline() ?? rect.maxY + font.descender
            return NSRect(
                x: rect.minX, y: (baseline - size * 0.95).rounded(), width: rect.width, height: (size * 1.2).rounded())
        }

        /// The system draws the caret with an indicator view it places at the
        /// line's full height; refit it to the text each time it is placed.
        func fitInsertionIndicator() {
            guard selectedRange().length == 0,
                let indicator = subviews.first(where: { $0 is NSTextInsertionIndicator })
            else { return }
            let fitted = caretRect(around: indicator.frame)
            if indicator.frame != fitted { indicator.frame = fitted }
        }

        /// The font of the text at the caret: the character before it, or
        /// after it when that one is a hidden marker or the line's start.
        private func caretFont() -> NSFont? {
            let text = string as NSString
            let location = selectedRange().location
            for index in [location - 1, location] where index >= 0 && index < text.length {
                guard text.character(at: index) != 0x0A,
                    let font = textStorage?.attribute(.font, at: index, effectiveRange: nil) as? NSFont,
                    font.pointSize >= 1
                else { continue }
                return font
            }
            return typingAttributes[.font] as? NSFont
        }

        /// The baseline of the line the caret is on, in view coordinates.
        private func caretBaseline() -> CGFloat? {
            guard let manager = textLayoutManager, let content = manager.textContentManager else { return nil }
            let offset = selectedRange().location
            let start = content.documentRange.location
            guard let location = content.location(start, offsetBy: offset),
                let fragment = manager.textLayoutFragment(for: location)
            else { return nil }
            let local = offset - content.offset(from: start, to: fragment.rangeInElement.location)
            let lines = fragment.textLineFragments
            guard let line = lines.last(where: { $0.characterRange.location <= local }) ?? lines.first else {
                return nil
            }
            return textContainerOrigin.y + fragment.layoutFragmentFrame.minY + line.typographicBounds.minY
                + line.glyphOrigin.y
        }

        /// Markdown syntax, code and link targets are not prose: no spelling marks there.
        func isSyntax(_ range: NSRange) -> Bool {
            guard let storage = textStorage, range.location < storage.length else { return false }
            if storage.attribute(.linkURL, at: range.location, effectiveRange: nil) != nil { return true }
            if storage.attribute(.math, at: range.location, effectiveRange: nil) != nil { return true }
            if storage.attribute(.itemPill, at: range.location, effectiveRange: nil) != nil { return true }
            // A formula typed by hand is prose to the styler until its last dollar.
            if let written = engine.mathPreview?.range, NSIntersectionRange(written, range).length > 0 { return true }
            guard let font = storage.attribute(.font, at: range.location, effectiveRange: nil) as? NSFont else {
                return false
            }
            return font.pointSize < 1 || font.isFixedPitch
        }
    }
#endif
