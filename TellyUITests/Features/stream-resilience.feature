# Stream resilience — the cross-client contract (telly-iffy docs/stream-resilience.md),
# run against the hermetic fixture server inside this test bundle (127.0.0.1 only; the
# bundled 60 s news-one.ts through the fault catalog). Nothing here touches the network.
#
# Budgets are measured from the step that starts the timer and include libVLC's
# buffer cushion: the default "Medium" buffer is network-caching=6000, and libVLC 3
# cannot start before that cushion is full, so a real-time-paced stream plays ~7 s
# after tune on a Mac (C1's 4 s is impossible at Medium; it holds at Small) and a
# few seconds later still on the simulator's software decoders — hence the 15 s
# start budgets and faults injected at 12 s.
#
# libVLC's clock freezes the instant the input stops while the decoders drain the
# cushion, so the stall detector waits cushion + 1 s (7 s at Medium) before it
# reconnects: a 4 s hiccup rides out on the same connection, a 40 s stall shows
# "Reconnecting 1/4" ~8 s in.
#
# Rows Apple honours: C1 C2 (buffer-bound), C3, C4, C5 (drop; VLC surfaces EOF when
# the cushion drains), C6, C7 (libVLC's http access itself retries a 503 ~5× inside one
# open, so a single 503 is fully silent; the persistent scenario therefore uses n=1000),
# C8 (the error cannot name the status — libVLC hides it),
# C9, C10 (40 s window, not 90, to keep the scenario short), C11, C12 (reconnect only),
# C13 (unit-tested budget/backoff + the telly-play log), C14 (OK/MENU/zap are handled
# by the model independent of engine state — covered by the playback feature).
# Not stageable here: `reset` (an RST reads exactly like EOF through VLCKit — same path
# as drop), `redirect;scheme=http` cross-protocol (plain-HTTP fixture; same-scheme
# redirect is covered), the 90 s starve window.
@stream-resilience
Feature: Stream resilience
  As a viewer on a flaky provider
  I want the player to recover on its own and tell me when it cannot
  So that a stall never means staring at a spinner

  Scenario: A real-time paced stream plays
    Given the channel "News One" streams through the "realtime" fault profile
    When I tune to "News One"
    Then playback starts within 15 seconds

  Scenario: A slow first second still plays
    Given the channel "News One" streams through the "slow-ramp+realtime" fault profile
    When I tune to "News One"
    Then playback starts within 15 seconds

  Scenario: A short stall is absorbed without a reconnect
    Given the channel "News One" streams through the "stall;at=12;for=4" fault profile
    When I tune to "News One"
    Then playback starts within 15 seconds
    And the player never shows "Reconnecting" for 20 seconds

  Scenario: A long stall reconnects visibly and resumes
    Given the channel "News One" streams through the "stall;at=12;for=40" fault profile
    When I tune to "News One"
    Then playback starts within 15 seconds
    And the player shows "Reconnecting" within 20 seconds
    And playback resumes within 20 seconds

  Scenario: A dropped connection reconnects visibly and resumes
    Given the channel "News One" streams through the "drop;at=12" fault profile
    When I tune to "News One"
    Then playback starts within 15 seconds
    And the player shows "Reconnecting" within 20 seconds
    And playback resumes within 20 seconds

  Scenario: An empty response is retried, then fails with a Retry action
    Given the channel "News One" streams through the "eof" fault profile
    When I tune to "News One"
    Then the player shows "Reconnecting" within 10 seconds
    And the player shows "Connection lost" with a Retry action within 30 seconds
    When I choose Retry
    Then the player shows "Reconnecting" within 10 seconds

  Scenario: A dead connection is not an endless spinner
    Given the channel "News One" streams through the "dead" fault profile
    When I tune to "News One"
    Then the player shows "Reconnecting" within 10 seconds
    And the player shows "Connection lost" with a Retry action within 60 seconds

  Scenario: A 503 on the first request is retried
    Given the channel "News One" streams through the "fail-first;n=1;status=503+realtime" fault profile
    When I tune to "News One"
    Then playback starts within 18 seconds

  Scenario: Persistent 503s end in an error with a Retry action
    Given the channel "News One" streams through the "fail-first;n=1000;status=503" fault profile
    When I tune to "News One"
    Then the player shows "Connection lost" with a Retry action within 30 seconds

  Scenario: Redirect, wrong content-type and an unaligned start play like clean
    Given the channel "News One" streams through the "redirect+wrong-type+unaligned+realtime" fault profile
    When I tune to "News One"
    Then playback starts within 15 seconds

  Scenario: A source slower than real time rebuffers but never fails
    Given the channel "News One" streams through the "starve" fault profile
    When I tune to "News One"
    Then playback starts within 20 seconds
    And the player shows no error for 40 seconds

  Scenario: HLS skips a missing segment
    Given the channel "HLS One" streams through the "hls-404;seq=3" fault profile
    When I tune to "HLS One"
    Then playback starts within 15 seconds
    And the player shows no error for 15 seconds

  Scenario: A stale HLS playlist reconnects visibly
    Given the channel "HLS One" streams through the "hls-stale;at=6;for=40" fault profile
    When I tune to "HLS One"
    Then playback starts within 15 seconds
    And the player shows "Reconnecting" within 20 seconds
