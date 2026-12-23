import DesignKit
import SwiftUI

#if os(macOS)
    import AppKit
    import NoteEditor

    extension AppCommands {
        /// The editor's own commands, so the palette and the shortcuts page
        /// list them. The Format menu has them already (`showsInMenu` is off).
        static let notes: [Command] = [
            editor(
                "make-card", "Make flashcard from selection", "makeFlashcard:",
                .init("k", [.command, .shift]), .cards),
            editor("bold", "Bold", "toggleBold:", .init("b"), .bold),
            editor("italic", "Italic", "toggleItalic:", .init("i"), .italic),
            editor("code", "Code", "toggleInlineCode:", .init("e"), .code),
            editor("link", "Link", "insertMarkdownLink:", .init("k", [.command, .option]), .link),
            editor("formula", "Formula", "toggleFormula:", .init("e", [.command, .shift]), .mathFunction),
            editor("equation", "Equation", "insertEquation:", nil, .sum),
            editor("bulleted-list", "Bulleted list", "toggleBulletList:", nil, .list),
            editor("task-list", "Task list", "toggleTaskList:", nil, .listCheck),
        ]

        private static func editor(
            _ id: String, _ title: String, _ selector: String, _ shortcut: CommandShortcut?, _ icon: TablerIcon
        ) -> Command {
            Command(
                id: id, title: title, shortcut: shortcut, group: .notes, icon: icon, showsInMenu: false,
                isAvailable: { model in
                    if case .item = model.destination { return true }
                    return false
                },
                run: { _ in
                    NoteEditorFocus.focus(in: NSApp.keyWindow)
                    NSApp.sendAction(Selector(selector), to: nil, from: nil)
                })
        }
    }
#else
    extension AppCommands {
        static let notes: [Command] = []
    }
#endif
