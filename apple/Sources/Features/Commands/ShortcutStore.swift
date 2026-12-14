import Foundation
import SwiftUI

/// The shortcuts someone set for themselves, on top of the built-in ones.
/// Kept on this Mac only (in user defaults), since keys are a habit of a
/// keyboard rather than of an account. Only changed commands are stored; a
/// command set to nothing is stored as an empty string.
@MainActor
@Observable
public final class ShortcutStore {
    private var custom: [String: String]
    private let defaults: UserDefaults
    private static let defaultsKey = "customShortcuts"

    public init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        custom = defaults.dictionary(forKey: Self.defaultsKey) as? [String: String] ?? [:]
    }

    /// What the command answers to now: the custom keys, else the built-in ones.
    public func shortcut(for command: Command) -> CommandShortcut? {
        guard let stored = custom[command.id] else { return command.shortcut }
        return CommandShortcut(encoded: stored)
    }

    public func isCustom(_ command: Command) -> Bool { custom[command.id] != nil }

    /// Another command that already answers to these keys.
    public func owner(of shortcut: CommandShortcut, except id: String) -> Command? {
        AppCommands.all.first { $0.id != id && self.shortcut(for: $0) == shortcut }
    }

    /// Sets the command's keys; nil takes its shortcut away. Setting the
    /// built-in keys again forgets the custom entry.
    public func set(_ shortcut: CommandShortcut?, for command: Command) {
        custom[command.id] = shortcut == command.shortcut ? nil : (shortcut?.encoded ?? "")
        defaults.set(custom, forKey: Self.defaultsKey)
    }

    public func reset(_ command: Command) {
        custom[command.id] = nil
        defaults.set(custom, forKey: Self.defaultsKey)
    }
}
