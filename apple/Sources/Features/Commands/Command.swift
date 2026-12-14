import DesignKit
import SwiftUI

/// A keyboard shortcut as the menu bar, the palette and the shortcuts page
/// all show it. The text ("⌘⇧K") comes from the keys, so a shortcut someone
/// records reads exactly like a built-in one.
public struct CommandShortcut: Sendable, Equatable {
    public let key: KeyEquivalent
    public let modifiers: EventModifiers

    public init(_ key: KeyEquivalent, _ modifiers: EventModifiers = .command) {
        self.key = key
        self.modifiers = modifiers
    }

    public static func == (lhs: Self, rhs: Self) -> Bool { lhs.encoded == rhs.encoded }

    /// Modifiers in the app's order (⌘ first, as the menus here have always
    /// shown them), then the key.
    public var display: String {
        Self.modifierNames.filter { modifiers.contains($0.flag) }.map(\.symbol).joined() + keyName
    }

    private var keyName: String {
        switch key.character {
        case KeyEquivalent.delete.character: "⌫"
        case KeyEquivalent.return.character: "↩"
        case KeyEquivalent.tab.character: "⇥"
        case KeyEquivalent.space.character: "Space"
        case KeyEquivalent.upArrow.character: "↑"
        case KeyEquivalent.downArrow.character: "↓"
        case KeyEquivalent.leftArrow.character: "←"
        case KeyEquivalent.rightArrow.character: "→"
        default: String(key.character).uppercased()
        }
    }

    /// "cmd+shift+k": how a custom shortcut is saved.
    public var encoded: String {
        let names = Self.modifierNames.filter { modifiers.contains($0.flag) }.map(\.name)
        return (names + [String(key.character)]).joined(separator: "+")
    }

    public init?(encoded: String) {
        var rest = Substring(encoded)
        var modifiers: EventModifiers = []
        while let modifier = Self.modifierNames.first(where: { rest.hasPrefix($0.name + "+") }) {
            modifiers.insert(modifier.flag)
            rest = rest.dropFirst(modifier.name.count + 1)
        }
        guard rest.count == 1, let character = rest.first else { return nil }
        self.init(KeyEquivalent(character), modifiers)
    }

    private static let modifierNames: [(flag: EventModifiers, name: String, symbol: String)] = [
        (.command, "cmd", "⌘"), (.shift, "shift", "⇧"), (.option, "opt", "⌥"), (.control, "ctrl", "⌃"),
    ]
}

/// The groups commands fall into: menu bar menus, palette sections and the
/// shortcuts page's headings, in this order.
public enum CommandCategory: String, CaseIterable, Sendable {
    case item = "Item"
    case navigate = "Go"
    case review = "Review"
    case notes = "Notes"
    case view = "View"
    case app = "App"
}

/// One action, defined once: the menu bar, the command palette and the
/// shortcuts page are all built from `AppCommands.all`.
public struct Command: Identifiable {
    public let id: String
    public let title: String
    public let shortcut: CommandShortcut?
    public let group: CommandCategory
    public let icon: TablerIcon?
    /// False for commands whose menu items live elsewhere (the editor's own
    /// Format items), so the menu bar does not list them twice.
    public let showsInMenu: Bool
    public let isAvailable: @MainActor (AppModel) -> Bool
    public let run: @MainActor (AppModel) -> Void

    public init(
        id: String, title: String, shortcut: CommandShortcut? = nil, group: CommandCategory, icon: TablerIcon? = nil,
        showsInMenu: Bool = true,
        isAvailable: @escaping @MainActor (AppModel) -> Bool = { _ in true },
        run: @escaping @MainActor (AppModel) -> Void
    ) {
        self.id = id
        self.title = title
        self.shortcut = shortcut
        self.group = group
        self.icon = icon
        self.showsInMenu = showsInMenu
        self.isAvailable = isAvailable
        self.run = run
    }
}
