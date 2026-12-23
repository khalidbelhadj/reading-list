import Foundation

/// Something to do right after the editor appears: focus it, select, type,
/// run a command. For screenshots and tests of interactions that need a caret.
struct EditorScript: Equatable {
    enum Command: Equatable {
        case makeFlashcard, bold, link, toggleTask
        /// Picks the slash menu's current row.
        case pickSlash
        case formula, equation
        /// Opens the typeset formula that starts at the selection.
        case openFormula
    }

    var selection: NSRange?
    /// Typed one character at a time at the selection.
    var typed: String?
    var command: Command?
    /// Typed once the command has run.
    var typedAfter: String?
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
        case .formula: toggleFormula()
        case .equation: insertEquation()
        case .openFormula: openFormula(startingAt: script.selection?.location ?? 0)
        case nil: break
        }
        for character in script.typedAfter ?? "" where !handleMathTyping(String(character)) {
            type(String(character))
        }
    }
}
