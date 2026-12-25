import SwiftUI

extension AttributedString {
    /// `text` with every occurrence of the words in `query`, ignoring case and
    /// accents, emphasised: full-strength colour, medium weight and a soft accent wash.
    public static func highlighting(_ text: String, matching query: String) -> AttributedString {
        var result = AttributedString(text)
        let terms = query.split(whereSeparator: \.isWhitespace).map(String.init).filter { !$0.isEmpty }
        for term in terms {
            var searchStart = result.startIndex
            while searchStart < result.endIndex,
                let range = result[searchStart...].range(of: term, options: [.caseInsensitive, .diacriticInsensitive])
            {
                result[range].foregroundColor = Theme.foreground
                result[range].backgroundColor = Theme.primary.opacity(0.16)
                searchStart = range.upperBound
            }
        }
        return result
    }
}
