# Telly (Apple) — project charter

Telly is an open-source, TiviMate-style IPTV player for Apple platforms (iPhone,
iPad, Apple TV). Native SwiftUI. No backend of any kind. It is a port of the Android
[`telly`](https://github.com/johnpc/telly) app; that repo's charter and decisions log
are the reference for product behavior and parity.

## How we work

- **The director owns WHAT, Claude owns HOW.** Product decisions and acceptance
  criteria come from the director; architecture, implementation, and refactoring are
  Claude's call.
- **Product bar:** faithful TiviMate-style UX, ported to native SwiftUI, verified on
  the iOS/tvOS simulators and (where possible) on device / TestFlight.
- **Specs-first, vertical slices.** Every slice ships end-to-end: UI + logic + tests +
  gates green. Behavior is pinned by `.feature` acceptance specs.

## Stack

- **SwiftUI**, iOS 18 / iPadOS 18 / tvOS 18. Single universal app target
  (`TARGETED_DEVICE_FAMILY = 1,2,3`).
- **xcodegen** — `project.yml` is the source of truth; regenerate with
  `xcodegen generate`. The generated `Telly.xcodeproj` IS committed (CI reproducibility
  + parity with John's native repos).
- **Bundle id:** `com.johncorser.telly`. **Team:** JW5SC3NYUV.
- **Packages:** SWCompression (gzip/xz EPG), GRDB (SQLite persistence, mirrors the
  Android Room layer), VLCKitSPM (libVLC behind a protocol seam — IPTV serves raw
  MPEG-TS, which AVPlayer cannot decode).
- **No backend, no accounts.** Playlist/EPG URLs are user-configured; everything is
  fetched on-device and cached locally in SQLite.

## Quality gates (all must pass; "fix the code, never the gate")

Run everything with `./scripts/quality.sh`. CI and the pre-commit hook
(`core.hooksPath` via `./scripts/install-hooks.sh`) run the same checks.

| Gate | Threshold | Tool |
| --- | --- | --- |
| Source line limit | every Swift file ≤ 100 lines | `scripts/check_source_lines.sh` |
| Acceptance sync | generated tests match `.feature` files | `scripts/generate_acceptance_tests.py --check` |
| Dead code | none | `scripts/dead_code_check.py` |
| Duplication | none | `scripts/duplication_check.py` |
| Banned types | none | `scripts/banned_types_check.py` |
| Halstead | difficulty ≤ 20 per function | `scripts/halstead_check.py` |
| Coverage | ≥ 80% | `scripts/coverage_check.py` |
| CRAP | ≤ 30 per method | `scripts/crap_check.py` |
| Acceptance | every `.feature` scenario passes (iOS, over the demo provider) | `xcodebuild test -only-testing:TellyUITests` |
| Build + tests | green on iOS AND tvOS | `xcodebuild` |

Never raise a threshold or skip a gate to get green — restructure the code.

**There is no such thing as a flaky test.** A test that fails intermittently is a
defect to fix at the root (deterministic seams: injected clock, in-memory DB, fake
engine, in-process demo provider, `-tellyResetState`) — never retried, skipped or
quarantined. CI must pass reliably on every run.

## Conventions

- **State is an enum, not a set of flags.** Properties that must agree are one
  enum with payloads; flags are derived. `AGENTS.md` keeps the catalogue of the
  app's state machines, the DEBUG launch routes, and the demo-provider design.
- **Conventional commits** (`feat:`, `fix:`, `chore:`, `refactor:`, `test:`, `docs:`,
  `ci:`). PR titles: `type(scope): what`.
- Views render; logic lives in ViewModels / Stores / Services / pure helpers (that's
  what keeps files ≤ 100 lines and coverage ≥ 80%).
- UI-affecting PRs include a simulator screenshot or recording.

## Commands

```sh
xcodegen generate              # regenerate Telly.xcodeproj from project.yml
./scripts/install-hooks.sh     # one-time: enable the pre-commit gate
./scripts/quality.sh           # full gate (what CI runs)
open Telly.xcodeproj           # develop in Xcode
```

## Decisions log

- **2026-12-04** Stream resilience (director: the Shield session — a provider
  that stops sending for 10-20 s left the client "buffering" for 30 s while
  TiviMate recovered in seconds; "reconnecting sooner" approved). Contract =
  telly-iffy `docs/stream-resilience.md` (fault catalog + client rows C1-C14).
  **(1) Stall watchdog.** libVLC raises no error when bytes stop: the player
  parks in `.buffering` (or "playing" with a frozen clock) forever and nothing
  in the app watched for it. `VLCKitPlayerEngine+Watchdog` now samples
  `player.time` + `media.statistics.demuxReadBytes` once a second into the pure
  `StallDetector` (flowing / frozen / filling / starved / opening). Measured
  on the simulator: libVLC's clock freezes the INSTANT the input stops (the
  input thread blocks on the socket) while the decoders drain the
  `network-caching` cushion, so the `starved` limit tracks the cushion
  (cushion + 1 s, capped at 9: 7 s at Medium) — a hiccup the cushion absorbs
  rides out on the same connection (C3), a real stall reconnects within 10 s
  (C4). A dead open reconnects after 8 s (C6); bytes still arriving are a
  legitimate fill left alone for 30 s (C10 — a source at 0.7× real time
  rebuffers, never errors); a user pause is never a stall; the byte floor
  (2 KB/sample) keeps a stale HLS playlist's ~200 B polls from counting as
  feed (C12). The clock advancing for two samples is ALSO how the engine
  learns it is playing: VLCKit posts `.esAdded` at demux time and cache-%
  `.buffering` events, not a reliable `.playing`, so `reducer.onProgress()`
  ends the spinner / pill when the picture actually runs. **(2) Reconnect = a fresh `VLCMedia`** for the same URL under the
  teardown accounting (`reconnect()`), never `play()` on the stalled one;
  budget 4 attempts × 1-2-4-8 s (C13's schedule; 4 so a dead stream reaches
  "Connection lost" in 55 s, under C6's 60), reset by load / stop / 30 s of
  stable playback (`onStable`) — NOT by the first frame, so a flapping stream
  runs out of budget instead of reconnecting forever. `PlayerState.reconnecting`
  carries `ReconnectAttempt(n, total)` and stays up through the attempt's
  opening / buffering / demux-time `.esAdded` until the clock advances
  ("Reconnecting 2/4" for the whole refill, C4's visibility); a `.stopped`
  VLC posts for the input it tore down after `.error` is not a user stop. **(3) Error
  affordance**: `PlaybackErrorView` — message + Retry (`player.error`,
  `player.retry`); iOS button, Apple TV OK (the stage's single focus node owns
  the remote by design, so the pill renders focused and `onKey(.ok)` routes to
  `retryPlayback()`); the spent budget tears libVLC down under the card so its
  `.stopped` cannot erase the error. **(4) Health log** `PlaybackTelemetry`
  (`os.Logger` category `telly-play`, Android's vocabulary: `state A -> B after
  Nms at Pms`, `STALL starved: …`, `reconnect 2/4 in 2000ms`). **(5)
  Hermetic acceptance**: `TellyUITests/Fixture/` is a loopback-only
  Network.framework HTTP server (port 0 → `-tellySeedIffy`) implementing the
  catalog natively over the bundled `news-one.ts`; `stream-resilience.feature`
  has one scenario per row Apple can honour and lists the rest in its header.
  Honest limits: libVLC cannot start before `network-caching` fills, so C1/C2's
  first frame is buffer-bound (~6.5 s at Medium, 3.5 s at Small); it hides HTTP
  status codes, so C8's error cannot name the 503 (libVLC's own http access
  retries a 503 ~5× per open, which makes C7's single 503 fully silent); `reset` reads exactly like EOF; the keep-frame grace
  (5.5 s) is armed only by a zap, so a mid-stream stall shows its spinner on
  VLC's first `.buffering` (C3). Verified on the Mac mini: quality.sh green on
  iOS + tvOS; before/after tvOS recordings on the PR.
