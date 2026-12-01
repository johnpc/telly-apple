import Foundation

/// The one-line, user-facing wording for each ``PlaylistLoadFailure`` — shown
/// under the wizard's URL field, in the Settings refresh row ("Couldn’t update
/// playlist: HTTP 403") and in the diagnostics report. Pure and unit-tested.
extension PlaylistLoadFailure {
    var message: String {
        switch self {
        case .invalidURL: return "Enter a valid http(s) URL"
        case .unreachable: return "Couldn’t reach the server (DNS or connection failed)"
        case .tls: return "Secure connection failed (TLS certificate problem)"
        case .insecureBlocked: return "Plain http:// URL blocked by App Transport Security"
        case let .httpStatus(code): return "HTTP \(code)\(Self.reason(code))"
        case let .timedOut(elapsedMs, bytes):
            return "Timed out after \(elapsedMs / 1_000) s (\(bytes) bytes received)"
        case .emptyBody: return "The server returned an empty response"
        case let .notAPlaylist(contentType, firstLine):
            return "Not an M3U playlist (\(contentType ?? "unknown type")): \(firstLine)"
        case .noChannels: return "The playlist has no channels"
        case let .other(text): return text
        }
    }

    /// A short hint for the HTTP statuses providers commonly answer with.
    private static func reason(_ code: Int) -> String {
        switch code {
        case 401, 403: return " (access denied — check username/password)"
        case 404: return " (not found)"
        case 429: return " (too many requests — try again later)"
        case 500...599: return " (server error)"
        default: return ""
        }
    }
}
