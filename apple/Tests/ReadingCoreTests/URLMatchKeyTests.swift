import ReadingCore
import Testing

/// Over-matching would show the wrong item as open; under-matching means the
/// tab you are looking at never shows up.
struct URLMatchKeyTests {
    private func key(_ link: String) -> String? { URLMatchKey.of(link) }

    @Test func schemeWwwTrailingSlashAndFragmentDoNotMatter() {
        let base = key("https://example.com/post")
        #expect(base != nil)
        #expect(key("http://www.example.com/post/") == base)
        #expect(key("https://example.com/post#section") == base)
        #expect(key("https://EXAMPLE.com/post") == base)
    }

    @Test func trackingParametersGoAndMeaningfulOnesStay() {
        #expect(key("https://example.com/a?utm_source=news&gclid=x") == key("https://example.com/a"))
        #expect(key("https://example.com/a?page=2") != key("https://example.com/a"))
    }

    @Test func parameterOrderDoesNotMatter() {
        #expect(key("https://example.com/a?b=2&a=1") == key("https://example.com/a?a=1&b=2"))
    }

    @Test func differentPagesStayDifferent() {
        #expect(key("https://example.com/a") != key("https://example.com/b"))
        #expect(key("https://example.com/a") != key("https://other.com/a"))
        #expect(key("https://example.com/A") != key("https://example.com/a"))
    }

    @Test func youTubeShapesComeDownToTheVideo() {
        let video = key("https://www.youtube.com/watch?v=dQw4w9WgXcQ")
        #expect(video == "youtube:dQw4w9WgXcQ")
        for link in [
            "https://youtu.be/dQw4w9WgXcQ", "https://youtu.be/dQw4w9WgXcQ?si=abc",
            "https://www.youtube.com/embed/dQw4w9WgXcQ", "https://www.youtube.com/shorts/dQw4w9WgXcQ",
            "https://m.youtube.com/watch?v=dQw4w9WgXcQ&t=42", "https://www.youtube.com/watch?v=dQw4w9WgXcQ&list=PL1",
        ] {
            #expect(key(link) == video, "\(link)")
        }
        #expect(key("https://www.youtube.com/watch?v=oHg5SJYRHA0") != video)
        #expect(key("https://www.youtube.com/@channel") == "youtube.com/@channel")
    }

    @Test func onlyWebPagesHaveKeys() {
        for link in [
            "chrome://newtab", "about:blank", "file:///Users/me/notes.pdf", "   ", "not a url", "missing value",
        ] {
            #expect(key(link) == nil, "\(link)")
        }
    }
}
