import Foundation

/// Postgres timestamps come back with microseconds, a "+00" zone and (from
/// the API, which passes the database's text through) sometimes a space
/// instead of the "T". Foundation's parser takes strict ISO 8601 with at most
/// milliseconds, so odd shapes are normalised first. The local database
/// stores the strict form written by `format`.
enum Timestamps {
    // Foundation's date formatters are thread-safe; the checker cannot see that.
    nonisolated(unsafe) private static let fractional: ISO8601DateFormatter = {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return formatter
    }()
    nonisolated(unsafe) private static let plain: ISO8601DateFormatter = {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime]
        return formatter
    }()

    static func parse(_ raw: String) -> Date? {
        if let fast = fractional.date(from: raw) { return fast }
        var text = raw
        if text.count > 10, text[text.index(text.startIndex, offsetBy: 10)] == " " {
            let index = text.index(text.startIndex, offsetBy: 10)
            text.replaceSubrange(index...index, with: "T")
        }
        if let range = text.range(of: #"\.\d+"#, options: .regularExpression) {
            let digits = text[range].dropFirst()
            text.replaceSubrange(range, with: "." + digits.prefix(3).padding(toLength: 3, withPad: "0", startingAt: 0))
        }
        if text.hasSuffix("+00") { text += ":00" }
        return fractional.date(from: text) ?? plain.date(from: text)
    }

    static func format(_ date: Date) -> String {
        fractional.string(from: date)
    }

    /// Whole milliseconds, which is all the database keeps.
    static func rounded(_ date: Date) -> Date {
        Date(timeIntervalSince1970: (date.timeIntervalSince1970 * 1000).rounded() / 1000)
    }
}
