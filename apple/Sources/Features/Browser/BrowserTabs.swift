#if os(macOS)
    import AppKit
    import OSLog
    import Observation
    import ReadingCore

    /// The pages open in the browsers on this Mac, so the app can show which
    /// items are open and Open link can go to the tab instead of opening
    /// another. Read when the app comes to the front, the moment it matters
    /// (you have just switched over from the browser), and every few seconds
    /// while it stays there; never in the background. Off until turned on in
    /// Connections, and turning it on is what asks macOS for permission. Tabs
    /// stay in memory: never saved, synced or logged.
    @MainActor
    @Observable
    final class BrowserTabs {
        struct Tab: Hashable, Sendable {
            let browser: Browser
            /// The copy of the browser it is in: two can run at once.
            let pid: pid_t
            /// What the browser finds the tab by again: Chrome's tab id, Safari's url.
            let handle: String
            let url: String
        }

        var isEnabled: Bool {
            didSet {
                guard isEnabled != oldValue else { return }
                UserDefaults.standard.set(isEnabled, forKey: Self.enabledKey)
                denied = []
                if isEnabled { start() } else { stop() }
            }
        }
        /// Open tabs in browser order, frontmost window first.
        private(set) var tabs: [Tab] = []
        /// Browsers that macOS will not let the app read, until it is turned off and on again.
        private(set) var denied: Set<Browser> = []

        /// The first tab for each page.
        private var tabsByKey: [String: Tab] = [:]
        @ObservationIgnored private var keys: [String: String?] = [:]
        @ObservationIgnored private var readLoop: Task<Void, Never>?
        @ObservationIgnored private var isReading = false
        @ObservationIgnored private var observers: [NSObjectProtocol] = []

        private static let enabledKey = "browserTabsEnabled"
        private static let interval = Duration.seconds(10)
        private static let logger = Logger(subsystem: "com.khalidbelhadj.readinglist", category: "browser-tabs")

        init() {
            isEnabled = UserDefaults.standard.bool(forKey: Self.enabledKey)
            let center = NotificationCenter.default
            observers = [
                center.addObserver(forName: NSApplication.didBecomeActiveNotification, object: nil, queue: .main) {
                    [weak self] _ in MainActor.assumeIsolated { self?.start() }
                },
                center.addObserver(forName: NSApplication.didResignActiveNotification, object: nil, queue: .main) {
                    [weak self] _ in MainActor.assumeIsolated { self?.stop(clearing: false) }
                },
            ]
        }

        /// The tab showing this link, if one is open.
        func tab(for url: String) -> Tab? {
            key(for: url).flatMap { tabsByKey[$0] }
        }

        /// The link's match key, remembered: lists ask for every item on each redraw.
        func key(for url: String) -> String? {
            if let known = keys[url] { return known }
            let key = URLMatchKey.of(url)
            keys[url] = key
            return key
        }

        /// Brings the tab and its browser forward. False when the tab has closed since the last read.
        func focus(_ tab: Tab) async -> Bool {
            do {
                return try await AutomationScript.run(tab.browser.focusScript(pid: tab.pid, handle: tab.handle))
                    == "true"
            } catch {
                Self.logger.error(
                    "could not focus a \(tab.browser.name, privacy: .public) tab: \(error, privacy: .public)")
                return false
            }
        }

        private func start() {
            guard isEnabled, NSApp.isActive, readLoop == nil else { return }
            readLoop = Task { [weak self] in
                while !Task.isCancelled {
                    await self?.read()
                    try? await Task.sleep(for: Self.interval)
                }
            }
        }

        /// Stops reading. Turned off, the tabs go too; in the background they
        /// stay, so the list does not flicker on the way back.
        private func stop(clearing: Bool = true) {
            readLoop?.cancel()
            readLoop = nil
            if clearing { apply([]) }
        }

        private func read() async {
            guard isEnabled, !isReading else { return }
            isReading = true
            defer { isReading = false }
            // Every running copy, by process id: a script addressed by name reaches only one,
            // and addressing one that is not running would launch it.
            let running = NSWorkspace.shared.runningApplications
            var found: [Tab] = []
            for browser in Browser.allCases {
                for copy in running where copy.bundleIdentifier == browser.bundleIdentifier {
                    guard !denied.contains(browser) else { break }
                    found += await read(browser, pid: copy.processIdentifier)
                }
            }
            guard isEnabled else { return }
            apply(found)
        }

        private func read(_ browser: Browser, pid: pid_t) async -> [Tab] {
            do {
                let output = try await AutomationScript.run(browser.listScript(pid: pid))
                return output.split(separator: Browser.recordSeparator).compactMap { record in
                    let fields = record.split(separator: Browser.unitSeparator, omittingEmptySubsequences: false)
                    guard fields.count == 2, !fields[0].isEmpty, !fields[1].isEmpty else { return nil }
                    return Tab(browser: browser, pid: pid, handle: String(fields[0]), url: String(fields[1]))
                }
            } catch let failure as AutomationScript.Failure where failure.isDenied {
                Self.logger.info("not allowed to read \(browser.name, privacy: .public) tabs")
                denied.insert(browser)
            } catch let failure as AutomationScript.Failure where failure.isUnreachable {
                // Quit between the check and the script, or a copy that takes no Apple Events.
            } catch {
                Self.logger.error("could not read \(browser.name, privacy: .public) tabs: \(error, privacy: .public)")
            }
            return []
        }

        private func apply(_ found: [Tab]) {
            guard found != tabs else { return }
            tabs = found
            var byKey: [String: Tab] = [:]
            for tab in found {
                guard let key = key(for: tab.url), byKey[key] == nil else { continue }
                byKey[key] = tab
            }
            tabsByKey = byKey
        }

        #if DEBUG
            /// `-fake-tabs`: these links show as open in Chrome, so screenshots need no browser or permission.
            func showFake(_ urls: [String]) {
                readLoop?.cancel()
                readLoop = nil
                apply(
                    urls.enumerated().map {
                        Tab(browser: .chrome, pid: 0, handle: String($0.offset + 1), url: $0.element)
                    })
            }
        #endif
    }
#endif
