#if os(macOS)
    import Foundation

    /// A browser whose tabs the app can read, through its scripting
    /// dictionary. Chrome and its relatives share one dictionary; Safari has
    /// its own. Firefox and Zen have no `tab` class at all, so they cannot be
    /// here: that would take a browser extension.
    enum Browser: String, CaseIterable, Sendable {
        case chrome, brave, edge, chromium, safari

        var bundleIdentifier: String {
            switch self {
            case .chrome: "com.google.Chrome"
            case .brave: "com.brave.Browser"
            case .edge: "com.microsoft.edgemac"
            case .chromium: "org.chromium.Chromium"
            case .safari: "com.apple.Safari"
            }
        }

        var name: String {
            switch self {
            case .chrome: "Chrome"
            case .brave: "Brave"
            case .edge: "Edge"
            case .chromium: "Chromium"
            case .safari: "Safari"
            }
        }

        /// Prints one record per tab of the copy running as `pid`: its handle,
        /// then its url. Each window's ids and urls are fetched as two lists,
        /// two Apple Events a window rather than two a tab. Chrome's incognito
        /// windows are skipped; Safari has no flag for its private windows.
        func listScript(pid: pid_t) -> String {
            switch self {
            case .safari:
                script(
                    pid: pid,
                    """
                    for (const w of app.windows()) {
                      try {
                        for (const url of w.tabs.url()) if (url) out += url + US + url + RS
                      } catch (error) {}
                    }
                    """)
            default:
                script(
                    pid: pid,
                    """
                    for (const w of app.windows()) {
                      let mode = ""
                      try { mode = w.mode() } catch (error) {}
                      if (mode === "incognito") continue
                      const ids = w.tabs.id()
                      const urls = w.tabs.url()
                      for (let i = 0; i < ids.length; i++) out += String(ids[i]) + US + urls[i] + RS
                    }
                    """)
            }
        }

        /// Brings the tab forward and the browser with it; prints `true`, or
        /// nothing when the tab has gone. Safari tabs have no stable id, so they
        /// are found by url, which is what they were matched on anyway.
        func focusScript(pid: pid_t, handle: String) -> String {
            switch self {
            case .safari:
                script(
                    pid: pid,
                    """
                    const target = \(Self.literal(handle))
                    for (const w of app.windows()) {
                      try {
                        const urls = w.tabs.url()
                        for (let i = 0; i < urls.length; i++) {
                          if (urls[i] !== target) continue
                          w.currentTab = w.tabs[i]
                          w.index = 1
                          app.activate()
                          return "true"
                        }
                      } catch (error) {}
                    }
                    """)
            default:
                script(
                    pid: pid,
                    """
                    const target = \(Self.literal(handle))
                    for (const w of app.windows()) {
                      const ids = w.tabs.id()
                      for (let i = 0; i < ids.length; i++) {
                        if (String(ids[i]) !== target) continue
                        w.activeTabIndex = i + 1
                        w.index = 1
                        app.activate()
                        return "true"
                      }
                    }
                    """)
            }
        }

        static let unitSeparator: Character = "\u{1F}"
        static let recordSeparator: Character = "\u{1E}"

        /// The body as JavaScript for Automation, addressed to one running copy
        /// by process id. AppleScript can only name an app, and with two copies
        /// open (a test harness's Chrome beside yours) macOS picks one of them.
        private func script(pid: pid_t, _ body: String) -> String {
            """
            (() => {
            const US = String.fromCharCode(31)
            const RS = String.fromCharCode(30)
            const app = Application(\(pid))
            let out = ""
            \(body)
            return out
            })()
            """
        }

        /// A string literal for a script: urls come from outside, so everything is escaped.
        private static func literal(_ text: String) -> String {
            let data = try? JSONSerialization.data(withJSONObject: text, options: .fragmentsAllowed)
            return data.map { String(decoding: $0, as: UTF8.self) } ?? "\"\""
        }
    }
#endif
