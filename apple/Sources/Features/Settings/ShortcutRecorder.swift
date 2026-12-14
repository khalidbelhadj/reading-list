#if os(macOS)
    import AppKit
    import SwiftUI

    /// Turns the next key press into a shortcut while a row is recording.
    /// Esc cancels, Backspace on its own clears, anything else needs ⌘, ⌥ or
    /// ⌃ (a bare letter would steal typing in the notes).
    @MainActor
    enum ShortcutRecorder {
        enum Outcome {
            case set(CommandShortcut)
            case clear
            case cancel
            /// A key without ⌘, ⌥ or ⌃: keep listening.
            case needsModifier
        }

        static func outcome(of event: NSEvent) -> Outcome {
            let flags = event.modifierFlags.intersection(.deviceIndependentFlagsMask)
            var modifiers: EventModifiers = []
            if flags.contains(.command) { modifiers.insert(.command) }
            if flags.contains(.shift) { modifiers.insert(.shift) }
            if flags.contains(.option) { modifiers.insert(.option) }
            if flags.contains(.control) { modifiers.insert(.control) }
            let escape: UInt16 = 53
            let backspace: UInt16 = 51
            if event.keyCode == escape { return .cancel }
            if event.keyCode == backspace, modifiers.isEmpty { return .clear }
            guard !modifiers.isDisjoint(with: [.command, .option, .control]), let key = key(of: event) else {
                return .needsModifier
            }
            return .set(CommandShortcut(key, modifiers))
        }

        /// The key itself, unshifted: ⌘⇧[ is "[" with Shift, as menus spell it.
        private static func key(of event: NSEvent) -> KeyEquivalent? {
            switch event.keyCode {
            case 51: return .delete
            case 36: return .return
            case 48: return .tab
            case 49: return .space
            case 126: return .upArrow
            case 125: return .downArrow
            case 123: return .leftArrow
            case 124: return .rightArrow
            default:
                guard let character = event.characters(byApplyingModifiers: [])?.lowercased().first,
                    !character.isWhitespace
                else { return nil }
                return KeyEquivalent(character)
            }
        }
    }
#endif
