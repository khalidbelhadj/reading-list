import DesignKit
import ReadingCore
import SwiftUI

/// The command palette as a floating panel over the window: go to an item,
/// run a command, or search the notes. Everything it searches is local, so
/// results come back as you type.
public struct PaletteView: View {
    let model: AppModel
    /// The query with its mode's prefix: `>` for commands, `/` for search.
    /// The field shows the prefix as a chip and only the rest as text.
    @State private var query: String
    @State private var selection = 0
    #if os(macOS)
        @State private var keyMonitor: Any?
    #endif

    public init(model: AppModel, request: PaletteRequest) {
        self.model = model
        _query = State(initialValue: (request.mode.prefix ?? "") + request.query)
    }

    private var mode: PaletteMode { PaletteResults.parse(query).mode }
    /// The query without its prefix.
    private var term: String { PaletteResults.parse(query).term }

    private var sections: [PaletteSection] {
        guard let library = model.library else { return [] }
        let query = term
        switch mode {
        case .items: return PaletteResults.itemSections(library.items, query: query)
        case .commands:
            // ⌘⇧P opens this list, so it does not list itself.
            let available = AppCommands.all.filter { $0.id != "command-palette" && $0.isAvailable(model) }
            return PaletteResults.commandSections(
                available, query: query, shortcut: { model.shortcuts.shortcut(for: $0)?.display })
        case .search:
            guard !query.trimmingCharacters(in: .whitespaces).isEmpty else { return [] }
            return PaletteResults.searchSections(library.search(query), query: query)
        }
    }

    @State private var hasAppeared = false

    public var body: some View {
        ZStack(alignment: .top) {
            DismissLayer { close() }
            PalettePanel(
                query: Binding(get: { term }, set: { query = (mode.prefix ?? "") + $0 }), mode: mode,
                placeholder: placeholder,
                sections: sections,
                selection: $selection, emptyText: emptyText, onPick: { pick($0) }, onDismiss: { close() }
            )
            .padding(.top, 72)
            .padding(.horizontal, 24)
            // Opens with a quick settle from just above, like a system popover.
            .scaleEffect(hasAppeared ? 1 : 0.97, anchor: .top)
            .offset(y: hasAppeared ? 0 : -6)
            .opacity(hasAppeared ? 1 : 0)
            // The text field takes Return, so the link shortcut lives on a
            // button the field does not see.
            .background {
                Button("Open link") { openLink() }
                    .keyboardShortcut(.return, modifiers: .command)
                    .opacity(0)
                    .frame(width: 0, height: 0)
                    .accessibilityHidden(true)
            }
        }
        .onAppear {
            withAnimation(.snappy(duration: 0.18)) { hasAppeared = true }
            #if os(macOS)
                keyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
                    leavesMode(on: event) ? nil : event
                }
            #endif
        }
        #if os(macOS)
            .onDisappear {
                if let keyMonitor { NSEvent.removeMonitor(keyMonitor) }
            }
        #else
            .onKeyPress(.delete) {
                guard term.isEmpty, mode != .items else { return .ignored }
                query = ""
                return .handled
            }
        #endif
        .onChange(of: query) { selection = 0 }
        .onChange(of: mode) { selection = 0 }
    }

    private var placeholder: String? {
        mode == .items ? "Go to item, > for commands, / to search notes and cards" : nil
    }

    private var emptyText: String {
        switch mode {
        case .search where term.trimmingCharacters(in: .whitespaces).isEmpty:
            "Type to search notes and cards"
        default: "No matches"
        }
    }

    private func close() { model.palette = nil }

    #if os(macOS)
        /// Backspace in an empty field takes the chip away, back to items. A
        /// monitor, because the field's editor swallows Backspace even with
        /// nothing to delete.
        private func leavesMode(on event: NSEvent) -> Bool {
            let backspace: UInt16 = 51
            guard event.keyCode == backspace, event.modifierFlags.intersection(.deviceIndependentFlagsMask).isEmpty,
                mode != .items, term.isEmpty
            else { return false }
            query = ""
            return true
        }
    #endif

    private func pick(_ id: String) {
        switch mode {
        case .items:
            close()
            model.openItem(id)
        case .commands:
            guard let command = AppCommands.all.first(where: { $0.id == id }) else { return }
            close()
            command.run(model)
        case .search:
            guard let itemId = model.library?.search(term).first(where: { $0.id == id })?.itemId else { return }
            let searched = term
            close()
            model.openItem(itemId, revealing: searched)
        }
    }

    /// ⌘Return: the highlighted item's link, in the browser.
    private func openLink() {
        let rows = sections.flatMap(\.rows)
        guard rows.indices.contains(selection) else { return }
        let id = rows[selection].id
        switch mode {
        case .items:
            if let item = model.library?.items.first(where: { $0.id == id }) {
                close()
                model.openLink(item)
            }
        case .search:
            let itemId = model.library?.search(term).first { $0.id == id }?.itemId
            if let item = model.library?.items.first(where: { $0.id == itemId }) {
                close()
                model.openLink(item)
            }
        case .commands:
            pick(id)
        }
    }
}
