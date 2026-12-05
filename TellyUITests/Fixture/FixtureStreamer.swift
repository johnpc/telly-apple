import Foundation

/// Performs a ``FixturePlan`` on one connection — the reference server's
/// `serve_stream` / `pace` / `serve_segment`, byte for byte: a preroll burst,
/// then 100 ms ticks at `rate` × real time (throttled during a `slow-ramp`), a
/// `stall` that sleeps on the SAME connection and resumes where it left off, a
/// `drop` (FIN) or `reset` (RST) at `at` seconds, `dead` headers with no body.
struct FixtureStreamer {
    static let tick = 0.1

    let writer: FixtureWriter
    let source: FixtureSource

    func run(_ plan: FixturePlan) {
        switch plan {
        case let .text(status, type, body):
            writer.write(HttpHead.render(status: status, headers: [("Content-Type", type), ("Content-Length", "\(body.count)"),
                                                                   ("Cache-Control", "no-cache")]) + body)
            writer.close()
        case let .redirect(location):
            writer.write(HttpHead.render(status: 302, headers: [("Location", location), ("Content-Length", "0")]))
            writer.close()
        case let .stream(profile, body, type):
            stream(profile, body: body, contentType: type)
        case let .segment(profile, body):
            writer.write(HttpHead.render(status: 200, headers: [("Content-Type", FixtureRouter.tsType),
                                                                ("Content-Length", "\(body.count)")]))
            if profile.isPaced { pace(profile, body) } else { writer.write(body); writer.close() }
        }
    }

    private func stream(_ profile: FaultProfile, body: Data, contentType: String) {
        if profile.has("slow-ttfb") { Thread.sleep(forTimeInterval: profile.num("slow-ttfb", "ms") / 1_000) }
        writer.write(HttpHead.render(status: 200, headers: [("Content-Type", contentType), ("Cache-Control", "no-cache")]))
        if profile.has("dead") { writer.holdOpen(); return }
        guard profile.isPaced else { writer.write(body); writer.close(); return }
        pace(profile, body)
    }

    private func pace(_ profile: FaultProfile, _ body: Data) {
        var sent = min(source.bytes(for: profile.prerollSeconds), body.count)
        guard writer.write(body.prefix(sent)) else { return }
        var start = Date()
        var stalled = false
        while sent < body.count {
            let elapsed = Date().timeIntervalSince(start)
            if profile.has("drop"), elapsed >= profile.num("drop", "at") { writer.close(); return }
            if profile.has("reset"), elapsed >= profile.num("reset", "at") { writer.abort(); return }
            if profile.has("stall"), !stalled, elapsed >= profile.num("stall", "at") {
                stalled = true
                let hold = profile.num("stall", "for")
                Thread.sleep(forTimeInterval: hold)
                start = start.addingTimeInterval(hold)
            }
            let chunk = source.bytes(for: Self.tick, rate: rate(profile, at: elapsed))
            let end = min(sent + chunk, body.count)
            guard writer.write(body.subdata(in: sent..<end)) else { return }
            sent = end
            Thread.sleep(forTimeInterval: Self.tick)
        }
        writer.close()
    }

    private func rate(_ profile: FaultProfile, at elapsed: TimeInterval) -> Double {
        var rate = profile.rate
        if profile.has("slow-ramp"), elapsed < profile.num("slow-ramp", "ramp") { rate *= profile.num("slow-ramp", "fraction") }
        return rate
    }
}
