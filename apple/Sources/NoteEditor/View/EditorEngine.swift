import DesignKit
import Foundation
import OSLog
import ReadingCore

/// Everything about the editor that is not a particular platform's text
/// view: it restyles incrementally as the text changes and the caret moves,
/// and turns commands into edits. Both text views forward their delegate
/// callbacks here.
@MainActor
final class EditorEngine {
    private(set) weak var host: EditorHost?
    /// Written only here and by `EditorEngine+Math`, which marks the open formula in it.
    var document = MarkdownParser.parse("")
    /// The formula being edited. Changed through `EditorEngine+Math`.
    var math = MathState()
    /// The live result under an inline formula; the view draws it.
    var mathPreview: InlineMathPreview?
    var onMathPreviewChange: (InlineMathPreview?) -> Void = { _ in }
    /// Whether LaTeX is being written, in an open formula or one typed by hand: iPhone swaps
    /// its keys and turns autocorrection off meanwhile.
    var onWritingMathChange: (Bool) -> Void = { _ in }
    var isWritingMath = false
    /// The open equation or the caret in it changed: the view keeps its live result in sight.
    var onEquationEdit: () -> Void = {}
    /// The selection as last handled, to tell which way the caret is moving.
    private(set) var settledSelection = NSRange(location: 0, length: 0)
    private var pendingEdit: (range: NSRange, replacementLength: Int)?
    /// What a command's edit leaves open, applied once its text is in.
    private var pendingOpen: OpenMath?
    private var revealedRange: NSRange?
    /// The selection the block rows were last drawn with (they paint it themselves).
    private var paintedSelection = NSRange(location: 0, length: 0)
    private var isStyling = false
    /// True while a command's own edit is going through the text view, so the
    /// key handlers do not intercept it again.
    private(set) var isRunningCommand = false
    /// Where the `/` that opened the slash menu was typed; nil while it is shut.
    var slashAnchor: Int?
    /// Set only through `EditorEngine+Slash`, which tells the view.
    var slashMenu: SlashMenu?
    /// The items the note can link to; nil where there are none (a sample).
    var itemLinks: NoteItemLinks?
    /// Where the picker for a link to an item is open; nil while it is shut.
    var itemOpening: ItemPicker.Opening? {
        didSet { if (oldValue == nil) != (itemOpening == nil) { onItemPickerOpen() } }
    }
    /// What a command's brackets open, applied once they are in.
    var pendingItemOpening: ItemPicker.Opening?
    /// The picker opened or closed, with or without rows: iPhone turns autocorrection off meanwhile.
    var onItemPickerOpen: () -> Void = {}
    var itemPicker: ItemPicker?
    /// The items whose changes are being followed, and which following of them is the current one.
    var watchedItems: Set<String> = []
    var itemWatch = 0
    /// The site icons asked for already, each once.
    var askedIcons: Set<[URL]> = []
    /// Set only through `updateCaretMenu`, which tells the view to show, move or hide it.
    var caretMenu: CaretMenu?
    var onCaretMenuChange: (CaretMenu?) -> Void = { _ in }
    var onTextChange: (String) -> Void = { _ in }
    var onUploadImage: ((Data, String) async throws -> String)?
    /// Mid-edit or mid-restyle, when the text and what is known about it disagree.
    var isBusy: Bool { isStyling || pendingEdit != nil }
    private let logger = Logger(subsystem: "NoteEditor", category: "engine")

    init(host: EditorHost) {
        self.host = host
    }

    // MARK: Text

    func load(_ text: String) {
        guard let host else { return }
        let selection = host.selection
        closeSlashMenu()
        forgetItemPicker()
        setOpen(nil)
        host.resetText(text)
        restyleEverything()
        host.selection = NSRange(location: min(selection.location, (text as NSString).length), length: 0)
    }

    func willChange(range: NSRange, replacement: String) {
        pendingEdit = (range, (replacement as NSString).length)
    }

