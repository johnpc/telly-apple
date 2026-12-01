import Testing
@testable import Telly

/// The pure report builder: every fact lands on its line, URLs are redacted,
/// the failure / EPG / playback lines read right for each outcome, and the
/// sheet rows derive from the same input.
struct DiagnosticsReportTests {
    private let device = DeviceInfo(appVersion: "1.2 (9)", os: "iOS 26.1", model: "iPhone17,1")
    private let m3u = "#EXTM3U url-tvg=\"http://host/xmltv.php?username=u&password=p\"\n#EXTINF:-1 group-title=\"G\",A\nhttp://host/live/u/p/1.ts\n"

    private func input(_ outcome: PlaylistLoadOutcome, epg: EpgRefreshOutcome = .never,
                       playback: PlaybackSessionSummary? = nil) -> DiagnosticsInput {
        DiagnosticsInput(device: device, timestampMs: 1_764_633_600_000,
                         sourceUrl: "http://host:8080/get.php?username=u&password=p&type=m3u_plus",
                         userAgent: "TiviMate/5.1.6", outcome: outcome, epg: epg, playback: playback)
    }

    private var loaded: PlaylistLoadOutcome {
        let response = PlaylistFetchResponse(text: m3u, status: 200, contentType: "audio/x-mpegurl",
                                             finalUrl: "http://cdn/get.php?username=u&password=p", elapsedMs: 321)
        let playlist = M3uParser.parse(m3u)
        return .loaded(LoadedPlaylist(response: response, probe: .of(m3u, playlist: playlist), playlist: playlist))
    }

    @Test func rendersEveryLineRedacted() {
        var stats = PlaybackStats(container: "HLS", videoCodec: "H264", audioCodec: "AAC")
        stats.width = 1920; stats.height = 1080; stats.bitrateKbps = 4_200; stats.timeToFirstFrameMs = 850
        stats.stallCount = 2; stats.droppedFrames = 3
        let session = PlaybackSessionSummary(channelName: "A", streamUrl: "http://host/live/u/p/1.ts",
                                             startedAtMs: 5, stats: stats)
        let report = DiagnosticsReport.render(input(loaded, epg: .updated(sources: 1, atMs: 1_764_630_000_000),
                                                   playback: session))
        let expected = """
        Telly diagnostics report
        App: Telly 1.2 (9)
        Device: iPhone17,1 (iOS 26.1)
        Time: 2025-12-02T00:00:00Z
        Playlist URL: http://host:8080/get.php?username=***&password=***&type=m3u_plus
        User-Agent: TiviMate/5.1.6
        Final URL: http://cdn/get.php?username=***&password=***
        HTTP status: 200
        Content-Type: audio/x-mpegurl
        Bytes: \(m3u.utf8.count)  Elapsed: 321 ms
        #EXTM3U header: yes  #EXTINF entries: 1
        Channels parsed: 1  Groups: 1  url-tvg: yes
        First lines:
          1: #EXTM3U url-tvg="http://host/xmltv.php?username=***&password=***"
          2: #EXTINF:-1 group-title="G",A
          3: http://host/live/***/***/1.ts
        Failure: none
        EPG: updated 1 source(s) at 2025-12-01T23:00:00Z
        Last playback: A — http://host/live/***/***/1.ts; container HLS; video H264 1920×1080; audio AAC; bitrate 4200 kb/s; first frame 850 ms; stalls 2; dropped 3; error —
        """
        #expect(report == expected)
        #expect(!report.contains("password=p"))
    }

    @Test func transportFailureHasNoResponseOrBodyLines() {
        let report = DiagnosticsReport.render(input(.failed(.insecureBlocked), epg: .failed("HTTP 404 (not found)", atMs: 0)))
        #expect(report.contains("Fetch: no response\nBody: not inspected\n"))
        #expect(report.contains("Failure: Plain http:// URL blocked by App Transport Security"))
        #expect(report.contains("EPG: failed at 1970-01-01T00:00:00Z: HTTP 404 (not found)"))
        #expect(report.hasSuffix("Last playback: none"))
    }

    @Test func rejectedBodyKeepsResponseFactsAndInProcessStatus() {
        let html = PlaylistFetchResponse(text: "<html>", status: nil, contentType: "text/html")
        let outcome = PlaylistLoadOutcome.rejected(html, .of("<html>", playlist: M3uPlaylist()),
                                                   .notAPlaylist(contentType: "text/html", firstLine: "<html>"))
        let report = DiagnosticsReport.render(input(outcome))
        #expect(report.contains("HTTP status: — (in-process)"))
        #expect(report.contains("#EXTM3U header: no  #EXTINF entries: 0"))
        #expect(report.contains("Failure: Not an M3U playlist (text/html): <html>"))
    }

    @Test func rowsSummariseTheOutcome() {
        let rows = input(loaded).rows.map { "\($0.label)=\($0.value)" }
        #expect(rows == ["Result=Playlist OK", "HTTP status=200", "Content type=audio/x-mpegurl",
                         "Bytes=\(m3u.utf8.count)", "Elapsed=321 ms", "Channels=1", "Groups=1"])
        let failed = input(.failed(.httpStatus(401))).rows
        #expect(failed[0].value == "HTTP 401 (access denied — check username/password)")
        #expect(failed[1...].allSatisfy { $0.value == "—" })
        // `key` is the row's identity AND its accessibility identifier suffix.
        #expect(failed.map(\.id) == failed.map(\.key))
        #expect(failed.map(\.key) == ["result", "status", "contentType", "bytes",
                                      "elapsed", "channels", "groups"])
    }
}
