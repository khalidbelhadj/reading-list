#if DEBUG && os(macOS)
    import Foundation

    extension AppModel {
        /// `-screen window`: a second window, on the latest item (`window:deck` for the deck).
        func openDebugWindow() {
            Task {
                try? await Task.sleep(for: .milliseconds(400))
                if route.argument == "deck" { return core.windows.open(.deck) }
                if route.argument == "drop" {
                    core.windows.drop(.deck)
                    return
                }
                if case .item(let id) = mostRecentDestination { core.windows.open(.item(id)) }
            }
        }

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
