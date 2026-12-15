import SwiftUI

#if os(macOS)
    import AppKit
#else
    import UIKit
#endif

/// The few places the two platforms differ for the shared screens.
@MainActor
enum Platform {
    #if os(macOS)
        /// The main window's undo stack, which Edit, Undo (⌘Z) works on.
        static var undoManager: UndoManager? { NSApp.mainWindow?.undoManager }

        /// A key press while typing in text belongs to the text: ⌘⌫ there
        /// deletes to the start of the line, not the item.
        static func handOverDeleteToText() -> Bool {
            guard NSApp.currentEvent?.type == .keyDown,
                let text = NSApp.keyWindow?.firstResponder as? NSTextView, text.isEditable
            else { return false }
            text.deleteToBeginningOfLine(nil)
            return true
        }
    #endif

    static func copy(_ text: String) {
        #if os(macOS)
            NSPasteboard.general.clearContents()
            NSPasteboard.general.setString(text, forType: .string)
        #else
            UIPasteboard.general.string = text
        #endif
    }

    /// A link on the clipboard, if there is one.
    static func clipboardLink() -> URL? {
        #if os(macOS)
            let text = NSPasteboard.general.string(forType: .string)
        #else
            guard UIPasteboard.general.hasURLs || UIPasteboard.general.hasStrings else { return nil }
            let text = UIPasteboard.general.string
        #endif
        return text.flatMap(LinkText.url(from:))
    }

    /// Whether the clipboard probably holds a web link, without reading it:
    /// on iPhone, reading it shows the system's paste prompt, which would
    /// greet every New sheet; this check does not.
    static func clipboardMayHoldLink() async -> Bool {
        #if os(macOS)
            clipboardLink() != nil
        #else
            let found = try? await UIPasteboard.general.detectedPatterns(for: [\.probableWebURL])
            return found?.contains(\.probableWebURL) ?? false
        #endif
    }

    /// Whether an app is installed that takes this url (the Claude app's scheme).
    static func canOpen(_ url: URL) -> Bool {
        #if os(macOS)
            NSWorkspace.shared.urlForApplication(toOpen: url) != nil
        #else
            UIApplication.shared.canOpenURL(url)
        #endif
    }

    /// Opens a url outside the app; `completion` says whether anything took it.
    static func open(_ url: URL, completion: @escaping @MainActor (Bool) -> Void = { _ in }) {
        #if os(macOS)
            completion(NSWorkspace.shared.urlForApplication(toOpen: url) != nil && NSWorkspace.shared.open(url))
        #else
            UIApplication.shared.open(url, options: [:]) { success in Task { @MainActor in completion(success) } }
        #endif
    }

    #if os(iOS)
        /// Opens a web link in the app that claims it as a universal link
        /// (YouTube's app for youtube.com); false when no app does.
        static func openInClaimingApp(_ url: URL, completion: @escaping @MainActor (Bool) -> Void) {
            UIApplication.shared.open(url, options: [.universalLinksOnly: true]) { success in
                Task { @MainActor in completion(success) }
            }
        }
    #endif
}

/// Turns what was typed or pasted into a link to save.
enum LinkText {
    static func url(from text: String) -> URL? {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, !trimmed.contains(where: \.isWhitespace) else { return nil }
        if let url = URL(string: trimmed), let scheme = url.scheme?.lowercased(), ["http", "https"].contains(scheme),
            url.host?.isEmpty == false
        {
            return url
        }
        guard trimmed.contains("."), !trimmed.contains("://") else { return nil }
        return URL(string: "https://" + trimmed).flatMap { $0.host?.contains(".") == true ? $0 : nil }
    }
}
