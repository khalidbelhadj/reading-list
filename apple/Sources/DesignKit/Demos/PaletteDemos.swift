import SwiftUI

private let itemRows: [PaletteRow] = [
    PaletteRow(
        id: "1", title: "Two Ways To Do Dynamic Dispatch", matches: [0..<3], icon: .brandYoutube,
        detail: "youtube.com"),
    PaletteRow(
        id: "2", title: "Linux Container Primitives: cgroups, namespaces", matches: [], icon: .fileText,
        detail: "youtube.com"),
    PaletteRow(id: "3", title: "A systematic review of fuzzing", matches: [], icon: .fileText, detail: "arxiv.org"),
]

private let commandRows: [PaletteRow] = [
    PaletteRow(id: "a", title: "New item", matches: [0..<3], icon: .circlePlus, shortcut: "⌘N"),
    PaletteRow(id: "b", title: "Start review", matches: [], icon: .cards, shortcut: "⌘R"),
    PaletteRow(id: "c", title: "Toggle sidebar", matches: [], icon: .layoutSidebar, shortcut: "⌘⌥S"),
    PaletteRow(id: "d", title: "Make card from selection", matches: [], icon: .cards, shortcut: "⌘⇧K"),
    PaletteRow(id: "e", title: "Delete item", matches: [], icon: .trash),
]

private let searchRows: [PaletteRow] = [
    PaletteRow(
        id: "s1", title: "Two Ways To Do Dynamic Dispatch", icon: .brandYoutube,
        snippet: "a vtable pointer, the C++ way, against a fat pointer", snippetMatches: [2..<8]),
    PaletteRow(
        id: "s2", title: "How AWS's Firecracker virtual machines work", icon: .brandYoutube,
        snippet: "The vtable of the device model is rebuilt on restore", snippetMatches: [4..<10]),
]

private let slashRows: [PaletteRow] = [
    PaletteRow(id: "h1", title: "Heading 1", matches: [0..<1], icon: .h1),
    PaletteRow(id: "h2", title: "Heading 2", matches: [0..<1], icon: .h2),
    PaletteRow(id: "h3", title: "Heading 3", matches: [0..<1], icon: .h3),
    PaletteRow(id: "card", title: "Flashcard", icon: .cards, shortcut: "⌘⇧K"),
    PaletteRow(id: "bold", title: "Bold", icon: .bold, shortcut: "⌘B"),
]

private struct SuggestionMenuDemo: View {
    @State private var selection = 0

    var body: some View {
        SuggestionMenu(rows: slashRows, selection: selection, onHover: { selection = $0 }, onPick: { selection = $0 })
            .onBackdrop(padding: 24)
    }
}

private struct PaletteDemo: View {
    let mode: PaletteMode
    @State var query: String
    let sections: [PaletteSection]
    @State private var selection = 0

    var body: some View {
        PalettePanel(
            query: $query, mode: mode, sections: sections, selection: $selection, onPick: { _ in }, onDismiss: {}
        )
        .onBackdrop(padding: 24)
    }
}

private struct ShortcutsDemo: View {
    @State private var query = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            SearchField(text: $query, placeholder: "Search shortcuts")
            SettingsSection("Items") {
                ShortcutRow(title: "New item", shortcut: "⌘N")
                ShortcutRow(title: "Delete item", shortcut: "⌘⌫")
                ShortcutRow(title: "Make card from selection", shortcut: "⌘⇧K")
            }
            SettingsSection("Review") {
                ShortcutRow(title: "Flip card", shortcut: "Space")
                ShortcutRow(title: "Rate Again", shortcut: "1")
                ShortcutRow(title: "Open notes beside the card", shortcut: nil)
            }
        }
        .frame(maxWidth: 448)
    }
}

private struct SettingsRowsDemo: View {
    @State private var sounds = true
    @State private var showRead = false
    @State private var theme = "system"
    @State private var group: String? = "day"

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            SettingsSection("General") {
                SettingsRow("Appearance") {
                    SegmentedControl(
                        selection: $theme,
                        options: [
                            SegmentedOption(value: "system", label: "System"),
                            SegmentedOption(value: "light", label: "Light"),
                            SegmentedOption(value: "dark", label: "Dark"),
                        ])
                }
                SettingsRow("Sounds", hint: "Soft taps for starring and reviewing") { KitSwitch(isOn: $sounds) }
                SettingsRow("Show read items") { KitSwitch(isOn: $showRead) }
                SettingsRow("Group by") {
                    Select(
                        selection: $group,
                        items: [SelectItem(value: "day", label: "Date"), SelectItem(value: "none", label: "Nothing")]
                    )
                    .frame(width: 140)
                }
            }
            SettingsSection("Account", footer: "Signing out removes the local copy from this device.") {
                SettingsRow("khalid@example.com") {
                    Button("Sign out") {}.buttonStyle(.kit(.secondary, .sm))
                }
            }
        }
        .frame(maxWidth: 448)
    }
}

extension Demo {
    static let palette: [Demo] = [
        Demo(
            "Palette",
            description:
                "Go to item: fuzzy title and domain with the matched characters in the accent. Arrows move, Return picks."
        ) {
            PaletteDemo(
                mode: .items, query: "two",
                sections: [PaletteSection(id: "r", title: "Recent", rows: itemRows)])
        },
        Demo("Palette commands", description: "The > prefix: every command with its shortcut at the right.") {
            PaletteDemo(
                mode: .commands, query: "new",
                sections: [PaletteSection(id: "c", title: "Commands", rows: commandRows)])
        },
        Demo(
            "Palette search", description: "The / prefix: matches in notes and cards, with a snippet beneath the title."
        ) {
            PaletteDemo(
                mode: .search, query: "vtable",
                sections: [PaletteSection(id: "s", title: "In notes", rows: searchRows)])
        },
        Demo(
            "Suggestion menu",
            description:
                "The notes' / menu: palette rows under the caret, no field of its own. Typing filters, arrows move, Return picks."
        ) {
            SuggestionMenuDemo()
        },
        Demo("Shortcuts", description: "The Shortcuts tab: every command and its shortcut as key caps, grouped.") {
            ShortcutsDemo()
        },
        Demo(
            "Settings rows",
            description:
                "Settings sections: rows on a quiet card with hairlines. The same in a macOS Settings tab and an iPhone sheet."
        ) {
            SettingsRowsDemo()
        },
    ]
}
