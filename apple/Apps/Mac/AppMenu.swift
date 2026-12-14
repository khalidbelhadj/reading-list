import Features
import SwiftUI

/// The menu bar, built from the one command list.
struct AppMenu: Commands {
    let model: AppModel

    var body: some Commands {
        CommandGroup(replacing: .newItem) { button(for: "new-item") }
        CommandGroup(replacing: .appSettings) { button(for: "settings") }
        CommandMenu("Item") {
            ForEach(AppCommands.commands(in: .item).filter { $0.id != "new-item" }) { button($0) }
        }
        CommandMenu("Go") {
            ForEach(AppCommands.commands(in: .navigate)) { button($0) }
        }
        CommandMenu("Review") {
            ForEach(AppCommands.commands(in: .review)) { button($0) }
        }
    }

    private func button(for id: String) -> some View {
        ForEach(AppCommands.all.filter { $0.id == id }) { button($0) }
    }

    private func button(_ command: Command) -> some View {
        Button(command.title) { command.run(model) }
            .keyboardShortcut(command.shortcut.map { KeyboardShortcut($0.key, modifiers: $0.modifiers) })
            .disabled(!command.isAvailable(model))
    }
}
