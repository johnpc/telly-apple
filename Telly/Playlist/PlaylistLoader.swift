import Foundation

/// A successfully loaded playlist with everything learned on the way.
struct LoadedPlaylist: Equatable {
    let response: PlaylistFetchResponse
    let probe: PlaylistProbe
    let playlist: M3uPlaylist
}

/// How a load ended — one value, so "we got a body but rejected it" keeps the
/// body facts the diagnostics report needs while a transport failure has none.
enum PlaylistLoadOutcome: Equatable {
    case loaded(LoadedPlaylist)
    /// A body arrived but was rejected (empty / not an M3U / no channels).
    case rejected(PlaylistFetchResponse, PlaylistProbe, PlaylistLoadFailure)
    /// Nothing usable arrived (URL, network, TLS, ATS, HTTP status, timeout).
    case failed(PlaylistLoadFailure)

    var failure: PlaylistLoadFailure? {
        switch self {
        case .loaded: return nil
        case let .rejected(_, _, failure), let .failed(failure): return failure
        }
    }

    var playlist: M3uPlaylist? {
        if case let .loaded(loaded) = self { return loaded.playlist }
        return nil
    }

    var response: PlaylistFetchResponse? {
        switch self {
        case let .loaded(loaded): return loaded.response
        case let .rejected(response, _, _): return response
        case .failed: return nil
        }
    }

    var probe: PlaylistProbe? {
        switch self {
        case let .loaded(loaded): return loaded.probe
        case let .rejected(_, probe, _): return probe
        case .failed: return nil
        }
    }
}

/// The ONE fetch → inspect → parse path the wizard, the refresh and "Test
/// playlist" all share, so every caller gets the same typed failure for the
/// same cause. The fetch is bounded by a generous whole-resource deadline (a
/// multi-MB Xtream list on a slow link needs minutes; stalls are caught by the
/// fetcher's own idle timeout). Fetch, clock and sleep are injected.
struct PlaylistLoader {
    let fetch: PlaylistFetch
    let now: () -> Int64
    /// Whole-resource bound; the URL session's 25 s idle timeout catches stalls.
    var timeoutMs = 300_000
    var sleep: @Sendable (UInt64) async throws -> Void = { try await Task.sleep(nanoseconds: $0) }

    func load(_ url: String) async -> PlaylistLoadOutcome {
        let started = now()
        let response: PlaylistFetchResponse
        do {
            response = try await bounded(url)
        } catch {
            return .failed(.from(error, elapsedMs: Int(now() - started)))
        }
        guard response.isSuccess else { return .failed(.httpStatus(response.status ?? 0)) }
        let playlist = M3uParser.parse(response.text)
        let probe = PlaylistProbe.of(response.text, playlist: playlist)
        if let failure = probe.failure(contentType: response.contentType) {
            return .rejected(response, probe, failure)
        }
        return .loaded(LoadedPlaylist(response: response, probe: probe, playlist: playlist))
    }

    private func bounded(_ url: String) async throws -> PlaylistFetchResponse {
        let fetch = self.fetch
        return try await withTimeout(milliseconds: timeoutMs, sleep: sleep) { try await fetch(url) }
    }
}
