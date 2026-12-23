import DesignKit
import Foundation

/// The keys the slash menu takes while it is open.
enum SlashKey {
    case up, down, pick, dismiss
}

/// The `/` menu: typing a slash at the start of a line or after a space
/// opens it, the letters after the slash filter it, and picking runs the
/// command in place of the `/query`. The text view only draws it and
/// forwards its keys.
extension EditorEngine {
    /// A `/` the user just typed (not one a command wrote) opens the menu.
    func noteTypedSlash(_ edit: (range: NSRange, replacementLength: Int)) {
        guard !isRunningCommand, math.open == nil, edit.replacementLength == 1, let context = context(),
            SlashCommands.canOpen(at: edit.range.location, in: context)
        else { return }
        slashAnchor = edit.range.location
    }

    /// Follows the caret: refilters as the query grows, closes when the caret
    /// leaves the `/query`. With nothing matching it hides but stays armed,
    /// so deleting a letter brings it back.
    func updateSlashMenu() {
        guard let anchor = slashAnchor, let context = context() else { return }
        // Just before the slash (mid-edit, or one step left): hidden, still armed.
        if context.selection == NSRange(location: anchor, length: 0), context.character(at: anchor) == Ch.slash {
            setSlashMenu(nil)
            return
        }
        guard let found = SlashCommands.query(anchor: anchor, in: context) else {
            closeSlashMenu()
            return
        }
        let line = context.document.lines[context.document.lineIndex(at: anchor)]
        let items = SlashCommands.matches(found.query, inCard: line.inCard)
        guard !items.isEmpty else {
            setSlashMenu(nil)
            return
        }
        let selected = slashMenu?.query == found.query ? min(slashMenu?.selected ?? 0, items.count - 1) : 0
        setSlashMenu(SlashMenu(range: found.range, query: found.query, items: items, selected: selected))
    }

    func closeSlashMenu() {
        slashAnchor = nil
        setSlashMenu(nil)
    }

    private func setSlashMenu(_ menu: SlashMenu?) {
        guard menu != slashMenu else { return }
        slashMenu = menu
        onSlashMenuChange(menu)
    }

    /// True when the menu took the key.
    func handleSlashKey(_ key: SlashKey) -> Bool {
        guard let menu = slashMenu else { return false }
        switch key {
        case .up, .down:
            let count = menu.items.count
            selectSlashItem((menu.selected + (key == .down ? 1 : -1) + count) % count)
        case .pick: pickSlashItem(menu.selected)
        case .dismiss: closeSlashMenu()
        }
        return true
    }

    /// The row under the pointer.
    func selectSlashItem(_ index: Int) {
        guard var menu = slashMenu, menu.items.indices.contains(index) else { return }
        menu.selected = index
        setSlashMenu(menu)
    }

    func pickSlashItem(_ index: Int) {
        guard let menu = slashMenu, menu.items.indices.contains(index) else { return }
        let command = menu.items[index].command
        closeSlashMenu()
        run { SlashCommands.apply(command, replacing: menu.range, in: $0) }
        if command == .flashcard { Haptics.cardMade() }
    }

    /// Types text as a person would, one change per call, so the slash menu
    /// opens for scripted screenshots.
    func type(_ text: String) {
        guard let host else { return }
        let selection = host.selection
        let length = (text as NSString).length
        willChange(range: selection, replacement: text)
        host.replaceText(selection, with: text)
        host.selection = NSRange(location: selection.location + length, length: 0)
    }
}
