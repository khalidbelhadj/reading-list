import DesignKit
import ReadingCore
import SwiftUI

/// New item: a link and optional notes. If the clipboard holds a link, a
/// chip offers it first. Saving creates the item at once and opens it. The
/// keyboard is up as the sheet appears; on iPhone Cancel and the title sit
/// at the top and Save under the fields, all above the keyboard.
struct CaptureSheet: View {
    let model: AppModel
    @Environment(\.dismiss) private var dismiss
    @State private var link = ""
    @State private var notes = ""
    @State private var clipboardHasLink = false

    private var canSave: Bool { LinkText.url(from: link) != nil }
    private var size: ButtonSize { Theme.isPhone ? .xl : .md }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            titleBar
            if clipboardHasLink, link.isEmpty {
                // Reading the clipboard is left to the tap, so no paste prompt greets the sheet.
                ClipboardChip(domain: "") {
                    if let url = Platform.clipboardLink() { link = url.absoluteString }
                }
            }
            Input(
                text: $link, placeholder: "Link", leading: .icon(.link), autofocus: true,
                onSubmit: { if canSave { save() } }
            )
            .accessibilityIdentifier("capture-link")
            Textarea(text: $notes, placeholder: "Notes (optional)", rows: Theme.isPhone ? 5 : 3)
            Text("The title fills in once the link is saved.")
                .textStyle(.small)
                .foregroundStyle(Theme.mutedForeground)
            Button(action: save) { Text("Save").frame(maxWidth: .infinity) }
                .buttonStyle(.kit(.primary, size))
                .keyboardShortcut(.return, modifiers: .command)
                .disabled(!canSave)
                .accessibilityIdentifier("capture-save")
        }
        .padding(.horizontal, Theme.isPhone ? 20 : 20)
        .padding(.top, Theme.isPhone ? 12 : 20)
        .padding(.bottom, 20)
        .frame(maxHeight: .infinity, alignment: .top)
        #if os(macOS)
            .frame(width: 440)
        #else
            .presentationDetents([.large])
            .presentationBackground(Theme.background)
            .presentationDragIndicator(.visible)
        #endif
        .task { clipboardHasLink = await Platform.clipboardMayHoldLink() }
    }

    private var titleBar: some View {
        HStack {
            Text("New item").textStyle(.heading, .semibold).foregroundStyle(Theme.foreground)
            Spacer(minLength: 0)
            Button("Cancel") { dismiss() }
                .buttonStyle(.kit(.ghost, Theme.isPhone ? .md : .sm))
                .keyboardShortcut(.cancelAction)
                .accessibilityIdentifier("capture-cancel")
        }
        .padding(.top, Theme.isPhone ? 16 : 0)
    }

    private func save() {
        guard canSave else { return }
        model.createItem(url: link, notes: notes)
        dismiss()
    }
}