    func didChange() {
        guard let host else { return }
        let text = host.storage.string as NSString
        let oldBlocks = document.regions
        moveItemOpening(with: pendingEdit, change: text.length - document.length)
        if let opening = pendingItemOpening { itemOpening = opening }
        moveMath(with: pendingEdit)
        if let opens = pendingOpen { setOpen(opens) }
        pendingOpen = nil
        document = MarkdownParser.parse(text, openInline: math.open?.inlineRange)
        settleMath()
        let reveal = revealLines(for: host.selection)
        var dirty: [NSRange] = revealedRange.map { [$0] } ?? []
        if let edit = pendingEdit {
            dirty.append(NSRange(location: edit.range.location, length: edit.replacementLength))
            dirty += DirtyRegions.changedBlocks(
                old: oldBlocks, new: document.regions, editRange: edit.range, replacementLength: edit.replacementLength)
        } else {
            dirty.append(NSRange(location: 0, length: text.length))
        }
        if let edit = pendingEdit {
            noteTypedSlash(edit)
            noteTypedBrackets(edit)
        }
        pendingEdit = nil
        restyle(dirty, reveal: reveal, text: text)
        onTextChange(savedText)
        watchItems()
        // The selection moved during the edit and was skipped then.
        selectionDidChange()
    }

    func selectionDidChange() {
        // UIKit moves the selection inside an edit, before the change is
        // reported: the text is already shorter but the document and the
        // revealed range still describe the old one. `didChange` catches up. AppKit's undo
        // does it without even announcing the edit, so the lengths are compared too.
        guard let host, !isStyling, pendingEdit == nil, document.length == host.storage.length else { return }
        let text = host.storage.string as NSString
        let changedMath = followMath(host.selection)
        let reveal = revealLines(for: host.selection)
        if !changedMath.isEmpty || reveal.map(revealRange(for:)) != revealedRange {
            restyle(changedMath + (revealedRange.map { [$0] } ?? []), reveal: reveal, text: text)
        } else if let range = revealedRange, NSMaxRange(range) <= text.length,
            text.range(of: "](", range: range).location != NSNotFound
        {
            // A link's url shows only while the caret is at that link, so moving along its line restyles it.
            restyle([], reveal: reveal, text: text)
        }
        repaintBlocks(touching: [paintedSelection, host.selection], text: text)
        paintedSelection = host.selection
        settledSelection = host.selection
        updateSlashMenu()
        updateItemPicker()
        updateMathPreview()
        host.setTypingAttributes(
            StyleApplier.typingAttributes(
                forLine: document.lineIndex(at: host.selection.location), document: document, revealed: true))
    }

    /// Markers show only while the editor has focus.
    func focusChanged() {
        guard let host else { return }
        if !host.hasFocus {
            closeSlashMenu()
            closeItemPicker()
        }
        let text = host.storage.string as NSString
        let changedMath = followMath(host.selection)
        restyle(
            changedMath + (revealedRange.map { [$0] } ?? []), reveal: revealLines(for: host.selection), text: text)
        updateMathPreview()
        // The caret may have been waiting on an equation's line.
        let selection = snapped(host.selection)
        if host.hasFocus, selection != host.selection { host.selection = selection }
    }

    /// Restyles formulas that opened or closed, and links whose item changed.
    func restyleAtoms(_ ranges: [NSRange]) {
        guard let host else { return }
        restyle(ranges, reveal: revealLines(for: host.selection), text: host.storage.string as NSString)
    }

    private func restyleEverything() {
        guard let host else { return }
        let text = host.storage.string as NSString
        document = MarkdownParser.parse(text)
        restyle([NSRange(location: 0, length: text.length)], reveal: revealLines(for: host.selection), text: text)
        watchItems()
    }

