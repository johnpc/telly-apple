import Foundation

/// WHY a playlist could not be loaded — one typed value instead of a bare
/// "couldn't load", so the wizard, the Settings refresh row and the diagnostics
/// report can all say what actually failed (DNS, TLS, ATS, HTTP 403, a stall,
/// an HTML login page instead of an M3U…). `Codable` so the last failure
/// persists per playlist (``PlaylistHealthStore``). Wording lives in `+Message`.
enum PlaylistLoadFailure: Error, Equatable, Codable {
    case invalidURL
    /// DNS / connect / offline — the host never answered.
    case unreachable
    case tls
    /// App Transport Security refused a plain `http://` URL.
    case insecureBlocked
    case httpStatus(Int)
    /// No bytes for the stall window (or the whole-resource bound); carries what
    /// had arrived so a huge playlist stalling mid-download is diagnosable.
    case timedOut(elapsedMs: Int, bytesReceived: Int)
    case emptyBody
    /// 200 OK but the body is not an M3U: no `#EXTM3U` header and no `#EXTINF`.
    case notAPlaylist(contentType: String?, firstLine: String)
    case noChannels
    /// Anything else the loading system reported, by description.
    case other(String)

    /// Maps a `URLError` code onto the typed failure.
    static func from(urlError code: URLError.Code, elapsedMs: Int = 0,
                     bytesReceived: Int = 0) -> PlaylistLoadFailure {
        switch code {
        case .badURL, .unsupportedURL:
            return .invalidURL
        case .cannotFindHost, .cannotConnectToHost, .dnsLookupFailed, .notConnectedToInternet,
             .networkConnectionLost, .internationalRoamingOff, .dataNotAllowed:
            return .unreachable
        case .secureConnectionFailed, .serverCertificateHasBadDate, .serverCertificateUntrusted,
             .serverCertificateHasUnknownRoot, .serverCertificateNotYetValid,
             .clientCertificateRejected, .clientCertificateRequired:
            return .tls
        case .appTransportSecurityRequiresSecureConnection:
            return .insecureBlocked
        case .timedOut:
            return .timedOut(elapsedMs: elapsedMs, bytesReceived: bytesReceived)
        default:
            return .other("URL error \(code.rawValue)")
        }
    }

    /// Lifts any thrown error: typed failures pass through, `URLError`s map by
    /// code, the loader's deadline becomes `timedOut`, an Xtream rejection is
    /// named, and anything else keeps its description.
    static func from(_ error: Error, elapsedMs: Int = 0, bytesReceived: Int = 0) -> PlaylistLoadFailure {
        if let typed = error as? PlaylistLoadFailure { return typed }
        if let url = error as? URLError {
            return from(urlError: url.code, elapsedMs: elapsedMs, bytesReceived: bytesReceived)
        }
        if error is TimeoutError { return .timedOut(elapsedMs: elapsedMs, bytesReceived: bytesReceived) }
        if error is XtreamError { return .other("Xtream login rejected (check username/password)") }
        return .other(String(describing: error))
    }
}
