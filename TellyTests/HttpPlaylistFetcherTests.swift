import Testing
import Foundation
@testable import Telly

/// The fetcher's pure parts: the response assembly from bytes + headers, the
/// malformed-URL rejection, the text convenience over the demo, and the two
/// timeout bounds (a 25 s stall window inside a generous whole-resource bound).
struct HttpPlaylistFetcherTests {
    @Test func responseAssemblesStatusContentTypeFinalUrlAndBytes() throws {
        let url = try #require(URL(string: "http://host/final.m3u"))
        let http = try #require(HTTPURLResponse(url: url, statusCode: 403, httpVersion: nil,
                                                headerFields: ["Content-Type": "text/html"]))
        let response = HttpPlaylistFetcher.response(Data("denied".utf8), http, elapsedMs: 42)
        #expect(response == PlaylistFetchResponse(text: "denied", status: 403, contentType: "text/html",
                                                   finalUrl: "http://host/final.m3u", bytes: 6, elapsedMs: 42))
        #expect(!response.isSuccess)
    }

    @Test func nonHttpResponseHasNoStatus() throws {
        let url = try #require(URL(string: "file:///tmp/x.m3u"))
        let response = HttpPlaylistFetcher.response(Data(), URLResponse(url: url, mimeType: nil,
                                                                        expectedContentLength: 0, textEncodingName: nil),
                                                    elapsedMs: 0)
        #expect(response.status == nil && response.isSuccess && response.bytes == 0)
    }

    @Test func malformedUrlIsTheTypedInvalidUrl() async {
        await #expect(throws: PlaylistLoadFailure.invalidURL) {
            try await HttpPlaylistFetcher.fetchResponse("not a url")
        }
    }

    @Test func textFetchServesTheDemoInProcess() async throws {
        #expect(try await HttpPlaylistFetcher.fetch(DemoContent.playlistUrl) == DemoContent.m3u)
    }

    @Test func stallWindowIsShortAndResourceBoundIsGenerous() {
        #expect(HttpPlaylistFetcher.requestTimeoutSeconds == 25)
        #expect(HttpPlaylistFetcher.resourceTimeoutSeconds >= 240)
        #expect(Double(AddPlaylistModel.fetchTimeoutMs) / 1_000 >= HttpPlaylistFetcher.resourceTimeoutSeconds)
    }

    @Test func fetchResponseDefaultsBytesToTheUtf8Length() {
        #expect(PlaylistFetchResponse(text: "héllo").bytes == 6)
        #expect(PlaylistFetchResponse(text: "x", status: 204).isSuccess)
        #expect(PlaylistFetchResponse(text: "x", status: 301).isSuccess == false)
    }
}
