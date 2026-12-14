import Foundation

/// Markdown reduced to the words, for places that cannot draw it (widgets,
/// Lock Screen, Siri): emphasis marks, code ticks, math dollars, heading
/// hashes and link syntax go; link text stays.
public enum PlainText {
    public static func of(_ markdown: String) -> String {
        var text = markdown
        text = text.replacingOccurrences(of: #"!?\[([^\]]*)\]\([^)]*\)"#, with: "$1", options: .regularExpression)
        text = text.replacingOccurrences(of: #"(?m)^\s{0,3}(#{1,6}|[-*+>])\s+"#, with: "", options: .regularExpression)
        text = text.replacingOccurrences(of: #"[*_`$]+"#, with: "", options: .regularExpression)
        text = text.replacingOccurrences(of: #"\s+"#, with: " ", options: .regularExpression)
        return text.trimmingCharacters(in: .whitespacesAndNewlines)
    }
}
