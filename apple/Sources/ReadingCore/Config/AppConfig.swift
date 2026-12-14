import Foundation

/// Where the app talks to: the Supabase project and the web app's API. Read
/// from the environment (`RL_*`, which the dev scripts set) with Info.plist
/// keys as the fallback for a packaged build.
public struct AppConfig: Sendable, Equatable {
    public let supabaseURL: URL
    public let supabaseAnonKey: String
    /// The web app, which serves the HTTP API.
    public let apiBase: URL
    /// The app's URL scheme, for the sign-in round trip.
    public let urlScheme: String

    public init(supabaseURL: URL, supabaseAnonKey: String, apiBase: URL, urlScheme: String) {
        self.supabaseURL = supabaseURL
        self.supabaseAnonKey = supabaseAnonKey
        self.apiBase = apiBase
        self.urlScheme = urlScheme
    }

    /// From the running process; nil when a required value is missing.
    public static func load(
        environment: [String: String] = ProcessInfo.processInfo.environment,
        info: [String: Any] = Bundle.main.infoDictionary ?? [:]
    ) -> AppConfig? {
        func value(_ environmentKey: String, _ plistKey: String) -> String? {
            let raw = environment[environmentKey] ?? (info[plistKey] as? String)
            return raw?.isEmpty == false ? raw : nil
        }
        guard let url = value("RL_SUPABASE_URL", "RLSupabaseURL").flatMap(URL.init(string:)),
            let key = value("RL_SUPABASE_ANON_KEY", "RLSupabaseAnonKey"),
            let api = value("RL_API_BASE", "RLAPIBase").flatMap(URL.init(string:)),
            let scheme = value("RL_URL_SCHEME", "RLURLScheme")
        else { return nil }
        return AppConfig(supabaseURL: url, supabaseAnonKey: key, apiBase: api, urlScheme: scheme)
    }

    /// Where Supabase sends the browser back after Google.
    public var authCallbackURL: URL { URL(string: "\(urlScheme)://auth/callback") ?? supabaseURL }

    /// The local development stack, where email sign-in is allowed: this
    /// machine, or a Mac on the same network (a phone build reaches the
    /// stack by the Mac's Bonjour name or private address).
    public var isLocal: Bool {
        let host = supabaseURL.host ?? ""
        if host == "localhost" || host == "127.0.0.1" || host.hasSuffix(".local") { return true }
        let parts = host.split(separator: ".").compactMap { Int($0) }
        guard parts.count == 4, let first = parts.first, let second = parts.dropFirst().first else { return false }
        return first == 10 || (first == 192 && second == 168) || (first == 172 && (16...31).contains(second))
    }

    /// Just the URL scheme, for processes that only build deep links
    /// (widgets): the plist key or environment, else the build's default.
    public static func urlScheme(
        environment: [String: String] = ProcessInfo.processInfo.environment,
        info: [String: Any] = Bundle.main.infoDictionary ?? [:]
    ) -> String {
        if let scheme = environment["RL_URL_SCHEME"] ?? (info["RLURLScheme"] as? String), !scheme.isEmpty {
            return scheme
        }
        #if DEBUG
            return "readinglist-app-dev"
        #else
            return "readinglist-app"
        #endif
    }
}
