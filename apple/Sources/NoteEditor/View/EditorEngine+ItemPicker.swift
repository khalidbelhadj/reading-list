import DesignKit
import Foundation

/// Choosing the item a link goes to. `[[`, the `/` menu, a menu item and the iPhone's button all
/// open the same picker under the caret; what is typed after the brackets searches the items.
extension EditorEngine {
    /// Whether a link to an item can go where the caret is.
    var canLinkToItem: Bool {
        guard itemLinks != nil, let context = context() else { return false }
        return math.open == nil && ItemLinkCommands.allowsLink(at: context.selection.location, in: context)
    }

    /// The Link to item command: the picker at the caret, or for the selected words.
    func linkToItem() {
        guard let host, itemLinks != nil, itemOpening == nil, math.open == nil else { return }
        host.endComposing()
        // A selected formula or link is not words: the new link goes after it.
        if let selected = selectedAtom {
            guard !selected.isEquation else { return }
            host.selection = NSRange(location: NSMaxRange(selected.range), length: 0)
        }
        closeSlashMenu()
        guard let context = context(), let begun = ItemLinkCommands.begin(in: context) else { return }
        openItemPicker(at: begun.edit.range.location, words: begun.words) { _ in begun.edit }
    }

    /// The second of two brackets the user just typed (not one a command wrote) opens the picker.
    func noteTypedBrackets(_ edit: (range: NSRange, replacementLength: Int)) {
        guard itemLinks != nil, itemOpening == nil, !isRunningCommand, math.open == nil, edit.replacementLength == 1,
            let context = context(), ItemLinkCommands.opens(at: edit.range.location, in: context)
        else { return }
        itemOpening = ItemPicker.Opening(
            range: NSRange(location: edit.range.location - 1, length: 2), isTyped: true)
    }

    /// Opens the picker on the brackets `edit` writes at `location`, with `words` after them.
    func openItemPicker(at location: Int, words: String?, writing edit: (EditorContext) -> EditorEdit?) {
        let length = 2 + ((words ?? "") as NSString).length
        // Known by the time the new text is reported, so that it is reported without the brackets.
        pendingItemOpening = ItemPicker.Opening(range: NSRange(location: location, length: length), words: words)
        run(edit)
        pendingItemOpening = nil
        updateItemPicker()
    }

    /// Keeps the picker's range on its brackets and all that is written after them. An edit the
    /// text view did not announce (an undo, an input method) is taken to be inside.
    func moveItemOpening(with edit: (range: NSRange, replacementLength: Int)?, change: Int) {
        guard let range = itemOpening?.range else { return }
        let end = NSMaxRange(range)
        if let edit, NSMaxRange(edit.range) <= range.location {
            itemOpening?.range.location += change
        } else if edit.map({ $0.range.location <= end }) ?? true {
            let reached = max(end, edit.map { NSMaxRange($0.range) } ?? end)
            itemOpening?.range.length = max(0, reached + change - range.location)
        }
    }

    /// The note as it should be saved: brackets a command wrote are only there while choosing.
    var savedText: String {
        guard let text = host?.storage.string else { return "" }
        guard let opening = itemOpening, let restored = Self.restored(opening, in: text as NSString) else {
            return text
        }
        return (text as NSString).replacingCharacters(in: opening.range, with: restored)
    }

    /// Follows the caret: searches again as the query changes, closes when the caret leaves it.
    func updateItemPicker() {
        // An input method's text is not the query yet, and must not be edited under it.
        guard let opening = itemOpening, let itemLinks, let host, !host.isComposing, let context = context()
        else { return }
        let longest = max(ItemLinkCommands.maxQueryLength, ((opening.words ?? "") as NSString).length)
        guard let query = ItemLinkCommands.query(in: opening.range, of: context, maxLength: longest)
        else { return closeItemPicker() }
        guard itemPicker?.query != query else { return }
        var rows = itemLinks.find(query)
        let title = query.trimmingCharacters(in: .whitespaces)
        if !title.isEmpty {
            rows.append(PaletteRow(id: ItemPicker.newNoteID, title: "New note “\(title)”", icon: .plus))
        }
        itemPicker = rows.isEmpty ? nil : ItemPicker(query: query, rows: rows)
        updateCaretMenu()
    }

    /// Writes the link to the picked item, made first when it is the new note.
    func pickItem(_ index: Int) {
        host?.endComposing()
        guard let picker = itemPicker, let opening = itemOpening, picker.rows.indices.contains(index) else { return }
        let row = picker.rows[index]
        let isNew = row.id == ItemPicker.newNoteID
        let title = isNew ? picker.query.trimmingCharacters(in: .whitespaces) : row.title
        forgetItemPicker()
        guard let id = isNew ? itemLinks?.create(title) : row.id else { return }
        run {
            ItemLinkCommands.link(to: id, title: title, words: opening.words, replacing: opening.range, in: $0)
        }
    }

    /// Escape: closes the picker and takes back the brackets a command wrote.
    func dismissItemPicker() {
        guard let opening = itemOpening else { return }
        forgetItemPicker()
        takeBack(opening)
    }

    /// The caret or the focus went elsewhere. After this turn of the run loop: the text can't
    /// change while its selection is changing.
    func closeItemPicker() {
        guard let opening = itemOpening else { return }
        forgetItemPicker()
        guard !opening.isTyped, let before = host?.storage.string else { return }
        DispatchQueue.main.async { [weak self] in
            guard let self, host?.storage.string == before, itemOpening == nil else { return }
            takeBack(opening)
        }
    }

    func forgetItemPicker() {
        itemOpening = nil
        itemPicker = nil
        updateCaretMenu()
    }

    private func takeBack(_ opening: ItemPicker.Opening) {
        guard let host, let restored = Self.restored(opening, in: host.storage.string as NSString) else { return }
        let length = (restored as NSString).length
        var selection = host.selection
        if selection.location >= NSMaxRange(opening.range) {
            selection.location += length - opening.range.length
        } else if selection.location > opening.range.location {
            // Where it was in the words, without the brackets before them.
            let offset = min(max(0, selection.location - opening.range.location - 2), length)
            selection = NSRange(location: opening.range.location + offset, length: 0)
        }
        run { _ in EditorEdit(range: opening.range, replacement: restored, selection: selection) }
    }

    /// What goes back in place of brackets a command wrote: the words they were for, or what was
    /// typed after them. Nil when the brackets were typed, or are gone.
    private static func restored(_ opening: ItemPicker.Opening, in text: NSString) -> String? {
        guard !opening.isTyped, NSMaxRange(opening.range) <= text.length else { return nil }
        let written = text.substring(with: opening.range)
        guard written.hasPrefix("[[") else { return nil }
        return opening.words ?? String(written.dropFirst(2))
    }
}
