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
    }
#endif
