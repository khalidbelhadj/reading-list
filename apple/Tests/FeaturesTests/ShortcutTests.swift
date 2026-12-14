import SwiftUI
import Testing

@testable import Features

@MainActor
struct ShortcutTests {
    @Test func displaysInTheAppsOrder() {
        #expect(CommandShortcut("s", [.command, .shift]).display == "⌘⇧S")
        #expect(CommandShortcut("s", [.command, .option]).display == "⌘⌥S")
        #expect(CommandShortcut(.delete, .command).display == "⌘⌫")
    }

    @Test func roundTripsThroughItsSavedForm() {
        let shortcuts = [
            CommandShortcut("k", [.command, .shift]), CommandShortcut("+", .command),
            CommandShortcut(.delete, [.control, .option]),
        ]
        for shortcut in shortcuts {
            #expect(CommandShortcut(encoded: shortcut.encoded) == shortcut)
        }
        #expect(CommandShortcut(encoded: "cmd+") == nil)
    }

    @Test func storeKeepsOnlyChanges() throws {
        let defaults = try #require(UserDefaults(suiteName: "ShortcutTests"))
        defaults.removePersistentDomain(forName: "ShortcutTests")
        let store = ShortcutStore(defaults: defaults)
        let star = try #require(AppCommands.all.first { $0.id == "toggle-star" })
        store.set(CommandShortcut("j", .command), for: star)
        #expect(store.shortcut(for: star)?.display == "⌘J")
        #expect(ShortcutStore(defaults: defaults).isCustom(star))
        store.set(star.shortcut, for: star)
        #expect(!store.isCustom(star))
        store.set(nil, for: star)
        #expect(store.shortcut(for: star) == nil)
    }

    @Test func searchesByNameOrKeys() {
        #expect(ShortcutSearch("star").matches(title: "Star or unstar", keys: "⌘⇧S"))
        #expect(ShortcutSearch("cmd shift s").matches(title: "Star or unstar", keys: "⌘⇧S"))
        #expect(ShortcutSearch("⌘⇧s").matches(title: "Star or unstar", keys: "⌘⇧S"))
        #expect(!ShortcutSearch("cmd shift s").matches(title: "Copy link", keys: "⌘⇧C"))
    }
}