    private func restyle(_ ranges: [NSRange], reveal: ClosedRange<Int>?, text: NSString) {
        guard let host else { return }
        var lines = Set<Int>()
        for range in ranges {
            let location = min(range.location, text.length)
            let clamped = NSRange(location: location, length: min(range.length, text.length - location))
            lines.formUnion(document.lineIndices(touching: clamped))
        }
        if let reveal { lines.formUnion(reveal) }
        isStyling = true
        StyleApplier.apply(
            lines.sorted(), document: document, text: text, reveal: reveal, selection: host.selection, math: math,
            itemTarget: { [itemLinks] in itemLinks?.target($0) }, to: host.storage)
        isStyling = false
        revealedRange = reveal.map(revealRange(for:))
        if let first = lines.min(), let last = lines.max() {
            let start = document.lines[first].fullRange.location
            host.invalidateLayout(NSRange(location: start, length: NSMaxRange(document.lines[last].fullRange) - start))
        }
    }

    /// Card and code rows draw the selection over their own surface, so a
    /// selection change must redraw the rows it leaves and the ones it reaches.
    private func repaintBlocks(touching selections: [NSRange], text: NSString) {
        guard let host else { return }
        var low = Int.max
        var high = Int.min
        for selection in selections where selection.length > 0 && NSMaxRange(selection) <= text.length {
            for index in document.lineIndices(touching: selection) where document.lines[index].block != nil {
                low = min(low, document.lines[index].fullRange.location)
                high = max(high, NSMaxRange(document.lines[index].fullRange))
            }
        }
        guard low < high else { return }
        host.invalidateLayout(NSRange(location: low, length: high - low))
    }

    // MARK: Reveal

    /// The lines whose markers show: the caret's or selection's, and a whole
    /// code block when the caret is in one.
    private func revealLines(for selection: NSRange) -> ClosedRange<Int>? {
        guard host?.hasFocus == true else { return nil }
        let first = document.lineIndex(at: selection.location)
        let endLocation = selection.length > 0 ? NSMaxRange(selection) - 1 : selection.location
        var low = first
        var high = max(first, document.lineIndex(at: endLocation))
        if let blockIndex = document.lines[first].block, document.blocks[blockIndex].kind == .code {
            let lines = document.blocks[blockIndex].lines
            low = min(low, lines.lowerBound)
            high = max(high, lines.upperBound - 1)
        }
        return low...high
    }

    private func revealRange(for lines: ClosedRange<Int>) -> NSRange {
        let start = document.lines[lines.lowerBound].fullRange.location
        return NSRange(location: start, length: NSMaxRange(document.lines[lines.upperBound].fullRange) - start)
    }

    func select(_ range: NSRange) {
        host?.selection = range
    }

    // MARK: Arrow keys

    private func isHidden(at index: Int) -> Bool {
        guard let host, index >= 0, index < host.storage.length,
            let font = host.storage.attribute(.font, at: index, effectiveRange: nil) as? PlatformFont
        else { return false }
        return font.pointSize < 1
    }

    /// Moves the caret one visible character, stepping over hidden marker
    /// runs (a task's checkbox source) instead of spending a keypress on each
    /// character, and selects a typeset formula or a link to an item. False when nothing is hidden there,
    /// so the text view does its ordinary move.
    func moveCaret(forward: Bool) -> Bool {
        guard let host, host.selection.length == 0 else { return false }
        let start = host.selection.location
        // As at an equation: the formula is selected on the way past, so Return can open it.
        if let atom = closedAtom(beside: start, before: !forward) {
            host.selection = atom.range
            return true
        }
        let length = host.storage.length
        var position = start
        if forward {
            guard isHidden(at: start) else { return false }
            while position < length, isHidden(at: position) { position += 1 }
            position = min(length, position + 1)
        } else {
            guard isHidden(at: start - 1) else { return false }
            while position > 0, isHidden(at: position - 1) { position -= 1 }
            position = max(0, position - 1)
        }
        host.selection = NSRange(location: position, length: 0)
        return true
    }

    // MARK: Commands

    func context() -> EditorContext? {
        guard let host else { return nil }
        return EditorContext(text: host.storage.string, selection: host.selection)
    }

