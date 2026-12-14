#if os(iOS)
    import DesignKit
    import NoteEditor
    import ReadingCore
    import SwiftUI

    /// The item's notes in a sheet over the review, scrolled to the card's
    /// block (which flashes). Edits save to the library as they are made, so
    /// the card on the stage already shows them when the sheet goes away.
    struct CardNotesSheet: View {
        let model: AppModel
        let itemId: String
        let cardId: String
        @State private var notes: String
        @State private var saveTask: Task<Void, Never>?
        @Environment(\.scenePhase) private var scenePhase
        @Environment(\.dismiss) private var dismiss

        init(model: AppModel, itemId: String, cardId: String) {
            self.model = model
            self.itemId = itemId
            self.cardId = cardId
            _notes = State(initialValue: model.library?.items.first { $0.id == itemId }?.notes ?? "")
        }

        private var item: Item? { model.library?.items.first { $0.id == itemId } }

        var body: some View {
            VStack(alignment: .leading, spacing: 0) {
                HStack(alignment: .top, spacing: 12) {
                    Text(item?.displayTitle ?? "")
                        .textStyle(.heading, .semibold)
                        .tracking(-0.3)
                        .foregroundStyle(Theme.foreground)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    Button("Done") { dismiss() }
                        .buttonStyle(.kit(.secondary, .md))
                        .accessibilityIdentifier("card-notes-done")
                }
                .padding(.horizontal, Theme.pageMargin)
                .padding(.top, 28)
                .padding(.bottom, 14)
                Rectangle().fill(Theme.hairline).frame(height: 1)
                NoteEditorView(text: $notes, placeholder: "Write notes", focusCardId: cardId)
                    .padding(.top, 4)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .background(Theme.background)
            .presentationDetents([.large])
            .presentationDragIndicator(.visible)
            .presentationBackground(Theme.background)
            .onChange(of: notes) { scheduleSave() }
            .onChange(of: scenePhase) { if scenePhase != .active { flush() } }
            .onDisappear { flush() }
            .accessibilityIdentifier("card-notes-sheet")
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
#endif
