import SwiftUI

#if os(macOS)
    import AppKit
#endif

/// What a key means in a list: the same keys in the sidebar, the pages'
/// lists, Settings and the palette. Up and Down, or Control-P and
/// Control-N as in every Mac text field; Home and End (or ⌘↑ and ⌘↓);
/// Return to open; Left and Right to fold and unfold a group; / to search;
/// Escape to step back out.
public enum ListKey: Equatable, Sendable {
    case previous, next, first, last, open, fold, unfold, search, back

    /// Nil for any other key, which the list leaves to whatever else handles it.
    public init?(key: KeyEquivalent, characters: String, modifiers: EventModifiers) {
        // Arrow keys arrive with the function and keypad flags set; they mean nothing here.
        let modifiers = modifiers.subtracting([.numericPad, .function, .capsLock])
        let letter = key.character.lowercased()
        switch (modifiers, key) {
        case ([], .downArrow): self = .next
        case ([], .upArrow): self = .previous
        case ([], .home), (.command, .upArrow): self = .first
        case ([], .end), (.command, .downArrow): self = .last
        case ([], .leftArrow): self = .fold
        case ([], .rightArrow): self = .unfold
        case ([], .return): self = .open
        case ([], .escape): self = .back
        default:
            // Control-N and -P: the key, or the control character the system may send instead.
            if modifiers == .control, letter == "n" || characters == "\u{0E}" {
                self = .next
            } else if modifiers == .control, letter == "p" || characters == "\u{10}" {
                self = .previous
            } else if modifiers.isEmpty || modifiers == .shift, characters == "/" {
                self = .search
            } else {
                return nil
            }
        }
    }

    /// Where a move lands in `ids`, from `current` (nil: nothing chosen yet).
    /// Nil for keys that do not move. Stops at the ends rather than wrapping.
    public static func step<ID: Equatable>(_ key: ListKey, in ids: [ID], from current: ID?) -> ID? {
        guard let first = ids.first, let last = ids.last else { return nil }
        let index = current.flatMap { ids.firstIndex(of: $0) }
        switch key {
        case .next: return index.map { ids[min($0 + 1, ids.count - 1)] } ?? first
        case .previous: return index.map { ids[max($0 - 1, 0)] } ?? last
        case .first: return first
        case .last: return last
        case .open, .fold, .unfold, .search, .back: return nil
        }
    }
}

extension View {
    /// List keys for this view and anything focused inside it. `handle`
    /// returns whether it used the key; an unused one goes on to the focused
    /// view (a search field still types "/").
    public func listKeys(_ handle: @escaping (ListKey) -> Bool) -> some View {
        modifier(ListKeysModifier(handle: handle))
    }
}

private struct ListKeysModifier: ViewModifier {
    let handle: (ListKey) -> Bool
    #if os(macOS)
        @State private var heldRepeat: Task<Void, Never>?
    #endif

    func body(content: Content) -> some View {
        content
            .onKeyPress(phases: [.down, .repeat]) { press in
                guard let key = ListKey(key: press.key, characters: press.characters, modifiers: press.modifiers)
                else { return .ignored }
                #if os(macOS)
                    if press.modifiers.contains(.control), key == .next || key == .previous {
                        return controlMove(key, phase: press.phase)
                    }
                #endif
                return handle(key) ? .handled : .ignored
            }
            #if os(macOS)
                .onDisappear { heldRepeat?.cancel() }
            #endif
    }

    #if os(macOS)
        /// Control-N and -P held down never reached the list as repeats, so they
        /// repeat here, at the system's key repeat rate, while the key is down.
        private func controlMove(_ key: ListKey, phase: KeyPress.Phases) -> KeyPress.Result {
            // Any repeat that does arrive is already covered by the loop.
            guard phase == .down else { return .handled }
            guard handle(key) else { return .ignored }
            heldRepeat?.cancel()
            guard let keyCode = NSApp.currentEvent.map({ CGKeyCode($0.keyCode) }) else { return .handled }
            heldRepeat = Task { @MainActor in
                try? await Task.sleep(for: .seconds(NSEvent.keyRepeatDelay))
                while !Task.isCancelled, Self.isHeld(keyCode) {
                    _ = handle(key)
                    try? await Task.sleep(for: .seconds(NSEvent.keyRepeatInterval))
                }
            }
            return .handled
        }

        private static func isHeld(_ keyCode: CGKeyCode) -> Bool {
            CGEventSource.keyState(.combinedSessionState, key: keyCode)
                && CGEventSource.flagsState(.combinedSessionState).contains(.maskControl)
        }
    #endif
}
