import Testing

@testable import DesignKit

@Suite("Read-only markdown")
struct MarkdownBreakTests {
    /// Card backs written as "tag = …\" lines showed the backslash and ran on.
    @Test func aTrailingBackslashBreaksTheLine() {
        #expect(MarkdownParser.joinParagraph(["tag = label\\", "flags = notes"]) == "tag = label\nflags = notes")
        #expect(MarkdownParser.joinParagraph(["one", "two"]) == "one two")
        #expect(MarkdownParser.joinParagraph(["ends\\"]) == "ends\\")
    }
}
