import Foundation

/// Something to do right after the editor appears: focus it, select, type,
/// run a command. For screenshots and tests of interactions that need a caret.
struct EditorScript: Equatable {
    enum Command: Equatable {
        case makeFlashcard, bold, link, toggleTask
        /// Picks the slash menu's current row.
        case pickSlash
    }

    var selection: NSRange?
    /// Typed one character at a time at the selection.
    var typed: String?
    var command: Command?
}

extension EditorEngine {
    func run(_ script: EditorScript) {
        if let selection = script.selection { select(selection) }
        for character in script.typed ?? "" { type(String(character)) }
        switch script.command {
        case .makeFlashcard: makeFlashcard()
        case .bold: toggleInline("**")
        case .link: insertLink()
        case .toggleTask: toggleList(.task)
        case .pickSlash: _ = handleSlashKey(.pick)
        case nil: break
        }
    }
}
