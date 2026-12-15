import Foundation
import Testing

@testable import Features

@MainActor
struct YouTubeLinkTests {
    @Test func youTubeHostsGoToTheApp() throws {
        for link in [
            "https://www.youtube.com/watch?v=dQw4w9WgXcQ", "https://youtu.be/dQw4w9WgXcQ",
            "https://m.youtube.com/shorts/abc", "https://youtube.com/@channel",
        ] {
            #expect(AppModel.isYouTube(try #require(URL(string: link))), "\(link)")
        }
    }

    @Test func otherHostsStayInTheBrowser() throws {
        for link in ["https://notyoutube.com/watch", "https://example.com/youtube.com", "https://vimeo.com/1"] {
            #expect(!AppModel.isYouTube(try #require(URL(string: link))), "\(link)")
        }
    }
}
