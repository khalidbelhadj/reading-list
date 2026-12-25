import SwiftUI

#if os(macOS)
    import AppKit

    /// Menu bar items for the editor. They go through the responder chain to
    /// the focused editor, so they are enabled only while one has focus.
    public struct NoteEditorCommands: Commands {
        public init() {}

        public var body: some Commands {
            CommandGroup(after: .textFormatting) {
                Divider()
                item("Bold", "toggleBold:", "b", [.command])
                item("Italic", "toggleItalic:", "i", [.command])
                item("Code", "toggleInlineCode:", "e", [.command])
                Divider()
                item("Link to item", "linkToItem:", nil, [])
                item("Web link", "insertMarkdownLink:", "k", [.command, .option])
                Divider()
                item("Formula", "toggleFormula:", "e", [.command, .shift])
                item("Equation", "insertEquation:", nil, [])
                Divider()
                item("Bulleted list", "toggleBulletList:", nil, [])
                item("Task list", "toggleTaskList:", nil, [])
                Divider()
                item("Make flashcard", "makeFlashcard:", "k", [.command, .shift])
                item("Unwrap card", "unwrapFlashcard:", nil, [])
                item("Delete card", "deleteFlashcard:", nil, [])
            }
        }

        @ViewBuilder
        private func item(_ title: String, _ selector: String, _ key: Character?, _ modifiers: EventModifiers)
            -> some View
        {
            if let key {
                Button(title) { NSApp.sendAction(Selector(selector), to: nil, from: nil) }
                    .keyboardShortcut(KeyEquivalent(key), modifiers: modifiers)
            } else {
                Button(title) { NSApp.sendAction(Selector(selector), to: nil, from: nil) }
            }
        }
    }
#endif
