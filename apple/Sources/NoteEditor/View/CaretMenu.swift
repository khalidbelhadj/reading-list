import DesignKit
import Foundation

/// The keys a menu at the caret takes while it is open.
enum MenuKey {
    case up, down, pick, dismiss
}

/// The menu under the caret, whichever is open: the `/` commands or the items to link to. The text
/// view draws it and forwards its keys.
struct CaretMenu: Equatable {
    /// The character it hangs under.
    var location: Int
    var rows: [PaletteRow]
    var selected: Int
    /// Items have longer titles than commands.
    var isWide = false
}

extension EditorEngine {
    /// Shows the open menu as it is now, or takes it away.
    func updateCaretMenu() {
        var menu: CaretMenu?
        if let itemPicker, let itemOpening {
            menu = CaretMenu(
                location: itemOpening.range.location, rows: itemPicker.rows, selected: itemPicker.selected,
                isWide: true)
        } else if let slashMenu {
            menu = CaretMenu(
                location: slashMenu.range.location, rows: slashMenu.items.map(Self.row), selected: slashMenu.selected)
        }
        guard menu != caretMenu else { return }
        caretMenu = menu
        onCaretMenuChange(menu)
    }

    /// True when the menu took the key.
    func handleMenuKey(_ key: MenuKey) -> Bool {
        guard let menu = caretMenu else { return false }
        switch key {
        case .up, .down:
            let count = menu.rows.count
            selectMenuRow((menu.selected + (key == .down ? 1 : -1) + count) % count)
        case .pick: pickMenuRow(menu.selected)
        case .dismiss: if itemPicker != nil { dismissItemPicker() } else { closeSlashMenu() }
        }
        return true
    }

    /// The row under the pointer.
    func selectMenuRow(_ index: Int) {
        guard caretMenu?.rows.indices.contains(index) == true else { return }
        if itemPicker != nil { itemPicker?.selected = index } else { slashMenu?.selected = index }
        updateCaretMenu()
    }

    func pickMenuRow(_ index: Int) {
        if itemPicker != nil { pickItem(index) } else { pickSlashItem(index) }
    }

    private static func row(_ match: SlashMatch) -> PaletteRow {
        #if os(macOS)
            let shortcut = match.command.shortcut
        #else
            // No key caps on a touch keyboard.
            let shortcut: String? = nil
        #endif
        return PaletteRow(
            id: match.command.title, title: match.command.title, matches: match.matches, icon: match.command.icon,
            detail: match.keyword, shortcut: shortcut)
    }
}
