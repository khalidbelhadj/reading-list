import Foundation
import Testing

@testable import DesignKit

/// Answers `https://<case>.icons.test` without a network, by the case's name.
private final class IconServer: URLProtocol {
    static let png = Data(
        base64Encoded:
            "iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==")

    override class func canInit(with request: URLRequest) -> Bool {
        request.url?.host?.hasSuffix(".icons.test") ?? false
    }

    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }
    override func stopLoading() {}

    override func startLoading() {
        guard let url = request.url, let host = url.host, let png = Self.png, !host.hasPrefix("offline") else {
            client?.urlProtocol(self, didFailWithError: URLError(.notConnectedToInternet))
            return
        }
        let isDrawable = host.hasPrefix("good")
        if let response = HTTPURLResponse(url: url, statusCode: 200, httpVersion: nil, headerFields: nil) {
            client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
        }
        client?.urlProtocol(self, didLoad: isDrawable ? png : Data("not an image".utf8))
        client?.urlProtocolDidFinishLoading(self)
    }
}

@MainActor
@Suite("Images")
struct ImageStoreTests {
    init() { URLProtocol.registerClass(IconServer.self) }

    private func source(_ name: String) throws -> URL {
        try #require(URL(string: "https://\(name).icons.test/\(UUID().uuidString)"))
    }

    @Test func aStoredIconComesBeforeTheHosts() {
        let sources = faviconURLs(stored: "https://a.com/icon.svg", url: "https://a.com/post").map(\.absoluteString)
        #expect(sources == ["https://a.com/icon.svg", "https://www.google.com/s2/favicons?domain=a.com&sz=64"])
        #expect(faviconURLs(url: "").isEmpty)
    }

    @Test func anIconThatCannotBeDrawnGivesWayToTheNext() async throws {
        let sources = [try source("broken"), try source("good")]
        let image = await ImageStore.refreshed(firstOf: sources)
        #expect(image != nil)
        #expect(ImageStore.inMemory(sources[1]) != nil)
    }

    @Test func aFailedFetchIsTriedAgainSoonAndAnAnswerIsNot() async throws {
        let offline = try source("offline")
        let broken = try source("broken")
        _ = await ImageStore.refreshed(firstOf: [offline, broken])
        #expect(ImageStore.nextFetch(offline).timeIntervalSinceNow <= 5)
        #expect(ImageStore.nextFetch(broken).timeIntervalSinceNow > 3000)
    }

    @Test func retriesSlowDownToAMinute() {
        #expect([1, 2, 3, 4, 5, 50].map(ImageStore.wait(afterFailures:)) == [5, 10, 20, 40, 60, 60])
    }
}
