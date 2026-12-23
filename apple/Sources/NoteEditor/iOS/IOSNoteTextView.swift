#if os(iOS)
    import DesignKit
    import SwiftUI
    import UIKit

    /// The iPhone notes editor: a UITextView on TextKit 2 whose text is the
    /// markdown, styled live by `EditorEngine`.
    final class NoteTextView: UITextView, EditorHost, UITextViewDelegate, UIGestureRecognizerDelegate {
        let layoutDelegate = EditorLayoutDelegate()
        private(set) var engine: EditorEngine!
        private lazy var slashMenu = SlashMenuPresenter(textView: self)
        private lazy var mathPreview = MathPreviewPresenter(textView: self)
        private let placeholderLabel = UILabel()
        lazy var toolbar = KeyboardToolbar(
            engine: engine, dismiss: { [weak self] in self?.resignFirstResponder() })
        private var didStartAtTop = false
        private var touchStart: (location: CGPoint, time: TimeInterval)?
        /// The last touch landed on a checkbox or a link, so the tap must not
        /// start editing.
        private var touchWasOnControl = false
        /// The typeset formula the last touch landed on, by where its source starts.
        private var touchedFormula: Int?
        /// A view that scrolls above the text (the item's title and link), hosted SwiftUI
        /// pinned to its top.
        var headerView: UIView? {
            didSet {
                oldValue?.removeFromSuperview()
                if let headerView { headerContainer.addSubview(headerView) }
                if headerContainer.superview == nil { addSubview(headerContainer) }
                invalidateHeader()
            }
        }
        /// Holds the header at the header's height, so touches below it reach the notes. The
        /// header itself sits on a canvas of a fixed height inside it: hosting centres its
        /// content, so a view resized as the header animated (the link preview opening) carried
        /// the whole header down and back up. At a fixed height, nothing but the header moves.
        private let headerContainer = UIView()
        private static let headerCanvasHeight: CGFloat = 2000
        private var headerHeight: CGFloat?
        /// The notes' top edge following a header that changed height.
        private lazy var headerFollow = FollowMotion(duration: Self.headerMotion) { [weak self] in
            self?.setNeedsLayout()
            self?.layoutIfNeeded()
        }
        /// How far the content has scrolled, for a title that moves into the bar.
        var onScroll: ((CGFloat) -> Void)?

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
            engine.onSlashMenuChange = { [weak self] menu in self?.slashMenu.show(menu) }
            engine.onMathPreviewChange = { [weak self] preview in self?.mathPreview.show(preview) }
            engine.onWritingMathChange = { [weak self] isOn in self?.setWritesMath(isOn) }
            engine.onEquationEdit = { [weak self] in self?.showEquationResult() }
            layoutManager.delegate = layoutDelegate
            (layoutManager.textContentManager as? NSTextContentStorage)?.delegate = layoutDelegate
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
            // Insets are set in layoutSubviews, so the notes can run under the home indicator.
            contentInsetAdjustmentBehavior = .never
            keyboardDismissMode = .interactive
            inputAccessoryView = toolbar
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
            guard let textRange = textRange(for: range) else { return }
            textLayoutManager?.invalidateLayout(for: textRange)
        }

        private func textRange(for range: NSRange) -> NSTextRange? {
            guard let content = textLayoutManager?.textContentManager,
                let start = content.location(content.documentRange.location, offsetBy: range.location),
                let end = content.location(start, offsetBy: range.length)
            else { return nil }
            return NSTextRange(location: start, end: end)
        }

        func textViewDidBeginEditing(_ textView: UITextView) { engine.focusChanged() }

        func textViewDidEndEditing(_ textView: UITextView) {
            // UIKit stops showing a selection the text view no longer edits; collapse it so
            // card and code rows, which paint their own, stop showing it too.
            if selectedRange.length > 0 { selectedRange = NSRange(location: selectedRange.location, length: 0) }
            engine.focusChanged()
        }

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
            let bottomSafeArea = homeIndicatorOverlap()
            let header = layoutHeader()
            let insets = UIEdgeInsets(
                top: (headerFollow.value ?? header) + 12, left: side, bottom: 48 + bottomSafeArea, right: side)
            if textContainerInset != insets { textContainerInset = insets }
            if verticalScrollIndicatorInsets.bottom != bottomSafeArea {
                verticalScrollIndicatorInsets.bottom = bottomSafeArea
            }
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

        func invalidateHeader() {
            headerHeight = nil
            setNeedsLayout()
        }

        /// The header changed and may animate its height (the link preview opening): the header
        /// takes its new size at once, SwiftUI unfolding it inside, and the notes under it
        /// follow over the same time, as on the Mac, instead of jumping to where they end.
        /// Resized at once, before SwiftUI draws the new header: a header bigger than its view
        /// for even a frame is centred in it, and the whole header sank and rose again.
        func headerChanged() {
            let before = headerHeight
            headerHeight = nil
            guard window != nil, let before else {
                setNeedsLayout()
                return
            }
            let after = layoutHeader()
            if after != before { headerFollow.run(from: before, to: after) }
            setNeedsLayout()
        }

        /// The link preview's own timing (`LinkPreview.motion`).
        private static let headerMotion: TimeInterval = 0.42

        /// Sizes the header to its content at this width, measured once per change.
        private func layoutHeader() -> CGFloat {
            guard let headerView else { return 0 }
            if headerHeight == nil || headerView.frame.width != bounds.width {
                headerHeight =
                    headerView.sizeThatFits(CGSize(width: bounds.width, height: 0)).height
            }
            let height = headerHeight ?? 0
            let canvas = CGRect(x: 0, y: 0, width: bounds.width, height: Self.headerCanvasHeight)
            let frame = CGRect(x: 0, y: 0, width: bounds.width, height: height)
            UIView.performWithoutAnimation {
                if headerView.frame != canvas { headerView.frame = canvas }
                if headerContainer.frame != frame { headerContainer.frame = frame }
            }
            return height
        }

        /// How much of the view sits under the home indicator: the notes scroll
        /// to the screen's edge but their last line stops above it.
        private func homeIndicatorOverlap() -> CGFloat {
            guard let window else { return 0 }
            let bottom = convert(bounds, to: window).maxY
            return max(0, bottom - (window.bounds.height - window.safeAreaInsets.bottom))
        }

        func scrollViewDidScroll(_ scrollView: UIScrollView) { onScroll?(contentOffset.y) }

        /// Touches on the header belong to it (its title field, its link chip);
        /// only the scroll pan may start there.
        override func gestureRecognizerShouldBegin(_ recognizer: UIGestureRecognizer) -> Bool {
            // A tap on a formula opens it; it must not put the caret beside it too.
            if touchedFormula != nil, recognizer is UITapGestureRecognizer { return false }
            // A tap on the slash menu picks a row; it must not move the caret too.
            if let menu = slashMenu.view, recognizer !== panGestureRecognizer,
                menu.frame.contains(recognizer.location(in: self))
            {
                return false
            }
            if headerView != nil, recognizer !== panGestureRecognizer,
                recognizer.location(in: self).y < headerContainer.frame.maxY
            {
                return false
            }
            return super.gestureRecognizerShouldBegin(recognizer)
        }

        // MARK: Delegate

        func textView(_ textView: UITextView, shouldChangeTextIn range: NSRange, replacementText text: String) -> Bool {
            if !engine.isRunningCommand {
                if text != "\n", engine.handleMathTyping(text) { return false }
                if text == "\n" || text == "\t", engine.handleSlashKey(.pick) { return false }
                if text == "\n", engine.handleReturn() { return false }
                if text == "\t", engine.handleTab(backward: false) { return false }
                if text.isEmpty, range.length == 1, engine.handleBackspace() { return false }
                if text.isEmpty, engine.handleMathDeletion(of: range) { return false }
            }
            engine.willChange(range: range, replacement: text)
            return true
        }

        func textViewDidChange(_ textView: UITextView) {
            engine.didChange()
            placeholderLabel.isHidden = !text.isEmpty
        }

        func textViewDidChangeSelection(_ textView: UITextView) {
            let snapped = engine.snapped(selectedRange)
            if snapped != selectedRange {
                // Comes back here with the range it settles on.
                selectedRange = snapped
                return
            }
            layoutDelegate.selection = selectedRange.length > 0 ? textRange(for: selectedRange) : nil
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
                touchedFormula = textLayoutManager.flatMap { hit?.formulaStart(in: $0) }
                touchWasOnControl =
                    (hit?.isOnCheckbox ?? false) || (!isFirstResponder && hit?.linkURL(in: storage) != nil)
            case .ended:
                let formula = touchedFormula
                defer {
                    touchWasOnControl = false
                    // After the text view's own tap has been turned down.
                    DispatchQueue.main.async { [weak self] in self?.touchedFormula = nil }
                }
                guard let start = touchStart, ProcessInfo.processInfo.systemUptime - start.time < 0.35 else { return }
                if let formula {
                    // Not a flick that began on it.
                    let distance = hypot(location.x - start.location.x, location.y - start.location.y)
                    if distance < 10 { openFormula(startingAt: formula) }
                    return
                }
                guard let hit = hit(at: location) else {
                    focusAtEnd(ifBelowTextAt: location)
                    return
                }
                if hit.isOnCheckbox {
                    _ = engine.toggleTask(atOffset: hit.offset)
                } else if !isFirstResponder, let url = hit.linkURL(in: storage) {
                    UIApplication.shared.open(url)
                }
            case .cancelled, .failed:
                touchedFormula = nil
            default:
                break
            }
        }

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
