#if os(macOS)
    import AppKit
    import DesignKit
    import ReadingCore
    import SwiftUI

    /// Every command and its keys, grouped as the menus are. Click a command
    /// to give it new keys; search by name or by keys ("⌘⇧S", "cmd shift s")
    /// from the title bar. Built from the same list as the menu bar and the
    /// palette, so it is never out of date.
    public struct ShortcutsSettings: View {
        let model: AppModel
        @State private var query = ""
        @State private var recording: String?
        @State private var message: String?
        @State private var keyMonitor: Any?
        /// The keyboard is on the list itself, not its search field.
        @FocusState private var listFocused: Bool
        /// The row the keyboard is on (Return records its keys), and asks for the search field's focus.
        @State private var cursor: String?
        @State private var searchFocus = 0

        public init(model: AppModel) { self.model = model }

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
                "In lists",
                [
                    ("Next row", "↓ or ⌃N"), ("Previous row", "↑ or ⌃P"), ("First row", "⌘↑ or Home"),
                    ("Last row", "⌘↓ or End"), ("Open", "↩"), ("Search", "/"), ("Back to the sidebar", "Esc"),
                ]
            ),
            (
                "In the command palette",
                [
                    ("Show commands", ">"), ("Search notes and cards", "/"), ("Open the link", "⌘↩"),
                    ("Close", "Esc"),
                ]
            ),
        ]

        private var search: ShortcutSearch { ShortcutSearch(query) }

        public var body: some View {
            ScrollViewReader { proxy in
                VStack(spacing: 12) {
                    SearchField(text: $query, placeholder: "Search by name or keys", focusToken: searchFocus)
                    FadingScroll { list.padding(.bottom, 20) }
                }
                .onChange(of: cursor) { _, id in
                    if let id { withAnimation(Theme.selectionMotion) { proxy.scrollTo(id) } }
                }
            }
            .padding(.horizontal, 20)
            .padding(.top, 4)
            .focusable()
            .focusEffectDisabled()
            .focused($listFocused)
            .listKeys { handle($0) }
            .onAppear { listFocused = true }
            .onChange(of: recording) { listen(recording != nil) }
            .onDisappear { listen(false) }
        }

        private var list: some View {
            VStack(spacing: 20) {
                let groups = commandGroups
                let fixed = Self.fixedGroups.compactMap { group in
                    let rows = group.rows.filter { search.matches(title: $0.0, keys: $0.1) }
                    return rows.isEmpty ? nil : (title: group.title, rows: rows)
                }
                if groups.isEmpty, fixed.isEmpty {
                    EmptyState(title: "No shortcuts match", description: "Search by name, or by keys like ⌘⇧S.")
                        .padding(.top, 24)
                }
                ForEach(groups, id: \.title) { group in
                    SettingsSection(group.title) {
                        ForEach(group.commands) { row($0) }
                    }
                }
                ForEach(fixed, id: \.title) { group in
                    SettingsSection(group.title) {
                        ForEach(group.rows, id: \.0) { ShortcutRow(title: $0.0, shortcut: $0.1) }
                    }
                }
            }
        }

        private var commandGroups: [(title: String, commands: [Command])] {
            CommandCategory.allCases.compactMap { category in
                let commands = AppCommands.commands(in: category).filter { command in
                    search.matches(title: command.title, keys: model.shortcuts.shortcut(for: command)?.display)
                }
                return commands.isEmpty ? nil : (category.rawValue, commands)
            }
        }

        private func row(_ command: Command) -> some View {
            let store = model.shortcuts
            // The editor binds its own formatting keys, so those are shown, not changed.
            let editable = command.group != .notes
            return ShortcutEditorRow(
                icon: command.icon, title: command.title, keys: store.shortcut(for: command)?.display,
                isEditable: editable, isRecording: recording == command.id, isCurrent: cursor == command.id,
                resetTo: store.isCustom(command) ? (command.shortcut?.display ?? "") : nil,
                message: recording == command.id ? message : nil,
                onRecord: {
                    message = nil
                    recording = recording == command.id ? nil : command.id
                },
                onReset: { store.reset(command) }
            )
            .id(command.id)
        }

        // MARK: Keyboard

        /// The rows whose keys can be changed, in the order shown.
        private var editableIds: [String] {
            commandGroups.flatMap { $0.commands.filter { $0.group != .notes }.map(\.id) }
        }

        /// Keys typed in the search field reach here too: moves and Return go
        /// through the rows, / is typed, Escape clears the search.
        private func handle(_ key: ListKey) -> Bool {
            switch key {
            case .search:
                guard listFocused else { return false }
                searchFocus += 1
                return true
            case .fold, .unfold:
                return false
            case .back:
                guard !listFocused, !query.isEmpty else { return false }
                query = ""
                listFocused = true
                return true
            case .open:
                let ids = editableIds
                guard let id = cursor.flatMap({ ids.contains($0) ? $0 : nil }) ?? (listFocused ? nil : ids.first)
                else { return false }
                cursor = id
                message = nil
                recording = id
                return true
            case .previous, .next, .first, .last:
                if let id = ListKey.step(key, in: editableIds, from: cursor) { cursor = id }
                return true
            }
        }

        // MARK: Recording

        private func listen(_ on: Bool) {
            if let keyMonitor { NSEvent.removeMonitor(keyMonitor) }
            keyMonitor = nil
            guard on else { return }
            keyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
                record(event) ? nil : event
            }
        }

        /// Whether the key press was taken for the recording row.
        private func record(_ event: NSEvent) -> Bool {
            guard let id = recording, let command = AppCommands.all.first(where: { $0.id == id }) else { return false }
            switch ShortcutRecorder.outcome(of: event) {
            case .cancel:
                recording = nil
            case .clear:
                model.shortcuts.set(nil, for: command)
                recording = nil
            case .needsModifier:
                message = "Use ⌘, ⌥ or ⌃ with a key"
            case .set(let shortcut):
                if let owner = model.shortcuts.owner(of: shortcut, except: command.id) {
                    message = "\(shortcut.display) is already used by \(owner.title)"
                } else {
                    model.shortcuts.set(shortcut, for: command)
                    recording = nil
                }
            }
            return true
        }
    }
#endif
