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
    @Environment(\.scenePhase) private var scenePhase

    init(model: AppModel, itemId: String, isEmbedded: Bool = false) {
        self.model = model
        self.itemId = itemId
        self.isEmbedded = isEmbedded
        let item = model.library?.items.first { $0.id == itemId }
        _title = State(initialValue: item?.title ?? "")
        _notes = State(initialValue: item?.notes ?? "")
    }

    private var item: Item? { model.library?.items.first { $0.id == itemId } }

    var body: some View {
        if let item {
            content(item)
        } else {
            EmptyState(title: "This item is gone", description: "It was deleted on another device.")
        }
    }

    private func content(_ item: Item) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            header(item)
                .padding(.horizontal, Theme.pageMargin)
                .padding(.top, topInset)
            NoteEditorView(text: $notes, placeholder: "Write notes", onUploadImage: nil)
                .padding(.horizontal, Theme.isPhone ? 4 : 0)
                .padding(.top, 8)
            BacklinksFooter(model: model, itemId: item.id)
                .padding(.horizontal, Theme.pageMargin)
        }
        .frame(maxWidth: 760)
        .frame(maxWidth: .infinity)
        .background(Theme.background)
        .onChange(of: notes) { scheduleSave() }
        .onChange(of: item.notes) { _, stored in
            if saveTask == nil, let stored, stored != notes { notes = stored }
        }
        .onChange(of: item.title) { _, stored in if stored != title { title = stored } }
        .onChange(of: scenePhase) { if scenePhase != .active { flush() } }
        .onDisappear { flush() }
    }

    /// Room for the glass buttons the iPhone shell floats over the top corners.
    private var topInset: CGFloat { Theme.isPhone && !isEmbedded ? 72 : (isEmbedded ? 20 : 12) }

    private func header(_ item: Item) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            EditableText(
                text: $title, placeholder: "Untitled", multiline: true,
                onCommit: { model.rename(itemId, to: $0) }
            )
            .textStyle(Theme.isPhone ? .heading : .display, .semibold)
            .tracking(-0.3)
            .foregroundStyle(Theme.foreground)
            .lineLimit(1...4)
            if let domain = item.domain {
                LinkChip(url: item.url, domain: domain, storedFaviconURL: item.faviconUrl)
                    .onTapGesture { model.openLink(item) }
                    .onLongPressGesture { model.copyLink(item) }
                    .accessibilityAddTraits(.isButton)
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
