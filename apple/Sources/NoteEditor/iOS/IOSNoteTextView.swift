#if os(iOS)
    import DesignKit
    import SwiftUI
    import UIKit

    /// The iPhone notes editor: a UITextView on TextKit 2 whose text is the
    /// markdown, styled live by `EditorEngine`.
    final class NoteTextView: UITextView, EditorHost, UITextViewDelegate, UIGestureRecognizerDelegate {
        let layoutDelegate = EditorLayoutDelegate()
        private(set) var engine: EditorEngine!
        private let placeholderLabel = UILabel()
        private var didStartAtTop = false
        private var touchStart: (location: CGPoint, time: TimeInterval)?
        /// The last touch landed on a checkbox or a link, so the tap must not
        /// start editing.
        private var touchWasOnControl = false

        static func make() -> NoteTextView {
            // Built by hand: UITextView drops a delegate set on its own layout
            // manager, so the layout manager must be ours.
            let contentStorage = NSTextContentStorage()
            let layoutManager = NSTextLayoutManager()
            contentStorage.addTextLayoutManager(layoutManager)
            let container = NSTextContainer(size: CGSize(width: 320, height: CGFloat.greatestFiniteMagnitude))
            container.widthTracksTextView = true
            layoutManager.textContainer = container
            let view = NoteTextView(frame: .zero, textContainer: container)
            view.configure(layoutManager: layoutManager)
            return view
        }

        private func configure(layoutManager: NSTextLayoutManager) {
            engine = EditorEngine(host: self)
            layoutManager.delegate = layoutDelegate
            delegate = self
            backgroundColor = .clear
            tintColor = EditorColors.accent
            textContainer.lineFragmentPadding = 0
            smartQuotesType = .no
            smartDashesType = .no
            smartInsertDeleteType = .no
            spellCheckingType = .yes
            autocorrectionType = .default
            autocapitalizationType = .sentences
            alwaysBounceVertical = true
            keyboardDismissMode = .interactive
            inputAccessoryView = KeyboardToolbar(
                engine: engine, dismiss: { [weak self] in self?.resignFirstResponder() })
            placeholderLabel.font = EditorFonts.font(FontSpec(size: EditorScale.body))
            placeholderLabel.textColor = EditorColors.marker
            addSubview(placeholderLabel)
            let tracker = UILongPressGestureRecognizer(target: self, action: #selector(touchTracked(_:)))
            tracker.minimumPressDuration = 0
            tracker.cancelsTouchesInView = false
            tracker.delegate = self
            addGestureRecognizer(tracker)
        }

        var placeholder: String {
            get { placeholderLabel.text ?? "" }
            set { placeholderLabel.text = newValue }
        }

        // MARK: EditorHost

        var storage: NSTextStorage { textStorage }

        var selection: NSRange {
            get { selectedRange }
            set {
                selectedRange = newValue
                scrollRangeToVisible(newValue)
            }
        }

        func replaceText(_ range: NSRange, with text: String) {
            guard let start = position(from: beginningOfDocument, offset: range.location),
                let end = position(from: start, offset: range.length), let textRange = textRange(from: start, to: end)
            else { return }
            replace(textRange, withText: text)
        }

        var hasFocus: Bool { isFirstResponder }

        func invalidateLayout(_ range: NSRange) {
            guard let manager = textLayoutManager, let content = manager.textContentManager,
                let start = content.location(content.documentRange.location, offsetBy: range.location),
                let end = content.location(start, offsetBy: range.length),
                let textRange = NSTextRange(location: start, end: end)
            else { return }
            manager.invalidateLayout(for: textRange)
        }

        func textViewDidBeginEditing(_ textView: UITextView) { engine.focusChanged() }

        func textViewDidEndEditing(_ textView: UITextView) { engine.focusChanged() }

        func resetText(_ text: String) {
            guard self.text != text else { return }
            self.text = text
            undoManager?.removeAllActions()
            placeholderLabel.isHidden = !text.isEmpty
        }

        func setTypingAttributes(_ attributes: [NSAttributedString.Key: Any]) {
            typingAttributes = attributes
        }

        // MARK: Showing a card

        /// Scrolls so the card's block sits in the upper part of the view and
        /// flashes a soft wash over it that fades out.
        func showCard(id: String) {
            guard let range = engine.cardRange(id: id), let manager = textLayoutManager,
                let content = manager.textContentManager,
                let start = content.location(content.documentRange.location, offsetBy: range.location),
                let end = content.location(start, offsetBy: range.length),
                let textRange = NSTextRange(location: start, end: end)
            else { return }
            manager.ensureLayout(for: textRange)
            var frame = CGRect.null
            manager.enumerateTextSegments(in: textRange, type: .standard, options: []) { _, segment, _, _ in
                frame = frame.union(segment)
                return true
            }
            guard !frame.isNull else { return }
            let column = CGRect(
                x: textContainerInset.left - 6, y: frame.minY + textContainerInset.top - 4,
                width: bounds.width - textContainerInset.left - textContainerInset.right + 12, height: frame.height + 8)
            let maxOffset = max(
                -adjustedContentInset.top, contentSize.height - bounds.height + adjustedContentInset.bottom)
            let target = min(max(column.minY - 96, -adjustedContentInset.top), maxOffset)
            setContentOffset(CGPoint(x: 0, y: target), animated: true)
            let wash = UIView(frame: column)
            wash.isUserInteractionEnabled = false
            wash.backgroundColor = EditorColors.accent.withAlphaComponent(0.16)
            wash.layer.cornerRadius = Theme.radiusControl + 2
            wash.layer.cornerCurve = .continuous
            wash.alpha = 0
            addSubview(wash)
            UIView.animate(withDuration: 0.25, delay: 0.25, options: .curveEaseOut) {
                wash.alpha = 1
            } completion: { _ in
                UIView.animate(withDuration: 0.9, delay: 0.5, options: .curveEaseIn) {
                    wash.alpha = 0
                } completion: { _ in
                    wash.removeFromSuperview()
                }
            }
        }

        // MARK: Layout

        override func layoutSubviews() {
            super.layoutSubviews()
            let side = max(20, ((bounds.width - EditorScale.maxColumnWidth) / 2).rounded())
            let insets = UIEdgeInsets(top: 12, left: side, bottom: 48, right: side)
            if textContainerInset != insets { textContainerInset = insets }
            // Restyling changes line heights after the first layout, which
            // leaves the note scrolled past its title; start at the top once.
            if !didStartAtTop, bounds.height > 0, !isFirstResponder {
                didStartAtTop = true
                contentOffset = CGPoint(x: 0, y: -adjustedContentInset.top)
            }
            placeholderLabel.sizeToFit()
            placeholderLabel.frame.origin = CGPoint(x: insets.left, y: insets.top)
            placeholderLabel.isHidden = !text.isEmpty
        }

        // MARK: Delegate

        func textView(_ textView: UITextView, shouldChangeTextIn range: NSRange, replacementText text: String) -> Bool {
            if !engine.isRunningCommand {
                if text == "\n", engine.handleReturn() { return false }
                if text == "\t", engine.handleTab(backward: false) { return false }
                if text.isEmpty, range.length == 1, engine.handleBackspace() { return false }
            }
            engine.willChange(range: range, replacement: text)
            return true
        }

        func textViewDidChange(_ textView: UITextView) {
            engine.didChange()
            placeholderLabel.isHidden = !text.isEmpty
        }

        func textViewDidChangeSelection(_ textView: UITextView) {
            engine.selectionDidChange()
        }

        func textViewShouldBeginEditing(_ textView: UITextView) -> Bool { !touchWasOnControl }

        func textView(
            _ textView: UITextView, editMenuForTextIn range: NSRange, suggestedActions: [UIMenuElement]
        ) -> UIMenu? {
            UIMenu(children: editorMenuElements() + suggestedActions)
        }

        // MARK: Touches

        func gestureRecognizer(
            _ gestureRecognizer: UIGestureRecognizer, shouldRecognizeSimultaneouslyWith other: UIGestureRecognizer
        ) -> Bool { true }

        private func hit(at location: CGPoint) -> TextHit? {
            guard let manager = textLayoutManager else { return nil }
            return TextHit.at(
                CGPoint(x: location.x - textContainerInset.left, y: location.y - textContainerInset.top), in: manager)
        }

        @objc private func touchTracked(_ recognizer: UILongPressGestureRecognizer) {
            let location = recognizer.location(in: self)
            switch recognizer.state {
            case .began:
                touchStart = (location, ProcessInfo.processInfo.systemUptime)
                let hit = hit(at: location)
                touchWasOnControl =
                    (hit?.isOnCheckbox ?? false) || (!isFirstResponder && hit?.linkURL(in: storage) != nil)
            case .ended:
                defer { touchWasOnControl = false }
                guard let start = touchStart, ProcessInfo.processInfo.systemUptime - start.time < 0.35 else { return }
                guard let hit = hit(at: location) else {
                    focusAtEnd(ifBelowTextAt: location)
                    return
                }
                if hit.isOnCheckbox {
                    _ = engine.toggleTask(atOffset: hit.offset)
                } else if !isFirstResponder, let url = hit.linkURL(in: storage) {
                    UIApplication.shared.open(url)
                }
            default:
                break
            }
        }

        /// A tap in the empty space under the last line starts editing at the
        /// end of the note, as it would in any notes app.
        private func focusAtEnd(ifBelowTextAt location: CGPoint) {
            guard !isFirstResponder, let manager = textLayoutManager else { return }
            manager.ensureLayout(for: manager.documentRange)
            let textBottom = manager.usageBoundsForTextContainer.maxY + textContainerInset.top
            guard location.y > textBottom else { return }
            selectedRange = NSRange(location: textStorage.length, length: 0)
            becomeFirstResponder()
        }

        // MARK: Hardware keyboard

        override var keyCommands: [UIKeyCommand]? {
            let commands = [
                UIKeyCommand(action: #selector(boldCommand), input: "b", modifierFlags: .command),
                UIKeyCommand(action: #selector(italicCommand), input: "i", modifierFlags: .command),
                UIKeyCommand(action: #selector(codeCommand), input: "e", modifierFlags: .command),
                UIKeyCommand(action: #selector(linkCommand), input: "k", modifierFlags: .command),
                UIKeyCommand(action: #selector(cardCommand), input: "k", modifierFlags: [.command, .shift]),
                UIKeyCommand(action: #selector(outdentCommand), input: "\t", modifierFlags: .shift),
            ]
            for command in commands { command.wantsPriorityOverSystemBehavior = true }
            return commands
        }

        @objc private func boldCommand() { engine.toggleInline("**") }
        @objc private func italicCommand() { engine.toggleInline("*") }
        @objc private func codeCommand() { engine.toggleInline("`") }
        @objc private func linkCommand() { engine.insertLink() }
        @objc private func cardCommand() { engine.makeFlashcard() }
        @objc private func outdentCommand() { _ = engine.handleTab(backward: true) }

        override func paste(_ sender: Any?) {
            if let text = UIPasteboard.general.string,
                engine.pasteURL(text.trimmingCharacters(in: .whitespacesAndNewlines))
            {
                return
            }
            if !UIPasteboard.general.hasStrings, let data = UIPasteboard.general.image?.pngData() {
                engine.pasteImage(data, mimeType: "image/png")
                return
            }
            super.paste(sender)
        }
    }
#endif
