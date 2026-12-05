import Foundation

/// What the connection should do for one request, decided purely from the path
/// and the cross-connection state; the ``FixtureStreamer`` performs it.
enum FixturePlan: Equatable {
    case text(status: Int, type: String, body: Data)
    case redirect(location: String)
    /// Progressive MPEG-TS through the profile's pacing / stall / drop / dead rules.
    case stream(profile: FaultProfile, body: Data, contentType: String)
    /// One HLS segment (sized, paced if the profile paces).
    case segment(profile: FaultProfile, body: Data)
}

/// The reference server's routes (`tools/iffy-stream/server.py`): `/reset`, and
/// `/iffy/<profile>/{stream.ts | index.m3u8 | seg-<n>.ts}`. Unknown paths 404,
/// malformed profiles 400 — never a silent happy path.
struct FixtureRouter {
    static let tsType = "video/mp2t"

    let source: FixtureSource
    let state: FixtureState
    let baseUrl: String

    func plan(for request: FixtureRequest) -> FixturePlan {
        state.note("\(request.method) \(request.path)")
        if request.path == "/reset" { state.reset(); return text(200, "text/plain", "reset\n") }
        let parts = request.path.split(separator: "/", omittingEmptySubsequences: false).map(String.init)
        guard parts.count == 4, parts[1] == "iffy" else { return text(404, "text/plain", "not found\n") }
        do {
            return serve(try FaultProfile.parse(parts[2]), name: parts[3])
        } catch let error as FaultProfile.ParseError {
            return text(400, "text/plain", error.message + "\n")
        } catch {
            return text(500, "text/plain", "\(error)\n")
        }
    }

    private func serve(_ profile: FaultProfile, name: String) -> FixturePlan {
        let key = "\(profile.text)/\(name)"
        if profile.has("fail-first"), state.shouldFail(key, n: Int(profile.num("fail-first", "n"))) {
            return text(Int(profile.num("fail-first", "status")), "text/plain", "fail-first\n")
        }
        if profile.has("redirect"), name == "stream.ts" { return redirect(profile) }
        if name == "index.m3u8" { return playlist(profile) }
        if name.hasPrefix("seg-"), name.hasSuffix(".ts"), let seq = Int(name.dropFirst(4).dropLast(3)) {
            return segment(profile, seq: seq)
        }
        if name == "stream.ts" { return stream(profile) }
        return text(404, "text/plain", "not found\n")
    }

    private func redirect(_ profile: FaultProfile) -> FixturePlan {
        let hops = Int(profile.num("redirect", "hops"))
        let rest = hops <= 1 ? profile.without("redirect")
            : profile.text.replacingOccurrences(of: "hops=\(hops)", with: "hops=\(hops - 1)")
        // The same loopback listener stands in for the reference server's second
        // listener; `scheme` cannot change on a plain-HTTP-only fixture.
        return .redirect(location: "\(baseUrl)iffy/\(rest)/stream.ts")
    }

    private func stream(_ profile: FaultProfile) -> FixturePlan {
        if profile.has("eof") { return .text(status: 200, type: Self.tsType, body: Data()) }
        let type = profile.has("wrong-type") ? profile.text("wrong-type", "type") : Self.tsType
        let offset = profile.has("unaligned") ? Int(profile.num("unaligned", "offset")) : 0
        return .stream(profile: profile, body: source.data.subdata(in: offset..<source.data.count), contentType: type)
    }

    private func playlist(_ profile: FaultProfile) -> FixturePlan {
        let elapsed = FixtureHls.staleAdjusted(state.hlsElapsed(profile.text), profile: profile)
        return text(200, "application/vnd.apple.mpegurl", FixtureHls.mediaPlaylist(source, elapsed: elapsed))
    }

    private func segment(_ profile: FaultProfile, seq: Int) -> FixturePlan {
        if profile.has("hls-404"), seq == Int(profile.num("hls-404", "seq")),
           state.shouldFail("\(profile.text)/seg-\(seq)", n: 1) {
            return text(404, "text/plain", "hls-404\n")
        }
        return .segment(profile: profile, body: source.segment(seq))
    }

    private func text(_ status: Int, _ type: String, _ body: String) -> FixturePlan {
        .text(status: status, type: type, body: Data(body.utf8))
    }
}
