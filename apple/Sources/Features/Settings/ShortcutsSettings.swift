import DesignKit
import ReadingCore
import SwiftUI

/// Every command and its shortcut, grouped and searchable. Built from the
/// same list as the menu bar and the palette, so it is never out of date.
public struct ShortcutsSettings: View {
    @State private var query = ""

    public init() {}

    /// Keys that work inside a screen rather than as commands.
    private static let fixedGroups: [(title: String, rows: [(String, String)])] = [
        (
            "In a review",
            [
                ("Flip the card", "Space"), ("Again", "1"), ("Hard", "2"), ("Good", "3"), ("Easy", "4"),
                ("Skip", "S"), ("Leave review", "Esc"),
            ]
        ),
        (
            "In the command palette",
            [
                ("Show commands", ">"), ("Search notes and cards", "/"), ("Open the link", "⌘↩"), ("Close", "Esc"),
            ]
        ),
    ]

    private var groups: [(title: String, rows: [(String, String?)])] {
        let commandGroups = CommandCategory.allCases.map { category in
            (category.rawValue, AppCommands.commands(in: category).map { ($0.title, $0.shortcut?.display) })
        }
        let fixed = Self.fixedGroups.map { ($0.title, $0.rows.map { ($0.0, Optional($0.1)) }) }
        let needle = query.trimmingCharacters(in: .whitespaces)
        return (commandGroups + fixed).compactMap { title, rows in
            let shown = needle.isEmpty ? rows : rows.filter { Fuzzy.match(needle, in: $0.0) != nil }
            return shown.isEmpty ? nil : (title: title, rows: shown)
        }
    }

    public var body: some View {
        VStack(spacing: 16) {
            SearchField(text: $query, placeholder: "Search shortcuts")
                // On the rows' edges rather than the sections'.
                .padding(.horizontal, 12)
            FadingScroll {
                VStack(spacing: 20) {
                    let shown = groups
                    if shown.isEmpty {
                        Text("No shortcuts match")
                            .textStyle(.small)
                            .foregroundStyle(Theme.mutedForeground)
                            .padding(.top, 24)
                    }
                    ForEach(shown, id: \.title) { group in
                        SettingsSection(group.title) {
                            ForEach(group.rows, id: \.0) { row in
                                ShortcutRow(title: row.0, shortcut: row.1)
                            }
                        }
                    }
                }
                .padding(.bottom, 4)
            }
        }
        .padding(20)
    }
}
