import SwiftUI

/// A keyboard shortcut as the menu bar, the palette and the shortcuts page
/// all show it.
public struct CommandShortcut: Sendable {
    public let key: KeyEquivalent
    public let modifiers: EventModifiers
    /// "⌘⇧K"
    public let display: String

    public init(_ key: KeyEquivalent, _ modifiers: EventModifiers = .command, display: String) {
        self.key = key
        self.modifiers = modifiers
        self.display = display
    }
}

public enum CommandCategory: String, CaseIterable, Sendable {
    case item = "Item"
    case navigate = "Go"
    case review = "Review"
    case app = "App"
}

/// One action, defined once: the menu bar, the command palette and the
/// shortcuts page are all built from `AppCommands.all`.
public struct Command: Identifiable {
    public let id: String
    public let title: String
    public let shortcut: CommandShortcut?
    public let group: CommandCategory
    public let isAvailable: @MainActor (AppModel) -> Bool
    public let run: @MainActor (AppModel) -> Void

    public init(
        id: String, title: String, shortcut: CommandShortcut? = nil, group: CommandCategory,
        isAvailable: @escaping @MainActor (AppModel) -> Bool = { _ in true },
        run: @escaping @MainActor (AppModel) -> Void
    ) {
        self.id = id
        self.title = title
        self.shortcut = shortcut
        self.group = group
        self.isAvailable = isAvailable
        self.run = run
    }
}