    @discardableResult
    func run(_ edit: (EditorContext) -> EditorEdit?) -> Bool {
        guard let context = context(), let result = edit(context), let host else { return false }
        pendingEdit = (result.range, (result.replacement as NSString).length)
        pendingOpen = result.opens
        isRunningCommand = true
        host.replaceText(result.range, with: result.replacement)
        host.selection = result.selection
        isRunningCommand = false
        return true
    }

    // Markers around an equation's dollars would stop it from being one.
    func toggleInline(_ marker: String) {
        if selectedFormula?.isEquation != true { run { InlineCommands.toggle(marker, in: $0) } }
    }
    func insertLink() {
        if selectedFormula?.isEquation != true { run { InlineCommands.link(in: $0) } }
    }
    func insertCodeBlock() { run { LinePrefixCommands.codeBlock(in: $0) } }
    func toggleList(_ marker: ListCommands.Marker) { run { ListCommands.toggleList(marker, in: $0) } }
    func makeFlashcard() {
        if run({ CardCommands.make(in: $0) }) { Haptics.cardMade() }
    }

    /// Where a card's block sits in the text, for scrolling to it.
    func cardRange(id: String) -> NSRange? {
        guard let host else { return nil }
        return document.cardBlock(id: id, in: host.storage.string as NSString)?.range
    }

    /// The end of a card's question, where the caret goes to change it.
    func questionEnd(ofCard id: String) -> Int? {
        guard let host, let range = cardRange(id: id) else { return nil }
        let separator = (host.storage.string as NSString).range(of: "\n---", range: range)
        return separator.location == NSNotFound ? range.location : separator.location
    }

    func deleteCard() { run { CardCommands.delete(in: $0) } }
    func unwrapCard() { run { CardCommands.unwrap(in: $0) } }

    func handleReturn() -> Bool {
        if handleMathReturn() || openSelectedItem() || handleStickyReturn() { return true }
        return run {
            FenceCommands.closeOnReturn(in: $0) ?? MathCommands.closeOnReturn(in: $0) ?? ListCommands.returnKey(in: $0)
        }
    }
    func handleTab(backward: Bool) -> Bool {
        if !backward, math.open != nil { return moveToNextSlot() }
        return run { ListCommands.tab(backward: backward, in: $0) }
    }
    func handleBackspace() -> Bool {
        if handleMathBackspace() { return true }
        return run { ListCommands.backspace(in: $0) }
    }
    func pasteURL(_ url: String) -> Bool {
        // On a selected link to an item it goes after it, as typing does: no link inside a link.
        selectedFormula?.isEquation != true && selectedItemLink == nil
            && run { InlineCommands.linkSelection(to: url, in: $0) }
    }

    /// Where the caret is, for menu validation.
    var isInCard: Bool {
        guard let context = context() else { return false }
        return context.document.card(at: context.document.lineIndex(at: context.selection.location)) != nil
    }

    var canMakeCard: Bool {
        guard let context = context() else { return false }
        return CardCommands.canMakeCard(in: context)
    }

    /// Toggles the checkbox on a line; true when there was one.
    func toggleTask(atOffset offset: Int) -> Bool {
        run { context in
            ListCommands.toggleTask(atLine: context.document.lineIndex(at: offset), in: context)
        }
    }

    func isTaskLine(atOffset offset: Int) -> Bool {
        guard let context = context() else { return false }
        if case .task = context.document.lines[context.document.lineIndex(at: offset)].kind { return true }
        return false
    }

    // MARK: Images

    /// Uploads pasted image data and inserts the markdown for it.
    func pasteImage(_ data: Data, mimeType: String) {
        guard let upload = onUploadImage else { return }
        Task { [weak self] in
            do {
                let url = try await upload(data, mimeType)
                self?.run { .replacing($0.selection, with: "![image](\(url))") }
            } catch {
                self?.logger.error("image upload failed: \(error.localizedDescription)")
            }
        }
    }
}
