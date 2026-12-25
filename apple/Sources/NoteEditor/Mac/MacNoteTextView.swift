#if os(macOS)
    import AppKit
    import SwiftUI

    /// The Mac notes editor: an NSTextView on TextKit 2 whose text is the
    /// markdown, styled live by `EditorEngine`.
    final class NoteTextView: NSTextView, EditorHost {
        let layoutDelegate = EditorLayoutDelegate()
        private(set) var engine: EditorEngine!
        private lazy var caretMenu = CaretMenuPresenter(textView: self)
        private lazy var mathPreview = MathPreviewPresenter(textView: self)
        var placeholder = ""
        /// Escape, once nothing in the notes has a use for it: the app moves the keyboard elsewhere.
        var onEscape: (() -> Void)?
        /// The link to an item the mouse went down on, until it comes up or moves away.
        var pressedLink: PressedLink?
        /// The least room beside the text column; the column is centred above this.
        var minimumSideInset: CGFloat = 24

        /// The note's own history. Loading another note clears it, without
        /// touching the window's stack, where deleting an item is undone.
        private let noteUndo = UndoManager()
        override var undoManager: UndoManager? { noteUndo }

        /// ⌘Z undoes typing first; once the note has nothing left, the
        /// window's last action (a deleted item, say).
        @objc func undo(_ sender: Any?) {
            if noteUndo.canUndo { reportingChange { noteUndo.undo() } } else { window?.undoManager?.undo() }
        }

        @objc func redo(_ sender: Any?) {
            if noteUndo.canRedo { reportingChange { noteUndo.redo() } } else { window?.undoManager?.redo() }
        }

        private var didReportChange = false

        /// AppKit can undo a command's edit without calling `didChangeText`: the note would be
        /// neither restyled nor saved.
        private func reportingChange(_ change: () -> Void) {
            let before = string
            didReportChange = false
            change()
            if !didReportChange, string != before { didChangeText() }
        }

        override func validateUserInterfaceItem(_ item: any NSValidatedUserInterfaceItem) -> Bool {
            switch item.action {
            case #selector(undo(_:)):
                let manager = noteUndo.canUndo ? noteUndo : window?.undoManager
                (item as? NSMenuItem)?.title = manager?.undoMenuItemTitle ?? "Undo"
                return manager?.canUndo == true
            case #selector(redo(_:)):
                let manager = noteUndo.canRedo ? noteUndo : window?.undoManager
                (item as? NSMenuItem)?.title = manager?.redoMenuItemTitle ?? "Redo"
                return manager?.canRedo == true
            default: return super.validateUserInterfaceItem(item)
            }
        }

        static func make() -> NoteTextView {
            let contentStorage = NSTextContentStorage()
            let layoutManager = NSTextLayoutManager()
            contentStorage.addTextLayoutManager(layoutManager)
            let container = NSTextContainer(size: NSSize(width: 600, height: CGFloat.greatestFiniteMagnitude))
            container.widthTracksTextView = true
            container.lineFragmentPadding = 0
            layoutManager.textContainer = container
            let view = NoteTextView(frame: .zero, textContainer: container)
            view.configure(layoutManager: layoutManager)
            return view
        }

        private func configure(layoutManager: NSTextLayoutManager) {
            engine = EditorEngine(host: self)
            engine.onCaretMenuChange = { [weak self] menu in self?.caretMenu.show(menu) }
            engine.onMathPreviewChange = { [weak self] preview in
                self?.mathPreview.show(preview)
                // Marks from before it looked like math.
                if let preview { self?.setSpellingState(0, range: preview.range) }
            }
            engine.onEquationEdit = { [weak self] in self?.showEquationResult() }
            layoutManager.delegate = layoutDelegate
            (layoutManager.textContentManager as? NSTextContentStorage)?.delegate = layoutDelegate
            isRichText = false
            allowsUndo = true
            drawsBackground = false
            usesFindBar = true
            isIncrementalSearchingEnabled = true
            isAutomaticQuoteSubstitutionEnabled = false
            isAutomaticDashSubstitutionEnabled = false
            isAutomaticTextReplacementEnabled = false
            isAutomaticLinkDetectionEnabled = false
            isAutomaticDataDetectionEnabled = false
            isAutomaticSpellingCorrectionEnabled = false
            smartInsertDeleteEnabled = false
            // Spelling marks only while writing: on at the first edit, off when focus leaves.
            isContinuousSpellCheckingEnabled = false
            isGrammarCheckingEnabled = false
            isVerticallyResizable = true
            isHorizontallyResizable = false
            autoresizingMask = [.width]
            insertionPointColor = EditorColors.accent
            selectedTextAttributes = [.backgroundColor: EditorColors.selection]
            textContainerInset = NSSize(width: 24, height: 28)
        }

        // MARK: EditorHost

        var storage: NSTextStorage { textStorage ?? NSTextStorage() }

        var selection: NSRange {
            get { selectedRange() }
            set { setSelectedRange(newValue) }
        }

        func replaceText(_ range: NSRange, with text: String) {
            breakUndoCoalescing()
            guard shouldChangeText(in: range, replacementString: text) else { return }
            storage.replaceCharacters(in: range, with: text)
            didChangeText()
        }

        var hasFocus: Bool { window?.firstResponder === self }
        var isComposing: Bool { hasMarkedText() }

        func endComposing() {
            guard hasMarkedText() else { return }
            unmarkText()
            inputContext?.discardMarkedText()
        }

        func invalidateLayout(_ range: NSRange) {
            guard let manager = textLayoutManager, let content = manager.textContentManager,
                let start = content.location(content.documentRange.location, offsetBy: range.location),
                let end = content.location(start, offsetBy: range.length),
                let textRange = NSTextRange(location: start, end: end)
            else { return }
            manager.invalidateLayout(for: textRange)
        }

        override func becomeFirstResponder() -> Bool {
            let became = super.becomeFirstResponder()
            if became { engine.focusChanged() }
            return became
        }

        override func resignFirstResponder() -> Bool {
            let resigned = super.resignFirstResponder()
            if resigned {
                isContinuousSpellCheckingEnabled = false
                DispatchQueue.main.async { [engine] in engine?.focusChanged() }
            }
            return resigned
        }

        func resetText(_ text: String) {
            guard string != text else { return }
            isContinuousSpellCheckingEnabled = false
            string = text
            undoManager?.removeAllActions()
        }

        func setTypingAttributes(_ attributes: [NSAttributedString.Key: Any]) {
            typingAttributes = attributes
        }

        // MARK: Layout

        /// A comfortable measure: the text column is at most 680pt and
        /// centred, whatever the window width.
        override func setFrameSize(_ newSize: NSSize) {
            super.setFrameSize(newSize)
            let side = max(minimumSideInset, ((newSize.width - EditorScale.maxColumnWidth) / 2).rounded())
            if textContainerInset.width != side {
                textContainerInset = NSSize(width: side, height: textContainerInset.height)
            }
            if engine?.caretMenu != nil { caretMenu.show(engine.caretMenu) }
            if engine?.mathPreview != nil { mathPreview.show(engine.mathPreview) }
        }

        override func draw(_ dirtyRect: NSRect) {
            super.draw(dirtyRect)
            guard string.isEmpty, !placeholder.isEmpty else { return }
            let font = EditorFonts.font(FontSpec(size: EditorScale.body))
            let attributes: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: EditorColors.marker]
            // On the empty line's baseline, where the caret and the first typed letter sit.
            let baseline = textContainerOrigin.y + EditorScale.bodyLineHeight + font.descender
            placeholder.draw(
                at: NSPoint(x: textContainerOrigin.x, y: baseline - font.ascender), withAttributes: attributes)
        }

        override func drawInsertionPoint(in rect: NSRect, color: NSColor, turnedOn flag: Bool) {
            super.drawInsertionPoint(in: caretRect(around: rect), color: color, turnedOn: flag)
        }

        override func updateInsertionPointStateAndRestartTimer(_ restartFlag: Bool) {
            super.updateInsertionPointStateAndRestartTimer(restartFlag)
            fitInsertionIndicator()
        }

        override func layout() {
            super.layout()
            fitInsertionIndicator()
            mathPreview.place()
        }

        override func handleTextCheckingResults(
            _ results: [NSTextCheckingResult], forRange range: NSRange, types checkingTypes: NSTextCheckingTypes,
            options: [NSSpellChecker.OptionKey: Any] = [:], orthography: NSOrthography, wordCount: Int
        ) {
            super.handleTextCheckingResults(
                results.filter { !isSyntax($0.range) }, forRange: range, types: checkingTypes, options: options,
                orthography: orthography, wordCount: wordCount)
        }

        /// Every mark ends up here. Some skip the results above: a word the caret has just left is
        /// marked directly.
        override func setSpellingState(_ value: Int, range: NSRange) {
            super.setSpellingState(value != 0 && isSyntax(range) ? 0 : value, range: range)
        }

        /// Scrolls to the first match of a search and selects it, with the
        /// system's find flash, and takes focus so typing carries on there.
        func reveal(_ query: String) {
            guard let range = NoteReveal.range(of: query, in: string) else { return }
            window?.makeFirstResponder(self)
            if let manager = textLayoutManager { manager.ensureLayout(for: manager.documentRange) }
            setSelectedRange(range)
            scrollRangeToVisible(range)
            showFindIndicator(for: range)
        }

        // MARK: Text changes

        override func shouldChangeText(in range: NSRange, replacementString: String?) -> Bool {
            if replacementString?.isEmpty == true, !noteUndo.isUndoing, !noteUndo.isRedoing,
                engine.handleDeletion(of: range)
            {
                return false
            }
            let allowed = super.shouldChangeText(in: range, replacementString: replacementString)
            if allowed { engine.willChange(range: range, replacement: replacementString ?? "") }
            return allowed
        }

        override func didChangeText() {
            super.didChangeText()
            didReportChange = true
            if !isContinuousSpellCheckingEnabled { isContinuousSpellCheckingEnabled = true }
            engine.didChange()
            needsDisplay = true
        }

        override func setSelectedRanges(
            _ ranges: [NSValue], affinity: NSSelectionAffinity, stillSelecting: Bool
        ) {
            // AppKit sets a selection while the view is being made, before there is an engine.
            let ranges =
                engine == nil || ranges.count != 1
                ? ranges : ranges.map { NSValue(range: engine.snapped($0.rangeValue)) }
            super.setSelectedRanges(ranges, affinity: affinity, stillSelecting: stillSelecting)
            engine?.selectionDidChange()
        }

        // MARK: Keys

        override func insertText(_ string: Any, replacementRange: NSRange) {
            if !hasMarkedText(), let text = string as? String, engine.handleMathTyping(text) { return }
            super.insertText(string, replacementRange: replacementRange)
        }

        override func setMarkedText(_ string: Any, selectedRange: NSRange, replacementRange: NSRange) {
            if !hasMarkedText() { engine.prepareForMarkedText() }
            super.setMarkedText(string, selectedRange: selectedRange, replacementRange: replacementRange)
        }

        override func doCommand(by selector: Selector) {
            if let key = menuKey(for: selector), engine.handleMenuKey(key) { return }
            let handled: Bool
            switch selector {
            case #selector(insertNewline(_:)): handled = engine.handleReturn()
            case #selector(insertTab(_:)): handled = engine.handleTab(backward: false)
            case #selector(insertBacktab(_:)): handled = engine.handleTab(backward: true)
            case #selector(deleteBackward(_:)): handled = engine.handleBackspace()
            case #selector(deleteWordBackward(_:)): handled = engine.handleMathBackspace()
            case #selector(deleteForward(_:)), #selector(deleteWordForward(_:)):
                handled = engine.handleMathForwardDelete()
            case #selector(moveUp(_:)): handled = engine.handleMoveAboveMath()
            case #selector(moveLeft(_:)), #selector(moveBackward(_:)):
                handled = engine.handleMoveAboveMath() || engine.moveCaret(forward: false)
            case #selector(moveRight(_:)), #selector(moveForward(_:)): handled = engine.moveCaret(forward: true)
            case #selector(cancelOperation(_:)) where engine.handleMathEscape(): handled = true
            case #selector(cancelOperation(_:)):
                // Never the word-completion popup.
                onEscape?()
                handled = true
            default: handled = false
            }
            if !handled { super.doCommand(by: selector) }
        }

        /// Return and Tab pick, the arrows (and ⌃N, ⌃P) move, Escape closes.
        private func menuKey(for selector: Selector) -> MenuKey? {
            switch selector {
            case #selector(insertNewline(_:)), #selector(insertTab(_:)): .pick
            case #selector(moveUp(_:)): .up
            case #selector(moveDown(_:)): .down
            case #selector(cancelOperation(_:)): .dismiss
            default: nil
            }
        }

        override func performKeyEquivalent(with event: NSEvent) -> Bool {
            guard window?.firstResponder === self else { return super.performKeyEquivalent(with: event) }
            let flags = event.modifierFlags.intersection([.command, .shift, .option, .control])
            let key = event.charactersIgnoringModifiers?.lowercased()
            switch (key, flags) {
            case ("b", .command): engine.toggleInline("**")
            case ("i", .command): engine.toggleInline("*")
            case ("e", .command): engine.toggleInline("`")
            case ("e", [.command, .shift]): engine.toggleFormula()
            case ("k", [.command, .option]): engine.insertLink()
            case ("k", [.command, .shift]): engine.makeFlashcard()
            default: return super.performKeyEquivalent(with: event)
            }
            return true
        }

        override func paste(_ sender: Any?) {
            let board = NSPasteboard.general
            if let text = board.string(forType: .string),
                engine.pasteURL(text.trimmingCharacters(in: .whitespacesAndNewlines))
            {
                return
            }
            if board.string(forType: .string) == nil, let png = pngData(from: board) {
                engine.pasteImage(png, mimeType: "image/png")
                return
            }
            if let text = board.string(forType: .string), engine.handleMathTyping(text) { return }
            pasteAsPlainText(sender)
        }

        private func pngData(from board: NSPasteboard) -> Data? {
            if let data = board.data(forType: .png) { return data }
            guard let tiff = board.data(forType: .tiff), let image = NSBitmapImageRep(data: tiff) else { return nil }
            return image.representation(using: .png, properties: [:])
        }

        // MARK: Mouse

        func hit(for event: NSEvent) -> TextHit? {
            guard let manager = textLayoutManager else { return nil }
            let point = convert(event.locationInWindow, from: nil)
            let origin = textContainerOrigin
            return TextHit.at(CGPoint(x: point.x - origin.x, y: point.y - origin.y), in: manager)
        }

        override func mouseDown(with event: NSEvent) {
            if let hit = hit(for: event) {
                if hit.isOnCheckbox, engine.toggleTask(atOffset: hit.offset) { return }
                if openFormula(at: hit, with: event) || pressLink(at: hit, with: event) { return }
                if event.modifierFlags.contains(.command), let url = hit.linkURL(in: storage) {
                    NSWorkspace.shared.open(url)
                    return
                }
            }
            super.mouseDown(with: event)
        }
    }
#endif
