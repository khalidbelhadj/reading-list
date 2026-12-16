import DesignKit
import Foundation
import Testing

@MainActor
struct YouTubeLinkTests {
    @Test func youTubeHostsGoToTheApp() throws {
        for link in [
            "https://www.youtube.com/watch?v=dQw4w9WgXcQ", "https://youtu.be/dQw4w9WgXcQ",
            "https://m.youtube.com/shorts/abc", "https://youtube.com/@channel",
        ] {
            #expect(isYouTubeLink(try #require(URL(string: link))), "\(link)")
        }
    }

    @Test func otherHostsStayInTheBrowser() throws {
        for link in ["https://notyoutube.com/watch", "https://example.com/youtube.com", "https://vimeo.com/1"] {
            #expect(!isYouTubeLink(try #require(URL(string: link))), "\(link)")
        }
    }

    @Test func videosHaveThumbnailsSharpestFirst() {
        let thumbnails = youtubeThumbnailURLs("https://youtu.be/dQw4w9WgXcQ").map(\.absoluteString)
        #expect(thumbnails.first == "https://i.ytimg.com/vi/dQw4w9WgXcQ/maxresdefault.jpg")
        #expect(youtubeThumbnailURLs("https://youtube.com/@channel").isEmpty)
    }
}
