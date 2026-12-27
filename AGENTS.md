# AGENTS.md — working on Telly (Apple) as an agent

Read `CLAUDE.md` first (charter, stack, gates). This file is the operational map:
where state lives, how to drive the app headlessly, how to verify, and the rules
that are not negotiable.

## Non-negotiable rules

1. **There is no such thing as a flaky test.** Every unit, acceptance and gate
   check must pass on every run, locally and in CI. A test that fails
   intermittently is a defect — in the test (shared state, real network, wall
   clock, timing) or in the code (a race) — and is fixed at the root. Never
   retry, re-run, `@skip`, quarantine or loosen a timeout to get green.
   The seams that make this possible: injected clocks (`now: () -> Int`),
   in-memory GRDB for every store test, `FakePlayerEngine` instead of VLC,
   the in-process demo provider instead of a server, and `-tellyResetState`
   before every acceptance scenario.
2. **Fix the code, never the gate.** Thresholds in `scripts/*` are not tuned.
3. **Views render, logic lives in models.** Every file ≤ 100 lines.
4. **State is an enum, not a set of flags.** When two or more stored properties
   must agree (`isX` + `y != nil`, two optionals of which exactly one is set),
   model the states as one enum with payloads and derive the flags. The
   catalogue below is the precedent.

## State-machine catalogue

