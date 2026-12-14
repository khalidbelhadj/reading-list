import DesignKit
import NoteEditor
import ReadingCore
import SwiftUI

/// One item: its title (edited in place), the link as a chip, the notes
/// editor, and the items that link here. Notes are saved to the library a
/// moment after typing stops, and when the view goes away.
struct ItemView: View {
    let model: AppModel
    let itemId: String
    var isEmbedded = false
    @State private var title: String
    @State private var notes: String
    @State private var saveTask: Task<Void, Never>?
    /// A new item opens with the caret in its title or its notes.
    @State private var focusesTitle: Bool
    @State private var notesFocusToken: Int
    @Environment(\.scenePhase) private var scenePhase

    init(model: AppModel, itemId: String, isEmbedded: Bool = false) {
        self.model = model
        self.itemId = itemId
        self.isEmbedded = isEmbedded
        let item = model.library?.items.first { $0.id == itemId }
        _title = State(initialValue: item?.title ?? "")
        _notes = State(initialValue: item?.notes ?? "")
        let pending = model.pendingFocus?.itemId == itemId ? model.pendingFocus?.field : nil
        _focusesTitle = State(initialValue: pending == .title)
        _notesFocusToken = State(initialValue: pending == .notes ? 1 : 0)
    }

    private var item: Item? { model.library?.items.first { $0.id == itemId } }

    var body: some View {
        if let item {
            content(item)
        } else {
            // A real deletion (no selection never reaches this view): the full-page state.
            NonIdealState(
                title: "This item is gone", description: "It was deleted on another device.", alignment: .center
            ) {
                Button("Go to flashcards") { model.showDeck() }.buttonStyle(.kit(.secondary, Theme.isPhone ? .lg : .md))
                Button("Open latest item") { model.openLatest() }.buttonStyle(.kit(.primary, Theme.isPhone ? .lg : .md))
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    private func content(_ item: Item) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            header(item)
                .readingColumn()
                .padding(.top, topInset)
            NoteEditorView(
                text: $notes, placeholder: "Write notes", onUploadImage: nil,
                reveal: isEmbedded ? nil : model.reveal, contentInset: ReadingColumn.gutter,
                focusToken: notesFocusToken
            )
            .padding(.top, 8)
            BacklinksFooter(model: model, itemId: item.id)
                .readingColumn()
        }
        #if os(iOS)
            .frame(maxWidth: 760)
        #endif
        .frame(maxWidth: .infinity)
        .background(Theme.background)
        .onAppear { if model.pendingFocus?.itemId == itemId { model.pendingFocus = nil } }
        .onChange(of: notes) { scheduleSave() }
        .onChange(of: item.notes) { _, stored in
            if saveTask == nil, let stored, stored != notes { notes = stored }
        }
        .onChange(of: item.title) { _, stored in if stored != title { title = stored } }
        .onChange(of: scenePhase) { if scenePhase != .active { flush() } }
        .onDisappear { flush() }
    }

    /// Room for the glass buttons the iPhone shell floats over the top corners.
    private var topInset: CGFloat { Theme.isPhone && !isEmbedded ? 72 : (isEmbedded ? 20 : 32) }

    private func header(_ item: Item) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            EditableText(
                text: $title, placeholder: item.domain ?? "Untitled", multiline: true, autofocus: focusesTitle,
                onReturn: { notesFocusToken += 1 },
                onCommit: { model.rename(itemId, to: $0) }
            )
            .textStyle(Theme.isPhone ? .heading : .display, .semibold)
            .tracking(-0.3)
            .foregroundStyle(Theme.foreground)
            .lineLimit(1...4)
            HStack(spacing: 8) {
                if let domain = item.domain {
                    LinkChip(url: item.url, domain: domain, storedFaviconURL: item.faviconUrl)
                        .onTapGesture { model.openLink(item) }
                        .onLongPressGesture { model.copyLink(item) }
                        .accessibilityAddTraits(.isButton)
                }
                if Theme.isPhone, !isEmbedded, model.cardCount(for: itemId) > 0 {
                    CardsChip(count: model.cardCount(for: itemId)) {
                        model.startReview(scope: .item(itemId), cram: true)
                    }
                }
            }
        }
    }

    private func scheduleSave() {
        saveTask?.cancel()
        saveTask = Task {
            try? await Task.sleep(for: .milliseconds(300))
            guard !Task.isCancelled else { return }
            flush()
        }
    }

    private func flush() {
        saveTask?.cancel()
        saveTask = nil
        guard let stored = item, notes != (stored.notes ?? "") else { return }
        model.library?.setNotes(itemId, notes)
    }
}

/// The column the title, the notes and the backlinks share, so their left
/// edges line up: the editor centres its text at a comfortable measure and
/// the header and footer follow the same arithmetic.
private struct ReadingColumn: ViewModifier {
    /// Room beside the column, which the editor keeps as its own inset.
    static let gutter: CGFloat = Theme.isPhone ? Theme.pageMargin : 32

    func body(content: Content) -> some View {
        #if os(macOS)
            content
                .frame(maxWidth: NoteEditorView.readingWidth, alignment: .leading)
                .padding(.horizontal, Self.gutter)
                .frame(maxWidth: .infinity)
        #else
            content.padding(.horizontal, Self.gutter)
        #endif
    }
}

extension View {
    fileprivate func readingColumn() -> some View { modifier(ReadingColumn()) }
}
