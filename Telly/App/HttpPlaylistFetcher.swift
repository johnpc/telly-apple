import Foundation

/// Fetches a playlist (or Xtream JSON) over http(s) — the single piece of real
/// networking glue behind the ``PlaylistFetch`` seam. Two bounds: a 25 s IDLE
/// timeout (no bytes for that long fails the request — the stall case) and a
/// generous whole-resource bound, because a tens-of-MB Xtream playlist on a slow
/// link legitimately takes minutes (the old 25 s resource cap aborted those
/// mid-download). The body is streamed so a timeout can report what arrived.
/// Non-2xx statuses and `URLError`s surface as a typed ``PlaylistLoadFailure``.
enum HttpPlaylistFetcher {
    /// Seconds without any bytes before the request fails (stall window).
    static let requestTimeoutSeconds: TimeInterval = 25
    /// Seconds the whole download may take.
    static let resourceTimeoutSeconds: TimeInterval = 300

    private static let session: URLSession = {
        let config = URLSessionConfiguration.default
        config.timeoutIntervalForRequest = requestTimeoutSeconds
        config.timeoutIntervalForResource = resourceTimeoutSeconds
        config.waitsForConnectivity = false
        return URLSession(configuration: config)
    }()

    /// Body-only fetch for callers that want text (the Xtream client, seeds).
    static func fetch(_ text: String) async throws -> String {
        let response = try await fetchResponse(text)
        guard response.isSuccess else { throw PlaylistLoadFailure.httpStatus(response.status ?? 0) }
        return response.text
    }

    /// Fetches `text`; the built-in demo playlist is served in-process, every
    /// other URL goes over the network with the resolved `User-Agent`.
    static func fetchResponse(_ text: String) async throws -> PlaylistFetchResponse {
        if let demo = DemoContent.playlistText(for: text) {
            return PlaylistFetchResponse(text: demo, status: nil, contentType: "in-process demo")
        }
        guard let url = URL(string: text), url.scheme != nil else { throw PlaylistLoadFailure.invalidURL }
        var request = URLRequest(url: url)
        request.setValue(UserAgentSetting.resolve(for: text, store: UserDefaults.standard),
                         forHTTPHeaderField: "User-Agent")
        let started = Date()
        var data = Data()
        do {
            let (bytes, response) = try await session.bytes(for: request)
            for try await byte in bytes { data.append(byte) }
            return Self.response(data, response, elapsedMs: Self.elapsedMs(since: started))
        } catch let error as URLError {
            throw PlaylistLoadFailure.from(urlError: error.code, elapsedMs: Self.elapsedMs(since: started),
                                           bytesReceived: data.count)
        }
    }

    /// Pure assembly of the response facts from the received bytes + headers.
    static func response(_ data: Data, _ response: URLResponse, elapsedMs: Int) -> PlaylistFetchResponse {
        let http = response as? HTTPURLResponse
        return PlaylistFetchResponse(
            text: String(decoding: data, as: UTF8.self), status: http?.statusCode,
            contentType: http?.value(forHTTPHeaderField: "Content-Type"),
            finalUrl: response.url?.absoluteString, bytes: data.count, elapsedMs: elapsedMs)
    }

    private static func elapsedMs(since started: Date) -> Int {
        Int(Date().timeIntervalSince(started) * 1_000)
    }
}
