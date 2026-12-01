import Foundation

/// Fetches an EPG document over the network and turns raw bytes into an
/// `XmltvDocument`. The single real-I/O seam — the `data` closure — is injected
/// so the fetch/decompress/parse pipeline stays testable with a fake payload.
/// Unlike `HttpPlaylistFetcher` (which returns `String`, lossy for binary
/// gzip/xz guides) this keeps the bytes as `Data` all the way to `decompress`.
struct EpgDownloader {
    /// Real network fetch (with the user's `User-Agent`); not exercised by tests.
    var data: (URL) async throws -> Data = { url in
        var request = URLRequest(url: url)
        request.setValue(UserAgentSetting.resolve(for: nil, store: UserDefaults.standard),
                         forHTTPHeaderField: "User-Agent")
        let (bytes, _) = try await URLSession.shared.data(for: request)
        return bytes
    }

    /// The clock the in-process demo guide is generated around (injectable).
    var now: () -> Int = { Int(Date().timeIntervalSince1970 * 1_000) }

    /// Fetches `epgUrl`, transparently decompresses (gzip/xz/plain), and parses.
    /// The built-in demo guide is generated in-process instead of fetched.
    func download(epgUrl: String) async throws -> XmltvDocument {
        if DemoContent.isEpgUrl(epgUrl) { return DemoEpg.document(nowMs: now()) }
        guard let url = URL(string: epgUrl) else { throw URLError(.badURL) }
        return XmltvParser.parse(CompressedXmltv.decompress(try await data(url)))
    }
}
