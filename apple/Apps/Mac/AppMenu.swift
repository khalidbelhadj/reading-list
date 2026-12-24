import Features
import SwiftUI

/// The menu bar, built from the one command list.
struct AppMenu: Commands {
    let main: AppModel
    let windows: AppWindows
    /// The window in use; with none open, the main window's.
    private var model: AppModel { windows.front ?? main }

    var body: some Commands {
        CommandGroup(replacing: .newItem) { button(for: "new-item") }
        CommandGroup(after: .appInfo) { button(for: "check-for-updates") }
        CommandGroup(replacing: .appSettings) { button(for: "settings") }
        // ⌘P goes to the palette (see MacShell), so Print gives it up.
        CommandGroup(replacing: .printItem) {}
        CommandGroup(replacing: .sidebar) { button(for: "toggle-sidebar") }
        CommandGroup(replacing: .help) { button(for: "shortcuts") }
        CommandMenu("Item") {
            ForEach(menuCommands(in: .item).filter { $0.id != "new-item" }) { button($0) }
        }
        CommandMenu("Go") {
            ForEach(menuCommands(in: .navigate)) { button($0) }
        }
        CommandMenu("Review") {
            ForEach(menuCommands(in: .review)) { button($0) }
        }
    }

    private func menuCommands(in group: CommandCategory) -> [Command] {
        AppCommands.commands(in: group).filter(\.showsInMenu)
    }

    private func button(for id: String) -> some View {
        ForEach(AppCommands.all.filter { $0.id == id }) { button($0) }
    }

    private func button(_ command: Command) -> some View {
        Button(command.title) { command.run(model) }
            .keyboardShortcut(
                model.shortcuts.shortcut(for: command).map { KeyboardShortcut($0.key, modifiers: $0.modifiers) }
            )
            .disabled(!command.isAvailable(model))
    }
}