| Domain | Type | States | Driver |
| --- | --- | --- | --- |
| Data screens | `LoadPhase` via `LoadableModel` | loading / loaded / empty / failed | one `start`/`retry`/`reload` for channel list, guide, Movies, My List, History; `LoadableScaffold` |
| Player engine | `PlayerState` via `PlaybackReducer` | idle / buffering / playing / reconnecting(attempt n/N) / ended / error(message) — a reconnect attempt keeps `reconnecting` through VLC's opening/buffering until the stream plays; the budget (4 × 1-2-4-8 s) resets on load, stop and `onStable`, never on the first frame | VLC delegate + stall watchdog → reducer (`VLCKitPlayerEngine+State`, `+Watchdog`) |
| Stall watchdog | `StallDetector.Mode` | flowing / frozen / filling / starved / opening, counted in 1 s samples of `player.time` + demuxed bytes (`Limits.forCushion`: starved = cushion+1 s capped at 9, opening 8, frozen 10, filling 30; stable 30 refreshes the budget; two flowing samples = `onProgress`, the engine's real "playing") | `VLCKitPlayerEngine+Watchdog` 1 s sampler → `PlaybackReducer.onStall` (reconnect = a FRESH `VLCMedia`, never `play()` on the stalled one) |
| Playback health log | `PlaybackTelemetry` | one `telly-play` line per state change / stall / reconnect / budget event, Android vocabulary | `VLCKitPlayerEngine` (`os.Logger` category `telly-play`) |
| Live stage | `LiveSession` | single(`OverlayVisibility`) / multiview(`MultiviewSession`) — the `PlaybackOverlay` (none / info / infoTransport / zapInfo / quickBar / panel / channelMenu / pushed(sheet, back) / multiview) is DERIVED | `LivePlaybackModel+Session` (only mutators), `PlaybackKeyPolicy`; transition table in `LivePlaybackTransitionTests` |
| Multiview layer | `MultiviewLayer` | grid / menu(selection) / picker(mode, selection) | `MultiviewSession+Menu`, `MultiviewMenuPolicy` |
| Shared live engine | `LiveStage` | idle / live(url, guideVisible) | `LiveEngineStore` (`acquire` / `noteTuned` / `showGuide` / `exit`) — the ONE live engine; `LivePlayerHostView` hosts the full `LivePlaybackModel` over it |
| Guide focus (tvOS) | `GuideFocusArea` | grid / previousDay / nextDay — the grid is ONE focus target (`.onMoveCommand` drives the cell cursor); UP on the top row hands off to the day chrome, DOWN comes back via the focus engine | `GuideGridScreen+Input`, `+DayNav` |
| Guide → player | `GuidePlaybackTarget` | live(channel, url) / catchup(request) | `GuideGridScreen+Play/+Cover` |
| Wizard | `WizardStep` | typeChooser / urlEntry / xtreamEntry / processing / processed / epgUrl / done | `AddPlaylistModel` |
| VOD | `VodStage` | loading / resumePrompt(position) / playing / exited | `VodPlaybackModel` |
| Catch-up | `CatchupStage` | idle / live(channel) / archive(state) — `CatchupMode` is derived | `CatchupPlaybackModel+Hop`, `CatchupKeyPolicy` |
| Update feedback | `UpdatePhase` | idle / running / success(msg) / failure(msg) | `UpdateFeedbackModel` |
| DEBUG launch | `DebugLaunch.Route` | one case per screenshot/UI route + `main` | `ContentView+Debug` (exhaustive switch) |

Timed/transient state is deadline math over an injected clock (`OverlayVisibility`,
`PendingZap`, `ZapKeepFrame`, `VodTransportVisibility`). The ONLY real timer is the
`.ticking(every:)` view modifier (`Telly/UI/Ticking.swift`), which calls the model's
`tick()`; no screen owns a sleep loop.

## The demo provider (mock backend / fake server)

`Telly/Demo/` is an IPTV provider that lives inside the app and ships in release:

- `DemoContent` — the playlist (`telly://demo/playlist.m3u`): the M3U text IS the
  plan. Live channels stream Apple's public HLS reference streams ("Movie House"
  also advertises catch-up, so the guide's aired cells open the archive player);
  the "Demo Films" shelf plays one clip BUNDLED in the app (`telly://demo/clip.mp4`,
  resolved to the bundle file at play time by `DemoContent.playableUrl`) plus small
  public sample MP4s (test-videos.co.uk).
- `DemoEpg` — a deterministic XMLTV schedule generated around the current clock
  (always current, never stale), so info/guide/search/My List have content.
- The two network seams short-circuit on the demo URLs: `HttpPlaylistFetcher.fetch`
  and `EpgDownloader.download`. Everything downstream (import, refresh, synced
  config, guide) is the real production path — nothing is special-cased.

Uses: the **"Try the demo playlist"** button on the welcome screen (first-run
users, App Store review when a private provider cannot be shared), the
`-tellyDemo` launch argument (screenshots / QA), and the CI acceptance suite.

## Driving the app headlessly (DEBUG builds)

All routes resolve through `DebugLaunch.route(in:)`; precedence is pinned by
`DebugLaunchRouteTests`. Launch with `xcrun simctl launch <udid> com.johncorser.telly <args>`.

| Argument | Effect |
| --- | --- |
| any `-telly…` argument | wipes DB + defaults + synced config BEFORE launch (every proof starts from first launch); `-tellyKeepState` opts out for relaunch-persistence checks; `-tellyResetState` is the explicit spelling |
| `-tellyDemo` | install the demo provider, then show the normal app |
| `-tellySeedBase <http://host:port/>` | seed the 3-channel fixture playlist served from that base |
| `-tellyLoadState loading|empty|error` | pin the channel list's `LoadPhase` |
| `-tellyLiveDemo [-tellyOverlay <DebugLaunch.Overlay>]` | live player with ONE layer pinned: `zap info transport quickBar panel multiview multiviewMenu multiviewPicker trackAudio trackSubtitles` |
| `-tellyGuide [-tellyClock24h true|false] [-tellyChannelGroup G]` | guide grid over a seeded EPG |
| `-tellySettings`, `-tellyPlaylists`, `-tellyPlaylistDetail`, `-tellyEpgSources`, `-tellyPlaylistGroups`, `-tellyBackup`, `-tellyAppearance` | settings panes |
| `-tellyHistorySeed`, `-tellySearch`, `-tellyMyListSeed`, `-tellyVodBrowse`, `-tellyVodPlayback`, `-tellyCatchup`, `-tellyCatchupTransport`, `-tellyMultiviewDemo`, `-tellyFeedbackProof` | the remaining proofs |
| `-tellyAutoplayUrl <url>` | open the bare player on a stream |
| `-tellySeedIffy <http://host:port/> [-tellyIffyProfile <profile>]` | seed the stream-resilience playlist ("News One" → `iffy/<profile>/stream.ts`, "HLS One" → `index.m3u8`) against a fixture server speaking the telly-iffy fault catalog; the acceptance suite hosts one in-bundle (`TellyUITests/Fixture/`, loopback only) |
| env `TELLY_SEED_PLAYLIST_URL` / `TELLY_SEED_EPG_URL` | import a real provider headlessly (never commit URLs) |

## Release flow

`main` is protected: the **Quality gates** check must pass before a PR can merge,
and PRs are set to auto-merge (squash) once it does. Every green CI run on `main`
then triggers `ios-deploy.yml`, which archives iOS + tvOS and uploads both to
TestFlight with a build number derived from the commit count (never collides).

## Verifying

- `./scripts/quality.sh` — the full gate (8 phases; CI runs the same steps on the
  self-hosted Mac mini). Static phases 1–3 run anywhere with Python 3.
- Acceptance scenarios are `.feature` files under `TellyUITests/Features/` (one per
  Android e2e feature area that exists on Apple: onboarding, demo, guide, search,
  playback, catch-up, My List, VOD, settings); steps live in `StepDefinitions+*.swift`
  by area, then `python3 scripts/generate_acceptance_tests.py`. The SAME scenarios run
  on iPhone (taps) and Apple TV (focus engine via `XCUIRemote`: `GherkinWorld.activate`
  walks focus toward the target's frame, `sees(title)` accepts a bar or a title text;
  a `@ios` / `@tvos` tag scopes a scenario to one platform via `XCTSkip`). Anchor steps on
  accessibility identifiers (`welcome.demo`, `player.close`, `guide.cell.<channel>|`,
  the "Previous day" guide stepper), never on time-of-day titles.
- Apple TV findings that shape the code: the tvOS NAVIGATION BAR is unusable for
  action items (it re-expands icon-only Labels into truncated titles, drops
  accessibility labels and speaks SF Symbol names, and is unreachable by pressing UP
  from content) — the home's actions are the in-app `tvRail`, LEFT-aligned over the
  chips because the focus engine only moves UP into something that overlaps
  horizontally. A `.focusable()` view with `.onMoveCommand` swallows EVERY arrow
  press (focus never leaves it), so such a view must hand focus off itself at its
  edges (`GuideFocusArea`). Full-screen `.sheet`s / covers keep the presenting screen
  in the accessibility tree, so neither "left the list" nor "the list is back" is a
  usable assertion for them — anchor on the cover's own element (`player.surface`,
  `player.info`) appearing or leaving instead. The tvOS key-handling node
  (`.focusable().onMoveCommand/.onExitCommand`) must be a SIBLING of views that are
  inserted/removed with transitions, never their ancestor: with the live player's
  forwarder on the stage ZStack, raising the info overlay a second time after it
  auto-hid crashed inside SwiftUI's layout engine on tvOS 27.2 (`PlaybackKeyLayer`).
