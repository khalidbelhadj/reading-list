#if os(macOS)
    import AppKit
    import DesignKit
    import NoteEditor
    import SwiftUI

    /// The keyboard on a page's list (All items, Flashcards): a cursor that
    /// moves through the rows, Return to open, / to search, Escape back to
    /// the sidebar. The search field sits in the title bar, outside the list,
    /// so it passes its keys here too: moves and Return go through the
    /// results while typing.
    @MainActor
    struct PageKeys {
        let model: AppModel
        /// The rows in the order shown.
        let ids: [String]
        let cursor: Binding<String?>
        let query: Binding<String>
        let focusSearch: () -> Void
        let open: (String) -> Void
        /// Folds or unfolds the group the cursor is on; false when it is on none.
        var fold: (_ id: String, _ isFolded: Bool) -> Bool = { _, _ in false }

        /// Escape calls off a drag or a choice of rows first; false when there is none.
        var cancel: () -> Bool = { false }

        func handle(_ key: ListKey, fromSearch: Bool) -> Bool {
            switch key {
            case .search:
                // In the field, / is just typed.
                guard !fromSearch else { return false }
                focusSearch()
                return true
            case .back:
                if cancel() { return true }
                if fromSearch {
                    query.wrappedValue = ""
                    model.focusPage()
                } else {
                    model.focusSidebar()
                }
                return true
            case .open:
                let current = cursor.wrappedValue.flatMap { ids.contains($0) ? $0 : nil }
                // Typing a search, Return opens the first result.
                guard let id = current ?? (fromSearch ? ids.first : nil) else { return false }
                open(id)
                // The list goes away with the page; the keyboard goes on into the notes.
                Task { @MainActor in
                    try? await Task.sleep(for: .milliseconds(50))
                    NoteEditorFocus.focus(in: NSApp.keyWindow)
                }
                return true
            case .fold, .unfold:
                // In the field, the arrows move the caret.
                guard !fromSearch, let id = cursor.wrappedValue else { return false }
                return fold(id, key == .fold)
            case .previous, .next, .first, .last:
                if let id = ListKey.step(key, in: ids, from: cursor.wrappedValue) { cursor.wrappedValue = id }
                return true
            }
        }
    }

    /// Makes the page's list take the keyboard: focusable without a ring,
    /// focused when the sidebar hands over (Return on its row), scrolling the
    /// cursor into view.
    private struct PageListKeys: ViewModifier {
        let keys: PageKeys
        @FocusState private var focused: Bool

        func body(content: Content) -> some View {
            ScrollViewReader { proxy in
                content
                    .focusable()
                    .focusEffectDisabled()
                    .focused($focused)
                    .listKeys { keys.handle($0, fromSearch: false) }
                    .onChange(of: keys.model.pageFocusToken) {
                        focused = true
                        if keys.cursor.wrappedValue == nil { keys.cursor.wrappedValue = keys.ids.first }
                    }
                    .onChange(of: keys.model.selectionDeleteRow) { _, id in
                        if let id, keys.model.selection.isActive(in: .page) { proxy.scrollTo(id) }
                    }
                    .onChange(of: keys.cursor.wrappedValue) { _, id in
                        if let id { withAnimation(Theme.selectionMotion) { proxy.scrollTo(id) } }
                    }
            }
        }
    }

    extension View {
        func pageListKeys(_ keys: PageKeys) -> some View { modifier(PageListKeys(keys: keys)) }
    }
#endif
