#if os(iOS)
    import UIKit

    /// Shortcuts from a hardware keyboard, and the slash menu's arrows and
    /// Escape while it is open.
    extension NoteTextView {
        override var keyCommands: [UIKeyCommand]? {
            var commands = [
                UIKeyCommand(action: #selector(boldCommand), input: "b", modifierFlags: .command),
                UIKeyCommand(action: #selector(italicCommand), input: "i", modifierFlags: .command),
                UIKeyCommand(action: #selector(codeCommand), input: "e", modifierFlags: .command),
                UIKeyCommand(action: #selector(formulaCommand), input: "e", modifierFlags: [.command, .shift]),
                UIKeyCommand(action: #selector(linkCommand), input: "k", modifierFlags: .command),
                UIKeyCommand(action: #selector(cardCommand), input: "k", modifierFlags: [.command, .shift]),
                UIKeyCommand(action: #selector(outdentCommand), input: "\t", modifierFlags: .shift),
            ]
            if engine.slashMenu != nil {
                commands += [
                    UIKeyCommand(action: #selector(slashUp), input: UIKeyCommand.inputUpArrow, modifierFlags: []),
                    UIKeyCommand(action: #selector(slashDown), input: UIKeyCommand.inputDownArrow, modifierFlags: []),
                    UIKeyCommand(action: #selector(slashDismiss), input: UIKeyCommand.inputEscape, modifierFlags: []),
                ]
            }
            if engine.math.open != nil {
                commands.append(
                    UIKeyCommand(
                        action: #selector(closeFormula), input: UIKeyCommand.inputEscape, modifierFlags: []))
            }
            for command in commands { command.wantsPriorityOverSystemBehavior = true }
            return commands
        }

        @objc func boldCommand() { engine.toggleInline("**") }
        @objc func italicCommand() { engine.toggleInline("*") }
        @objc func codeCommand() { engine.toggleInline("`") }
        @objc func formulaCommand() { engine.toggleFormula() }
        @objc func closeFormula() { _ = engine.handleMathEscape() }
        @objc func linkCommand() { engine.insertLink() }
        @objc func cardCommand() { engine.makeFlashcard() }
        @objc func outdentCommand() { _ = engine.handleTab(backward: true) }
        @objc func slashUp() { _ = engine.handleSlashKey(.up) }
        @objc func slashDown() { _ = engine.handleSlashKey(.down) }
        @objc func slashDismiss() { _ = engine.handleSlashKey(.dismiss) }
    }
#endif
