#if os(iOS)
    import DesignKit
    import SwiftUI
    import UniformTypeIdentifiers

    /// What the panel's plus button opens: a compact popover with two
    /// choices stacked like a menu. Paste link creates the item at once from the clipboard; New
    /// note creates an empty one with the title focused. The paste goes
    /// through the system's own paste control, so reading the clipboard never
    /// raises the "Allow Paste" prompt (which also means its label is the
    /// system's, and the host cannot be shown before the paste).
    struct NewItemMenu: View {
        let model: AppModel
        @State private var clipboardHasLink = false

        var body: some View {
            VStack(alignment: .leading, spacing: 4) {
                VStack(alignment: .leading, spacing: 2) {
                    PasteButton(supportedContentTypes: [.url, .plainText]) { providers in
                        Task { @MainActor in
                            if let link = await Self.link(in: providers) { model.createFromLink(link) }
                        }
                    }
                    .labelStyle(.titleAndIcon)
                    .buttonBorderShape(.roundedRectangle(radius: 12))
                    .controlSize(.large)
                    .tint(Theme.primary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .disabled(!clipboardHasLink)
                    .accessibilityIdentifier("new-paste")
                    Button {
                        model.createNote()
                    } label: {
                        HStack(spacing: 10) {
                            Icon(.fileText, size: 20)
                            Text("New note").textStyle(.body)
                            Spacer(minLength: 0)
                        }
                        .foregroundStyle(Theme.foreground)
                        .padding(.horizontal, 14)
                        .frame(maxWidth: .infinity, minHeight: 48, alignment: .leading)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("new-note")
                }
                Text(clipboardHasLink ? "A link is on your clipboard" : "Copy a link to paste it here")
                    .textStyle(.small)
                    .foregroundStyle(Theme.mutedForeground)
                    .padding(.horizontal, 14)
                    .padding(.bottom, 6)
            }
            .padding(8)
            .frame(width: 260)
            .fixedSize()
            .presentationCompactAdaptation(.popover)
            .task { clipboardHasLink = await Platform.clipboardMayHoldLink() }
        }

        private static func link(in providers: [NSItemProvider]) async -> URL? {
            for provider in providers {
                let text: String? =
                    await withCheckedContinuation { continuation in
                        if provider.canLoadObject(ofClass: URL.self) {
                            _ = provider.loadObject(ofClass: URL.self) { url, _ in
                                continuation.resume(returning: url?.absoluteString)
                            }
                        } else if provider.canLoadObject(ofClass: String.self) {
                            _ = provider.loadObject(ofClass: String.self) { string, _ in
                                continuation.resume(returning: string)
                            }
                        } else {
                            continuation.resume(returning: nil)
                        }
                    }
                if let text, let link = LinkText.url(from: text) { return link }
            }
            return nil
        }
    }
#endif
