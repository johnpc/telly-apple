import Testing
import Foundation
@testable import Telly

/// The typed load failure: URL-error mapping, error lifting (typed / URLError /
/// timeout / Xtream / other), the one-line wording, and Codable round-trips so
/// the health record can persist it.
struct PlaylistLoadFailureTests {
    @Test func urlErrorCodesMapToTypedCauses() {
        #expect(PlaylistLoadFailure.from(urlError: .badURL) == .invalidURL)
        #expect(PlaylistLoadFailure.from(urlError: .cannotFindHost) == .unreachable)
        #expect(PlaylistLoadFailure.from(urlError: .notConnectedToInternet) == .unreachable)
        #expect(PlaylistLoadFailure.from(urlError: .serverCertificateUntrusted) == .tls)
        #expect(PlaylistLoadFailure.from(urlError: .appTransportSecurityRequiresSecureConnection) == .insecureBlocked)
        #expect(PlaylistLoadFailure.from(urlError: .timedOut, elapsedMs: 25_000, bytesReceived: 4_096)
            == .timedOut(elapsedMs: 25_000, bytesReceived: 4_096))
        #expect(PlaylistLoadFailure.from(urlError: .badServerResponse) == .other("URL error -1011"))
    }

    @Test func liftingKeepsTypedPassesUrlErrorsAndNamesTheRest() {
        struct Boom: Error {}
        #expect(PlaylistLoadFailure.from(PlaylistLoadFailure.httpStatus(403)) == .httpStatus(403))
        #expect(PlaylistLoadFailure.from(URLError(.dnsLookupFailed)) == .unreachable)
        #expect(PlaylistLoadFailure.from(TimeoutError(), elapsedMs: 300_000, bytesReceived: 7)
            == .timedOut(elapsedMs: 300_000, bytesReceived: 7))
        #expect(PlaylistLoadFailure.from(XtreamError.unauthorized)
            == .other("Xtream login rejected (check username/password)"))
        #expect(PlaylistLoadFailure.from(Boom()) == .other("Boom()"))
    }

    @Test func messagesAreOneLineAndSpecific() {
        #expect(PlaylistLoadFailure.httpStatus(403).message == "HTTP 403 (access denied — check username/password)")
        #expect(PlaylistLoadFailure.httpStatus(404).message == "HTTP 404 (not found)")
        #expect(PlaylistLoadFailure.httpStatus(429).message == "HTTP 429 (too many requests — try again later)")
        #expect(PlaylistLoadFailure.httpStatus(503).message == "HTTP 503 (server error)")
        #expect(PlaylistLoadFailure.httpStatus(302).message == "HTTP 302")
        #expect(PlaylistLoadFailure.timedOut(elapsedMs: 25_400, bytesReceived: 1_024).message
            == "Timed out after 25 s (1024 bytes received)")
        #expect(PlaylistLoadFailure.notAPlaylist(contentType: "text/html", firstLine: "<html>").message
            == "Not an M3U playlist (text/html): <html>")
        #expect(PlaylistLoadFailure.notAPlaylist(contentType: nil, firstLine: "x").message
            == "Not an M3U playlist (unknown type): x")
        #expect(PlaylistLoadFailure.insecureBlocked.message == "Plain http:// URL blocked by App Transport Security")
        #expect(PlaylistLoadFailure.emptyBody.message == "The server returned an empty response")
        #expect(PlaylistLoadFailure.invalidURL.message == "Enter a valid http(s) URL")
        #expect(PlaylistLoadFailure.other("boom").message == "boom")
        for failure in [PlaylistLoadFailure.tls, .unreachable, .noChannels] {
            #expect(!failure.message.contains("\n") && !failure.message.isEmpty)
        }
    }

    @Test func codableRoundTripsEveryPayloadCase() throws {
        let cases: [PlaylistLoadFailure] = [
            .invalidURL, .unreachable, .tls, .insecureBlocked, .httpStatus(500),
            .timedOut(elapsedMs: 1, bytesReceived: 2), .emptyBody,
            .notAPlaylist(contentType: "text/html", firstLine: "<!doctype html>"), .noChannels, .other("x"),
        ]
        for failure in cases {
            let data = try JSONEncoder().encode(failure)
            #expect(try JSONDecoder().decode(PlaylistLoadFailure.self, from: data) == failure)
        }
    }
}
