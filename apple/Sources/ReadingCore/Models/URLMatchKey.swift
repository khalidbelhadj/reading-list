import Foundation

/// Whether two links are the same page, for matching items against the tabs
/// open in a browser: they are when their keys are equal. Looser than what
/// counts as a duplicate on save. The scheme, `www.`, a trailing slash, the
/// fragment and tracking parameters are dropped and the other parameters
/// sorted, while the parameters that pick the page (`?v=`, `?page=2`) stay.
/// YouTube's many shapes of one video come down to the video's id.
public enum URLMatchKey {
    /// The key, or nil for anything that is not a web page (`chrome://`, `about:blank`, a file).
    public static func of(_ link: String) -> String? {
        let trimmed = link.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let components = URLComponents(string: trimmed),
            let scheme = components.scheme?.lowercased(), scheme == "http" || scheme == "https",
            let fullHost = components.host?.lowercased(), !fullHost.isEmpty
        else { return nil }
        let host = fullHost.hasPrefix("www.") ? String(fullHost.dropFirst(4)) : fullHost
        var path = components.percentEncodedPath
        while path.hasSuffix("/") { path.removeLast() }
        if let video = youTubeVideo(host: host, path: path, query: components.queryItems ?? []) {
            return "youtube:" + video
        }
        let kept = (components.percentEncodedQueryItems ?? [])
            .filter { !isTracking($0.name) }
            .map { parameter in parameter.value.map { parameter.name + "=" + $0 } ?? parameter.name }
            .sorted()
        return host + path + (kept.isEmpty ? "" : "?" + kept.joined(separator: "&"))
    }

    /// Campaign and referrer parameters: they say how someone got to a page, not which page it is.
    private static let trackingNames: Set<String> = [
        "fbclid", "gclid", "gbraid", "wbraid", "msclkid", "igshid", "mkt_tok", "ref", "ref_src", "source", "si",
    ]

    private static func isTracking(_ name: String) -> Bool {
        let lowered = name.lowercased()
        return trackingNames.contains(lowered) || ["utm_", "mc_", "_hs"].contains { lowered.hasPrefix($0) }
    }

    private static let youTubeHosts: Set<String> = [
        "youtube.com", "m.youtube.com", "music.youtube.com", "youtube-nocookie.com",
    ]

    /// The video a YouTube link plays: watch pages, short links, Shorts, embeds and live pages.
    private static func youTubeVideo(host: String, path: String, query: [URLQueryItem]) -> String? {
        let parts = path.split(separator: "/").map(String.init)
        let candidate: String?
        if host == "youtu.be" {
            candidate = parts.first
        } else if youTubeHosts.contains(host) {
            if parts == ["watch"] {
                candidate = query.first { $0.name == "v" }?.value
            } else if parts.count >= 2, ["shorts", "embed", "live", "v"].contains(parts[0]) {
                candidate = parts[1]
            } else {
                candidate = nil
            }
        } else {
            candidate = nil
        }
        guard let candidate, candidate.count == 11,
            candidate.allSatisfy({ $0.isASCII && ($0.isLetter || $0.isNumber || $0 == "_" || $0 == "-") })
        else { return nil }
        return candidate
    }
}
