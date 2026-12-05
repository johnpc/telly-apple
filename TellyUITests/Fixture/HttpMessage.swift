import Foundation

/// The slice of HTTP the fixture needs: the request line (method + path, query
/// dropped) once the head has fully arrived, and a response head renderer.
struct FixtureRequest: Equatable {
    let method: String
    let path: String

    /// nil until the blank line ending the head has been received.
    static func parse(_ data: Data) -> FixtureRequest? {
        guard let end = data.range(of: Data("\r\n\r\n".utf8)),
              let head = String(data: data[..<end.lowerBound], encoding: .utf8),
              let requestLine = head.split(separator: "\r\n").first else { return nil }
        let parts = requestLine.split(separator: " ")
        guard parts.count >= 2 else { return nil }
        let target = String(parts[1]).split(separator: "?", maxSplits: 1).first.map(String.init) ?? "/"
        return FixtureRequest(method: String(parts[0]), path: target.removingPercentEncoding ?? target)
    }
}

enum HttpHead {
    static let reasons: [Int: String] = [
        200: "OK", 302: "Found", 400: "Bad Request", 404: "Not Found", 500: "Internal Server Error",
        503: "Service Unavailable",
    ]

    /// `HTTP/1.1 <status> <reason>` + headers + the blank line. Every fixture response
    /// closes its connection, so `Connection: close` is always present.
    static func render(status: Int, headers: [(String, String)]) -> Data {
        var lines = ["HTTP/1.1 \(status) \(reasons[status] ?? "Unknown")"]
        lines += headers.map { "\($0.0): \($0.1)" }
        lines.append("Connection: close")
        return Data((lines.joined(separator: "\r\n") + "\r\n\r\n").utf8)
    }
}
