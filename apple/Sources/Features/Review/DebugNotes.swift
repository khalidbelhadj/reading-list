#if DEBUG
    import Foundation

    extension AppModel {
        /// `-screen review:notes|edit|return`: into the card's notes, and for `return` back again.
        func openDebugNotes() async {
            // Time for a screen recording to start.
            try? await Task.sleep(for: .milliseconds(2500))
            review?.openNotes(editing: route.argument == "edit")
            guard route.argument == "return" else { return }
            try? await Task.sleep(for: .milliseconds(1200))
            review?.closeNotes()
        }
    }
#endif
