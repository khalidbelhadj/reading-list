import Foundation

/// Something to do right after the editor appears: focus it, select, type,
/// run a command. For screenshots and tests of interactions that need a caret.
struct EditorScript: Equatable {
    enum Command: Equatable {
        case makeFlashcard, bold, link, toggleTask
        /// Picks the open menu's current row.
        case pickRow
        case linkToItem
        /// Backspace, which selects a formula or a link before it deletes one.
        case selectBefore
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
        case .pickRow: _ = handleMenuKey(.pick)
        case .linkToItem: linkToItem()
        case .selectBefore: _ = handleBackspace()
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
