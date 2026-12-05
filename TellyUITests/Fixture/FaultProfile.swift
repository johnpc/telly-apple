import Foundation

/// The fault-profile grammar shared by every telly client's fixture server
/// (telly-iffy `tools/iffy-stream/profiles.py`, `docs/stream-resilience.md`):
/// `name[;key=value...]`, composed with `+` — `realtime;rate=0.9+wrong-type`.
/// Unknown names or keys THROW, so a typo never tests the happy path by accident.
struct FaultProfile: Equatable {
    struct ParseError: Error, Equatable { let message: String }

    static let catalog: [String: [String: String]] = [
        "clean": [:], "realtime": ["rate": "1", "preroll": "0"], "slow-ramp": ["ramp": "1", "fraction": "0.1"],
        "stall": ["at": "10", "for": "8"], "drop": ["at": "10"], "reset": ["at": "10"], "dead": [:], "eof": [:],
        "slow-ttfb": ["ms": "5000"], "fail-first": ["n": "1", "status": "503"],
        "redirect": ["scheme": "http", "hops": "1"], "wrong-type": ["type": "video/mp4"],
        "unaligned": ["offset": "4"], "starve": ["rate": "0.7"], "hls-404": ["seq": "2"],
        "hls-stale": ["at": "10", "for": "15"],
    ]
    static let paced: Set<String> = ["realtime", "slow-ramp", "stall", "drop", "reset", "slow-ttfb", "starve"]
    static let pacingOwners: Set<String> = ["realtime", "starve"]

    let names: [String]
    let opts: [String: [String: String]]

    func has(_ name: String) -> Bool { opts[name] != nil }
    func text(_ name: String, _ key: String) -> String { opts[name]?[key] ?? "" }
    func num(_ name: String, _ key: String) -> Double { Double(text(name, key)) ?? 0 }

    var isPaced: Bool { names.contains { Self.paced.contains($0) } }
    var rate: Double { Self.pacingOwners.first(where: has).map { num($0, "rate") } ?? 1 }
    var prerollSeconds: Double { has("realtime") ? num("realtime", "preroll") : 0 }
    var text: String { names.map { Self.render($0, opts[$0] ?? [:]) }.joined(separator: "+") }

    /// The profile text minus one member (redirect targets drop `redirect`).
    func without(_ name: String) -> String {
        let rest = names.filter { $0 != name }.map { Self.render($0, opts[$0] ?? [:]) }
        return rest.isEmpty ? "clean" : rest.joined(separator: "+")
    }

    static func render(_ name: String, _ values: [String: String]) -> String {
        let defaults = catalog[name] ?? [:]
        let extras = values.keys.sorted().filter { defaults[$0] != values[$0] }.map { "\($0)=\(values[$0] ?? "")" }
        return extras.isEmpty ? name : "\(name);\(extras.joined(separator: ";"))"
    }

    static func parse(_ profile: String) throws -> FaultProfile {
        var names: [String] = []
        var opts: [String: [String: String]] = [:]
        for member in profile.split(separator: "+", omittingEmptySubsequences: false) {
            let pieces = member.split(separator: ";", omittingEmptySubsequences: false).map(String.init)
            let name = pieces[0]
            guard var values = catalog[name] else { throw ParseError(message: "unknown profile '\(name)'") }
            guard opts[name] == nil else { throw ParseError(message: "profile '\(name)' given twice") }
            for pair in pieces.dropFirst() {
                let kv = pair.split(separator: "=", maxSplits: 1, omittingEmptySubsequences: false).map(String.init)
                guard kv.count == 2, values[kv[0]] != nil else { throw ParseError(message: "unknown key '\(pair)' for '\(name)'") }
                values[kv[0]] = kv[1]
            }
            names.append(name)
            opts[name] = values
        }
        if pacingOwners.intersection(names).count > 1 { throw ParseError(message: "realtime and starve both own pacing") }
        return FaultProfile(names: names, opts: opts)
    }
}
