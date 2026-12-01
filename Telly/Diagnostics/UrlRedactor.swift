import Foundation

/// Strips credentials out of provider URLs before they land in a report that a
/// user will paste into a bug tracker: `user:pass@` userinfo, the usual
/// credential query parameters (`username=`, `password=`, tokens…) and the
/// Xtream path creds (`/live/{user}/{pass}/123.ts`, `/{user}/{pass}/123`). The
/// scheme, host, port and path SHAPE survive so the report stays diagnosable.
enum UrlRedactor {
    static let mask = "***"
    static let sensitiveKeys: Set<String> = [
        "username", "password", "user", "pass", "pwd", "passwd", "token", "key", "apikey",
        "api_key", "auth", "login", "u", "p", "sid", "session", "secret",
    ]
    private static let credentialPaths: Set<String> = ["live", "movie", "series", "timeshift"]
    private static let urlPattern = try! NSRegularExpression(pattern: #"https?://[^\s"']+"#)
    private static let rawQueryPattern = try! NSRegularExpression(
        pattern: #"(?i)\b(username|password|user|pass|pwd|passwd|token|key|apikey|api_key|auth|login|secret)=[^&\s]*"#)

    static func redact(_ url: String) -> String {
        guard var components = URLComponents(string: url) else { return redactRaw(url) }
        components.user = nil
        components.password = nil
        components.queryItems = components.queryItems?.map {
            sensitiveKeys.contains($0.name.lowercased()) ? URLQueryItem(name: $0.name, value: mask) : $0
        }
        components.path = redactPath(components.path)
        return components.string ?? redactRaw(url)
    }

    /// Masks the two credential segments of an Xtream stream path.
    static func redactPath(_ path: String) -> String {
        var segments = path.split(separator: "/", omittingEmptySubsequences: false).map(String.init)
        if let index = segments.firstIndex(where: { credentialPaths.contains($0.lowercased()) }),
           index + 2 < segments.count {
            segments[index + 1] = mask
            segments[index + 2] = mask
        } else if segments.count == 4, looksLikeStreamId(segments[3]) {
            segments[1] = mask
            segments[2] = mask
        }
        return segments.joined(separator: "/")
    }

    /// Redacts every URL embedded in free text (an `#EXTINF` line, a stream URL list).
    static func redactText(_ text: String) -> String {
        var result = text
        for match in urlPattern.matches(in: text, range: NSRange(text.startIndex..., in: text)).reversed() {
            guard let range = Range(match.range, in: text) else { continue }
            result.replaceSubrange(range, with: redact(String(text[range])))
        }
        return result
    }

    /// Fallback for strings `URLComponents` rejects (e.g. `{utc}` templates).
    private static func redactRaw(_ url: String) -> String {
        rawQueryPattern.stringByReplacingMatches(in: url, range: NSRange(url.startIndex..., in: url),
                                                 withTemplate: "$1=\(mask)")
    }

    /// `123`, `123.ts`, `123.m3u8` — the last segment of a bare Xtream stream path.
    private static func looksLikeStreamId(_ segment: String) -> Bool {
        let stem = segment.split(separator: ".", maxSplits: 1).first.map(String.init) ?? segment
        return !stem.isEmpty && stem.allSatisfy(\.isNumber)
    }
}
