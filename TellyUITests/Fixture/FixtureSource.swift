import Foundation

/// The MPEG-TS bytes the fixture server serves and how fast they are meant to
/// play: the bundled 60 s `news-one.ts` (the telly-iffy fixture, 234 kbps). The
/// bitrate is size / duration — what `realtime` pacing and HLS segmenting need.
struct FixtureSource {
    static let tsPacket = 188
    static let durationSeconds = 60.0

    let data: Data
    let bitsPerSecond: Double
    let segmentSeconds = 2.0

    /// Loads the clip from the UI-test bundle (flattened or under `Fixtures/`); the
    /// `TELLY_FIXTURE_TS` path lets a bare `swiftc` host run the server for
    /// telly-iffy's `conformance.py` outside Xcode.
    static func bundled() -> FixtureSource {
        let bundle = Bundle(for: FixtureServer.self)
        let url = bundle.url(forResource: "news-one", withExtension: "ts")
            ?? bundle.url(forResource: "news-one", withExtension: "ts", subdirectory: "Fixtures")
            ?? ProcessInfo.processInfo.environment["TELLY_FIXTURE_TS"].map { URL(fileURLWithPath: $0) }
        guard let url, let data = try? Data(contentsOf: url), data.first == 0x47 else {
            preconditionFailure("news-one.ts is missing from the UI-test bundle or is not an MPEG-TS")
        }
        return FixtureSource(data: data, bitsPerSecond: Double(data.count) * 8 / durationSeconds)
    }

    var segmentBytes: Int {
        let raw = Int(bitsPerSecond / 8 * segmentSeconds)
        return max(Self.tsPacket, raw - raw % Self.tsPacket)
    }

    var segmentCount: Int { max(1, data.count / segmentBytes) }

    /// Segment `index` (wrapping), cut on TS packet boundaries so slices concatenate.
    func segment(_ index: Int) -> Data {
        let start = (index % segmentCount) * segmentBytes
        return data.subdata(in: start..<min(start + segmentBytes, data.count))
    }

    /// Bytes that `seconds` of playback at `rate` × real time amount to.
    func bytes(for seconds: Double, rate: Double = 1) -> Int {
        Int(bitsPerSecond / 8 * seconds * rate)
    }
}
