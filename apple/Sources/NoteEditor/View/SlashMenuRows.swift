import DesignKit

/// The slash menu's matches as palette rows, for both platforms' menus.
enum SlashMenuRows {
    static func row(_ match: SlashMatch) -> PaletteRow {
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
