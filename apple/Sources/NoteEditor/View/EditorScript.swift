import Foundation

/// Something to do right after the editor appears: focus it, select, run a
/// command. For screenshots and tests of interactions that need a caret.
struct EditorScript: Equatable {
    enum Command: Equatable {
        case makeFlashcard, bold, link, toggleTask
    }

    var selection: NSRange?
    var command: Command?
}

extension EditorEngine {
    func run(_ script: EditorScript) {
        if let selection = script.selection { select(selection) }
        switch script.command {
        case .makeFlashcard: makeFlashcard()
        case .bold: toggleInline("**")
        case .link: insertLink()
        case .toggleTask: toggleList(.task)
        case nil: break
        }
    }
}
