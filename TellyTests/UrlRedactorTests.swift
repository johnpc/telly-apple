import Testing
@testable import Telly

/// Credential redaction for report URLs: query creds, userinfo, Xtream path
/// creds (both `/live/u/p/id` and bare `/u/p/id`), templated URLs that
/// `URLComponents` rejects, and embedded URLs in free text — while the host,
/// port and path shape survive.
struct UrlRedactorTests {
    @Test func masksCredentialQueryParamsAndKeepsTheRest() {
        let url = "http://host.tv:8080/get.php?username=bob&password=s3cret&type=m3u_plus&output=ts"
        #expect(UrlRedactor.redact(url) == "http://host.tv:8080/get.php?username=***&password=***&type=m3u_plus&output=ts")
    }

    @Test func stripsUserinfo() {
        #expect(UrlRedactor.redact("https://bob:pw@host/list.m3u") == "https://host/list.m3u")
    }

    @Test func masksXtreamStreamPathCredentials() {
        #expect(UrlRedactor.redact("http://host:8080/live/bob/pw/123.ts") == "http://host:8080/live/***/***/123.ts")
        #expect(UrlRedactor.redact("http://host/movie/bob/pw/9.mkv") == "http://host/movie/***/***/9.mkv")
        #expect(UrlRedactor.redact("http://host/timeshift/bob/pw/60/2026-01-01:00-00/7.ts")
            == "http://host/timeshift/***/***/60/2026-01-01:00-00/7.ts")
        #expect(UrlRedactor.redact("http://host/bob/pw/123") == "http://host/***/***/123")
        #expect(UrlRedactor.redact("http://host/bob/pw/123.m3u8") == "http://host/***/***/123.m3u8")
    }

    @Test func leavesOrdinaryPathsAlone() {
        #expect(UrlRedactor.redact("https://cdn.example/videos/streaming/examples/bipbop_16x9/prog_index.m3u8")
            == "https://cdn.example/videos/streaming/examples/bipbop_16x9/prog_index.m3u8")
        #expect(UrlRedactor.redact("http://host/a/b/c.ts") == "http://host/a/b/c.ts")   // c.ts is not an id
        #expect(UrlRedactor.redact("telly://demo/playlist.m3u") == "telly://demo/playlist.m3u")
    }

    @Test func fallsBackToRawMaskingWhenComponentsReject() {
        let templated = "https://host/x.m3u8?utc={utc}&d={duration}&token=abc"
        let redacted = UrlRedactor.redact(templated)
        #expect(redacted.hasPrefix("https://host/x.m3u8?utc=") && redacted.hasSuffix("&token=***"))
        #expect(!redacted.contains("abc"))
    }

    @Test func redactsEveryUrlInsideText() {
        let line = "#EXTINF:-1 tvg-logo=\"http://host/logo.png?key=k\",A http://host/live/u/p/1.ts"
        #expect(UrlRedactor.redactText(line)
            == "#EXTINF:-1 tvg-logo=\"http://host/logo.png?key=***\",A http://host/live/***/***/1.ts")
        #expect(UrlRedactor.redactText("no urls here") == "no urls here")
    }
}
