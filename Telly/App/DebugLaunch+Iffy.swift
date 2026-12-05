#if DEBUG
import Foundation

/// DEBUG-only seed for the stream-resilience acceptance scenarios: one playlist
/// whose channels stream through a fixture server's fault catalog
/// (`/iffy/<profile>/stream.ts` and `/index.m3u8` — the grammar shared with
/// telly-iffy's `docs/stream-resilience.md`). The UI-test bundle hosts that
/// server on a loopback port chosen at run time and hands it over here:
/// `-tellySeedIffy http://127.0.0.1:<port>/ -tellyIffyProfile stall;at=8;for=30`.
/// Channel names are the contract's shared vocabulary ("News One"), so the
/// `.feature` files read the same on every client. Never compiled into release.
extension DebugLaunch {
    struct IffySeed: Equatable {
        let base: String
        let profile: String

        var playlist: M3uPlaylist {
            M3uPlaylist(epgURL: nil, channels: [
                DebugLaunch.channel(title: "News One", group: "Iffy", file: "iffy/\(profile)/stream.ts", base: base),
                DebugLaunch.channel(title: "HLS One", group: "Iffy", file: "iffy/\(profile)/index.m3u8", base: base),
            ])
        }
    }

    /// The seed `-tellySeedIffy <base>` asked for; the profile defaults to `clean`.
    static func iffySeed(in args: [String]) -> IffySeed? {
        guard let base = value(for: "-tellySeedIffy", in: args) else { return nil }
        return IffySeed(base: base, profile: value(for: "-tellyIffyProfile", in: args) ?? "clean")
    }

    /// Adds the iffy playlist (replacing by source URL, so a relaunch is safe).
    static func seedIffyIfRequested(into store: PlaylistStore, args: [String], now: () -> Int64) {
        guard let seed = iffySeed(in: args) else { return }
        _ = try? store.add(sourceUrl: seed.base + "iffy/playlist.m3u", playlist: seed.playlist,
                           name: "Iffy", nowMs: now())
    }
}
#endif
