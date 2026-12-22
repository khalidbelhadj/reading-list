import Foundation

/// Turns what was typed or pasted into a link to save: an http(s) url, or a
/// bare "example.com/page" given https.
public enum LinkText {
    public static func url(from text: String) -> URL? {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, !trimmed.contains(where: \.isWhitespace) else { return nil }
        if let url = URL(string: trimmed), let scheme = url.scheme?.lowercased(), ["http", "https"].contains(scheme),
            url.host?.isEmpty == false
        {
            return url
        }
        guard trimmed.contains("."), !trimmed.contains("://") else { return nil }
        return URL(string: "https://" + trimmed).flatMap { $0.host?.contains(".") == true ? $0 : nil }
    }
}
