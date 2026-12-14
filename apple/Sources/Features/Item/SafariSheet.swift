#if os(iOS)
    import SafariServices
    import SwiftUI

    /// The in-app browser: a link opens over the item and swiping it down
    /// returns to the notes.
    struct SafariSheet: UIViewControllerRepresentable {
        let url: URL

        func makeUIViewController(context: Context) -> SFSafariViewController {
            SFSafariViewController(url: url)
        }

        func updateUIViewController(_ controller: SFSafariViewController, context: Context) {}
    }

    extension URL: @retroactive Identifiable {
        public var id: String { absoluteString }
    }
#endif
