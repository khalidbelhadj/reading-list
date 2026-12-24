import Testing

@testable import ReadingCore

struct StickyFormatTests {
    private func sticky(_ text: String) -> String { "```sticky\n\(text)\n```" }

    @Test func notesWithoutOneHaveNone() {
        #expect(StickyFormat.current(in: nil) == nil)
        #expect(StickyFormat.current(in: "a sticky subject") == nil)
    }

    @Test func theLastOneCounts() {
        #expect(StickyFormat.current(in: "\(sticky("first"))\n\ntext\n\n\(sticky("second"))\n\nend") == "second")
    }

    @Test func anEmptyLastOneClearsIt() {
        #expect(StickyFormat.current(in: "\(sticky("first"))\n\n\(sticky(""))") == nil)
        #expect(StickyFormat.current(in: "```sticky\n```") == nil)
    }

    @Test func severalLinesReadAsOne() {
        #expect(StickyFormat.current(in: sticky("  one \n\ntwo")) == "one two")
    }

    @Test func onlyClosedTopLevelBlocksCount() {
        #expect(StickyFormat.current(in: "```sticky\nnever closed") == nil)
        #expect(StickyFormat.current(in: "````markdown\n\(sticky("example"))\n````") == nil)
        #expect(StickyFormat.current(in: "````card id=a\n\(sticky("example"))\n---\nb\n````") == nil)
        #expect(StickyFormat.current(in: "```stickynote\nx\n```") == nil)
    }

    @Test func aStickyIsNeverSplitByAMerge() {
        let merged = NotesMerge.merge(
            base: "a", mine: "a\n\n\(sticky("mine"))", theirs: "a\n\n\(sticky("theirs"))")
        #expect(merged.contains(sticky("mine")) && merged.contains(sticky("theirs")))
        #expect(StickyFormat.current(in: merged) == "theirs")
    }
}
