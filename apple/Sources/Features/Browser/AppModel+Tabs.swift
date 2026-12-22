#if os(macOS)
    import Foundation
    import ReadingCore

    extension AppModel {
        /// The items open in a browser, in the browsers' tab order, each once.
        var openTabItems: [(item: Item, tab: BrowserTabs.Tab)] {
            guard let library, !browserTabs.tabs.isEmpty else { return [] }
            var itemsByKey: [String: Item] = [:]
            for item in library.items {
                guard let key = browserTabs.key(for: item.url), itemsByKey[key] == nil else { continue }
                itemsByKey[key] = item
            }
            var seen: Set<String> = []
            return browserTabs.tabs.compactMap { tab in
                guard let key = browserTabs.key(for: tab.url), let item = itemsByKey[key],
                    seen.insert(item.id).inserted
                else { return nil }
                return (item, tab)
            }
        }

        func openTab(for item: Item) -> BrowserTabs.Tab? {
            item.url.isEmpty ? nil : browserTabs.tab(for: item.url)
        }

        /// The tab, or the link in the default browser when the tab has closed since it was read.
        func goToTab(_ tab: BrowserTabs.Tab, else url: URL) {
            Task {
                if await !browserTabs.focus(tab) { Platform.open(url) }
            }
        }
    }
#endif
