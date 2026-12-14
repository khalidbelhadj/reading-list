import DesignKit
import ReadingCore
import SwiftUI

/// New item: a link and optional notes. If the clipboard holds a link, a
/// chip offers it first. Saving creates the item at once and opens it.
struct CaptureSheet: View {
    let model: AppModel
    @Environment(\.dismiss) private var dismiss
    @State private var link = ""
    @State private var notes = ""
    @State private var clipboard: URL?

    private var canSave: Bool { LinkText.url(from: link) != nil }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("New item").textStyle(.heading, .semibold).foregroundStyle(Theme.foreground)
            if let clipboard, link.isEmpty {
                ClipboardChip(
                    domain: clipboard.host?.replacingOccurrences(of: "www.", with: "") ?? clipboard.absoluteString
                ) {
                    link = clipboard.absoluteString
                }
            }
            Input(
                text: $link, placeholder: "Link", leading: .icon(.link), autofocus: true,
                onSubmit: { if canSave { save() } })
            Textarea(text: $notes, placeholder: "Notes (optional)", rows: Theme.isPhone ? 4 : 3)
            HStack(spacing: 8) {
                Spacer(minLength: 0)
                Button("Cancel") { dismiss() }
                    .buttonStyle(.kit(.ghost, Theme.isPhone ? .lg : .md))
                    .keyboardShortcut(.cancelAction)
                Button("Save", action: save)
                    .buttonStyle(.kit(.primary, Theme.isPhone ? .lg : .md))
                    .keyboardShortcut(.return, modifiers: .command)
                    .disabled(!canSave)
            }
        }
        .padding(Theme.isPhone ? 24 : 20)
        .frame(maxHeight: .infinity, alignment: .top)
        #if os(macOS)
            .frame(width: 440)
        #else
            .presentationDetents([.medium, .large])
            .presentationBackground(Theme.background)
        #endif
        .onAppear { clipboard = Platform.clipboardLink() }
    }

    private func save() {
        guard canSave else { return }
        model.createItem(url: link, notes: notes)
        dismiss()
    }
}