- On-device storage (issue #17): tvOS supports app-local files only under
  Caches/tmp, and may purge them while the app is suspended. The SQLite store is
  therefore in Caches on tvOS (Application Support elsewhere; `AppDatabase.sharedUrl`
  adopts a legacy file), and every usable playlist body ≤ 100 KB is mirrored into
  the durable defaults (`PlaylistSnapshotStore`, key `playlist_snapshot:<url>`) by
  the wizard / refresh fetch. The synced-config restore re-creates a lost playlist
  FROM that snapshot, so a failed re-fetch (server off) never leaves it empty. To
  reproduce a purge on the simulator, delete the WHOLE `Library/Caches` — URLSession's
  `Cache.db` there will otherwise answer the restore's re-fetch.
- Incremental-build trap: changing the underlying type behind a `some View`
  property (e.g. swapping a `Button<Image>` for a `Button<Label>`) does NOT recompile
  files that already inlined the old layout, and the app then segfaults in SwiftUI's
  copy helpers at runtime. On a reused `DerivedData`, `rm -rf DerivedData/Build`
  before trusting a crash; CI checks out clean so it never sees this.
- The stream-resilience scenarios (`stream-resilience.feature`, tag `@stream-resilience`)
  are hermetic: `TellyUITests/Fixture/FixtureServer` is a Network.framework HTTP server
  bound to 127.0.0.1 on a system-picked port, serving the bundled `news-one.ts` through
  the shared fault catalog (`FaultProfile` = telly-iffy `profiles.py`; `/iffy/<profile>/
  stream.ts|index.m3u8|seg-<n>.ts`, `/reset`). The Given step relaunches the app with
  `-tellySeedIffy`. Assertions read the stage's `player.state` beacon (`idle` /
  `buffering` / `playing` / `reconnecting n/N` / `error`) and the chrome identifiers
  `player.buffering` / `player.reconnecting` / `player.error` / `player.retry` — never
  the picture. Budgets in the feature include libVLC's buffer cushion (Medium = 6 s
  before the first frame on a real-time-paced source).
- The gate and CI run on Telly's OWN simulator devices ("Telly CI iPhone" / "Telly CI
  Apple TV", created on first use by `scripts/simulators.sh`): the shared Mac mini's
  stock devices get hijacked by other repos' UI-test jobs mid-run, which fails every
  scenario for reasons that are not the app's. `TELLY_DESTINATION` /
  `TELLY_TVOS_DESTINATION` still override for local runs.
- UI-affecting work is verified on the simulators with screenshots/recordings
  (`xcrun simctl io <udid> screenshot|recordVideo`) — on both iOS and tvOS.
