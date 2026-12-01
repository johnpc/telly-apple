import Foundation

/// What a playlist fetch returned, beyond the body: the HTTP status, content
/// type, final URL (after redirects), byte count and wall time — everything the
/// typed failure mapping and the diagnostics report need. `status` is nil for
/// the in-process demo provider (there is no HTTP exchange to report).
struct PlaylistFetchResponse: Equatable {
    var text: String
    var status: Int?
    var contentType: String?
    var finalUrl: String?
    var bytes: Int
    var elapsedMs: Int

    init(text: String, status: Int? = 200, contentType: String? = nil, finalUrl: String? = nil,
         bytes: Int? = nil, elapsedMs: Int = 0) {
        self.text = text
        self.status = status
        self.contentType = contentType
        self.finalUrl = finalUrl
        self.bytes = bytes ?? text.utf8.count
        self.elapsedMs = elapsedMs
    }

    /// Whether the status is a success (2xx); a nil status (in-process) counts.
    var isSuccess: Bool { status.map { (200..<300).contains($0) } ?? true }
}

/// The playlist fetch seam every loader takes — the real ``HttpPlaylistFetcher``
/// or a test fake returning canned responses.
typealias PlaylistFetch = (String) async throws -> PlaylistFetchResponse
