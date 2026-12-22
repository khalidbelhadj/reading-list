#if os(macOS)
    import Foundation

    /// A browser whose tabs the app can read, through its AppleScript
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

        /// Prints one record per tab: its handle, then its url. Each window's
        /// ids and urls are fetched as two lists, two Apple Events a window
        /// rather than two a tab. Chrome's incognito windows are skipped;
        /// Safari has no flag for its private windows.
        ///
        /// Every script is addressed by bundle id and only ever run while that
        /// browser is running: `tell application` launches one that is not.
        var listScript: String {
            switch self {
            case .safari:
                script(
                    """
                    repeat with w in windows
                      try
                        set urls to URL of tabs of w
                        repeat with u in urls
                          set out to out & (u as text) & US & (u as text) & RS
                        end repeat
                      end try
                    end repeat
                    """)
            default:
                // A Chrome tab id is not a plain integer: compared bare it never
                // equals anything. Coerce it to text, here and in the focus script.
                script(
                    """
                    repeat with w in windows
                      set skip to false
                      try
                        if (mode of w) is "incognito" then set skip to true
                      end try
                      if not skip then
                        set ids to id of tabs of w
                        set urls to URL of tabs of w
                        repeat with i from 1 to count of ids
                          set out to out & ((item i of ids) as text) & US & (item i of urls) & RS
                        end repeat
                      end if
                    end repeat
                    """)
            }
        }

        /// Brings the tab forward and the browser with it; prints `true`, or
        /// `false` when the tab has gone. Safari tabs have no stable id, so they
        /// are found by url, which is what they were matched on anyway.
        func focusScript(handle: String) -> String? {
            switch self {
            case .safari:
                return script(
                    """
                    repeat with w in windows
                      try
                        set urls to URL of tabs of w
                        repeat with i from 1 to count of urls
                          if ((item i of urls) as text) is \(Self.quoted(handle)) then
                            set current tab of w to tab i of w
                            set index of w to 1
                            activate
                            return "true"
                          end if
                        end repeat
                      end try
                    end repeat
                    """)
            default:
                guard !handle.isEmpty, handle.allSatisfy(\.isNumber) else { return nil }
                return script(
                    """
                    repeat with w in windows
                      set ids to id of tabs of w
                      repeat with i from 1 to count of ids
                        if ((item i of ids) as text) is "\(handle)" then
                          set active tab index of w to i
                          set index of w to 1
                          activate
                          return "true"
                        end if
                      end repeat
                    end repeat
                    """)
            }
        }

        static let unitSeparator: Character = "\u{1F}"
        static let recordSeparator: Character = "\u{1E}"

        /// The body wrapped in the browser's `tell` and a timeout, so a busy
        /// browser fails the read instead of holding it.
        private func script(_ body: String) -> String {
            """
            set US to character id 31
            set RS to character id 30
            set out to ""
            with timeout of 3 seconds
              tell application id "\(bundleIdentifier)"
            \(body)
              end tell
            end timeout
            return out
            """
        }

        /// A string literal for a script: urls come from outside, so quotes and backslashes are escaped.
        private static func quoted(_ text: String) -> String {
            let escaped = text.filter { !$0.isNewline }
                .replacingOccurrences(of: "\\", with: "\\\\")
                .replacingOccurrences(of: "\"", with: "\\\"")
            return "\"" + escaped + "\""
        }
    }
#endif
