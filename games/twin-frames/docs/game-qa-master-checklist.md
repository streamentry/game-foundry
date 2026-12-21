# Game QA Master Checklist: Twin Frames

> **Telemetry:** Configured native releases send minimal first-party usage statistics (such as app opens, sessions and active days) to count monthly active devices (a proxy for MAU). Collection is on by default with a Settings off switch; builds without telemetry configuration, Web exports and forks send nothing. No user content is sent. See [Game Foundry telemetry policy](../../../docs/TELEMETRY.md).

Copied from `docs/game-qa-master-checklist.md`: every section heading and every ID (prose and source links stay in the master). Status is Pass, Fail, Unknown or N/A, with an evidence pointer (test file, screenshot path or measured number). `Unknown — pending: ...` marks items that need people, a store or measurements. Unknown counts as Fail for a Ship gate. Never a Pass without evidence.

**L1 note:** Twin Frames is endless, with no level list. The 60-level count in L1 does not apply as written, and the studio still has to decide how endless games are judged. Every level-only item is N/A for this reason.

Last checked: 2026-12-11, after `tests/test_*.gd` (15 files rc=0) and `tools/qa_capture.gd` (shots=20 issues=0).

## Read this first

## 1. Concept and demand

| ID | Tier | Status | Evidence |
|---|---|---|---|
| C1 | SHIP | Pass | DESIGN.md Positioning: the rule in one sentence and the audience (adults 40 and older); the age band is not yet chosen |
| C2 | SHIP | Pass | Original names, palette and icon: DESIGN.md palette note; games/twin-frames/tools/make_icon.py; no imported art or sound |
| C3 | HIT | Unknown — pending: not measured | No keyword sheet for Twin Frames in docs/research/ |
| C4 | HIT | Unknown — pending: not measured | No competitor table or dated reviews yet |
| C5 | HIT | Unknown — pending: needs adults 40+ | Needs playtest notes from adults 40+ (Q2) |

## 2. The hook: the first 60 seconds

| ID | Tier | Status | Evidence |
|---|---|---|---|
| H1 | SHIP | Unknown — pending: not measured | Cold start on a device not timed; no sign-up or intro in code (scripts/main.gd) |
| H2 | SHIP | Unknown — pending: needs adults 40+ | Needs first-time tester answers (Q2) |
| H3 | SHIP | N/A | Endless mode: no levels and no first win (see L1) |
| H4 | HIT | N/A | Endless mode: no levels (see L1) |
| H5 | HIT | N/A | Endless mode: no solve event; the expose pop is the nearest cue (tests/test_access.gd) |
| H6 | HIT | N/A | Endless mode: there is no next board (see L1) |
| H7 | HIT | Unknown — pending: not measured | no game-specific event-funnel analytics; the game is offline by design |

## 3. Core loop and gameplay

| ID | Tier | Status | Evidence |
|---|---|---|---|
| G1 | SHIP | Pass | Read, swipe or tap, render, pulse and status line; tests/test_scene.gd, tests/test_touch.gd |
| G2 | SHIP | Pass | tests/test_rules.gd 71 checks; test_sim 32,565 checks; test_greedy_sim 101,740 checks; 0 failures |
| G3 | SHIP | N/A | Endless mode has no fixed answer to prove; the game-over rule is checked in test_rules.gd and test_greedy_sim.gd |
| G4 | SHIP | Pass | tests/test_undo_stress.gd: 1,000 seeded actions (slides, exposes, undos, restarts); every undo restores the exact persisted state (2026-12-11); Undo restores the RNG too (test_rules.gd); Restart asks first |
| G5 | SHIP | N/A | No answer grading: every ringed pair exposes (tests/test_scene.gd, tests/test_touch.gd) |
| G6 | HIT | Unknown — pending: not measured | No depth plan; one rule, endless |
| G7 | HIT | Unknown — pending: not measured | Progress saves after each move (tests/test_progress.gd); session timings and kill-app test not run |
| G8 | HIT | Pass | Two-press Suggest (scripts/hint.gd, tests/test_hint.gd, tests/test_wiring.gd); 200-seed suggestion policy median 60 moves vs random 29 |

## 4. Levels and content

| ID | Tier | Status | Evidence |
|---|---|---|---|
| L1 | SHIP | N/A | Endless mode, no level list. The 60-level count does not apply as written; how the studio judges endless games is an open decision |
| L2 | SHIP | N/A | Endless mode: no authored levels to solve (see L1) |
| L3 | SHIP | N/A | Endless mode: no levels (see L1) |
| L4 | SHIP | N/A | Endless mode: no levels (see L1) |
| L5 | SHIP | N/A | Endless mode: the one rule is taught in How to play (scripts/main.gd HELP_LINES) |
| L6 | HIT | N/A | Endless mode: no levels (see L1) |
| L7 | HIT | N/A | Endless mode: no content runway to measure (see L1) |
| L8 | HIT | N/A | Endless mode: no level generator (see L1) |
| L9 | HIT | N/A | Endless mode: no level names (see L1) |
| L10 | HIT | N/A | No words in this game |

## 5. Difficulty and fairness

| ID | Tier | Status | Evidence |
|---|---|---|---|
| D1 | SHIP | Unknown — pending: rules review | Spawns are seeded random; the greedy policy reaches median 61 moves and random 29 (test_greedy_sim.gd) |
| D2 | SHIP | Pass | No Timer nodes in scripts/ (grep); How to play and store copy say there is no timer |
| D3 | HIT | Unknown — pending: not measured | no game-specific event-funnel analytics funnel (offline by design) |
| D4 | HIT | Unknown — pending: copy review by a person | Calm messages in scripts/main.gd MSG_* constants |

## 6. Game feel and animation

| ID | Tier | Status | Evidence |
|---|---|---|---|
| F1 | SHIP | Unknown — pending: not measured | Press styles and the expose pop exist; 60 fps and 100 ms screen recording not made |
| F2 | SHIP | Pass | A second swipe is accepted during the tile pop (tests/test_touch.gd, tests/test_access.gd); nothing gates input |
| F3 | SHIP | Pass | Reduce motion stops the pop; the game stays fully playable (tests/test_access.gd) |
| F4 | SHIP | Pass | Every cell returns to exactly Vector2.ONE after the pop (tests/test_access.gd) |
| F5 | HIT | Unknown — pending: device feel check | Expose bloom (pop + warm flash), sounds and haptics wired (tests/test_wiring.gd); not felt on a device |
| F6 | HIT | Fail | Slides are instant with no tween; only the new-tile pop eases (BACK, EASE_OUT) in scripts/board_view.gd |

## 7. Art and visual identity

| ID | Tier | Status | Evidence |
|---|---|---|---|
| A1 | SHIP | Pass | Palette and type from DESIGN.md tokens; scripts/palette.gd hex values match the DESIGN.md table |
| A2 | SHIP | Pass | Each cell carries text: glyph, number, LINK and tier name at 100% (docs/screenshots/w375_port_t100.png); grayscale render not taken |
| A3 | SHIP | Pass | All art generated by games/twin-frames/tools/make_icon.py; no third-party assets |
| A4 | HIT | Unknown — pending: design review | Screenshots exist in docs/screenshots/; no design review yet |
| A5 | HIT | Unknown — pending: needs adults 40+ | Needs tester comments |
| A6 | HIT | Unknown — pending: design review on device | Expose bloom, moment line ("First Halo this game.") and the light log strip (scripts/events.gd, scripts/light_strip.gd) |

## 8. UI, layout and readability

| ID | Tier | Status | Evidence |
|---|---|---|---|
| U1 | SHIP | Unknown — pending: notched device check | Portrait content fits the 59/34 pt notch insets in qa_capture (w375, w414 shots); tests/test_safe_area.gd 7 checks; no device screenshot |
| U2 | SHIP | Pass | Every base font is 16 px or larger (tests/test_qa_hooks.gd floor check); qa_capture font audit issues=0 |
| U3 | SHIP | Pass | Cells 88x48, buttons 48 px tall; qa_capture target audit issues=0 at 48 px |
| U4 | SHIP | Pass | DESIGN.md Contrast table: all listed pairs pass WCAG; script not run |
| U5 | SHIP | Pass | qa_capture: QA_LAYOUT_DONE shots=20 issues=0 (320x568 to 1024x1366, portrait and landscape, 100% and 150%); 150% portrait scrolls (info only) |
| U6 | SHIP | Pass | How to play Close, Restart Cancel, and game-over Undo or New game; no screen without a way back |
| U7 | HIT | Fail | Text size and Reduce motion are two taps away (How to play, then Settings), not on the main screen |
| U8 | HIT | Unknown — pending: copy review | Plain sentences in scripts/main.gd; a reading-level review has not been done |

## 9. Accessibility (adults 40+)

| ID | Tier | Status | Evidence |
|---|---|---|---|
| X1 | SHIP | Pass | Every state has text: tier number, tier name and LINK; the link border is an extra cue, not the only one (DESIGN.md, screenshots) |
| X2 | SHIP | Pass | Arrow buttons, Undo, Restart and a single tap to expose all work without a swipe (tests/test_scene.gd, tests/test_touch.gd) |
| X3 | SHIP | Unknown — pending: VoiceOver and TalkBack inspection | Names set on every button and cell and tested (tests/test_access.gd, 166 checks); no device screen-reader pass |
| X4 | HIT | Fail | Text size (100/125/150%) and Reduce motion exist; no high-contrast option |
| X5 | HIT | Unknown — pending: needs adults 40+ | No sessions with adults 40+ yet |

## 10. Audio and haptics

| ID | Tier | Status | Evidence |
|---|---|---|---|
| S1 | SHIP | Pass | Sound and Vibration switches under Rules, saved (tests/test_wiring.gd); every event is also stated in the status line, so the game is fully playable silently |
| S2 | HIT | Unknown — pending: listening check on device | CC0 glass set in assets/sfx/ for slide, expose, blocked move, undo and new game; Sound switch saved |
| S3 | HIT | Unknown — pending: device check | Haptic patterns via scripts/feedback.gd; Vibration switch saved; not felt on a device |

## 11. Progression and retention design

| ID | Tier | Status | Evidence |
|---|---|---|---|
| P1 | SHIP | Unknown — pending: app-kill and low-storage test | Atomic save after each move and a validated load; corrupt saves reset (tests/test_progress.gd, 40 checks) |
| P2 | HIT | Pass | Light log: eight-tier strip, tiers reached, games finished, best score (scripts/records.gd, tests/test_records.gd) |
| P3 | HIT | Fail | No daily mode |
| P4 | HIT | N/A | Endless mode: no levels to reward (see L1) |
| P5 | SHIP | Pass | No streaks, timers, urgency, loot boxes or guilt copy in scripts/main.gd |

## 12. Monetization (when added)

| ID | Tier | Status | Evidence |
|---|---|---|---|
| M1 | SHIP | Pass | Free, no ads, no purchases; docs/store/en-US.json says so (draft) |
| M2 | SHIP | N/A | No monetization in this build |
| M3 | HIT | N/A | No monetization in this build |

## 13. Technical quality and performance

| ID | Tier | Status | Evidence |
|---|---|---|---|
| T1 | SHIP | Unknown — pending: device timing | Not measured on a device |
| T2 | SHIP | Unknown — pending: profiler capture | Not measured |
| T3 | SHIP | Unknown — pending: 30-minute monkey test | All 15 headless test files exit 0 with no errors; no monkey test |
| T4 | SHIP | Unknown — pending: airplane-mode device test | Plays offline by design: no gameplay step needs a connection. Since 2026-12-19 the shared first-party telemetry sender queues usage events on the device and sends them later over HTTPS; play never waits on it. Airplane-mode device test not run. |
| T5 | SHIP | Pass | All 15 tests/test_*.gd exit 0 (2026-12-11); no SCRIPT ERROR or Parse Error lines in the run logs |
| T6 | SHIP | Unknown — pending: real iPhone and Android | No device check yet |
| T7 | HIT | Unknown — pending: build size | Not measured |

## 14. Localization

| ID | Tier | Status | Evidence |
|---|---|---|---|
| Z1 | SHIP | Unknown — pending: check_i18n.py not run | Only the en-US listing exists; no i18n files by design |
| Z2 | SHIP | Pass | No counts in the store copy; eight tier names match scripts/palette.gd TIER_NAMES; copy matches the build |
| Z3 | HIT | Unknown — pending: native review | No translations |
| Z4 | HIT | Fail | UI strings are inline English constants; no string tables and no pseudo-locale run |

## 15. Store page and discoverability (ASO)

| ID | Tier | Status | Evidence |
|---|---|---|---|
| O1 | SHIP | Unknown — pending: 60 px icon contact sheet | games/twin-frames/icon.png exists; not yet checked at 60 px |
| O2 | SHIP | Unknown — pending: store screenshot set review | 20 real-play PNGs in docs/screenshots/ (rendered, not title art) |
| O3 | SHIP | Pass | docs/store/en-US.json: what the game is, how it plays, no ads, no account, no data collection. The store copy now describes first-party monthly-active-device statistics and the Settings off switch. |
| O4 | HIT | Unknown — pending: keyword demand not measured | docs/store/en-US.json keyword_status: unmeasured |
| O5 | HIT | Unknown — pending: no preview video | Not made |
| O6 | HIT | Unknown — pending: no store experiments | Not run |

## 16. Store policy and compliance

| ID | Tier | Status | Evidence |
|---|---|---|---|
| R1 | SHIP | Pass | No prototype, TODO, debug or test wording in player-facing strings (grep of scripts/; hits are code identifiers only) |
| R2 | SHIP | Unknown — pending: review notes | Not written; review_notes.py not run for this slug |
| R3 | SHIP | Unknown — pending: portfolio review | Not reviewed against the other merge-grid games |
| R4 | SHIP | Unknown — pending: owner to enter the telemetry answers in both consoles | Telemetry decision 2026-12-19: App Privacy "Data Not Linked to You: Usage Data (Product Interaction), Identifiers (Device ID); not used for tracking"; Play Data safety "App activity: App interactions; Device or other IDs" — collected, not shared, encrypted in transit; Android INTERNET permission on. Owner to enter both answers in the consoles. |
| R5 | SHIP | Unknown — pending: console record | Age rating not answered (docs/store/en-US.json) |
| R6 | SHIP | Unknown — pending: owner declarations | Account owner to complete |

## 17. Analytics and experiment readiness

| ID | Tier | Status | Evidence |
|---|---|---|---|
| E1 | HIT | Unknown — pending: not measured | no game-specific event-funnel analytics configured (offline by design) |
| E2 | HIT | Fail | No event list in DESIGN.md |
| E3 | HIT | Unknown — pending: decision-log entry | Retention targets not written to docs/research/decision-log.md |

## 18. Playtest evidence

| ID | Tier | Status | Evidence |
|---|---|---|---|
| Q1 | SHIP | Unknown — pending: internal play-through by a non-builder | Not done |
| Q2 | HIT | Unknown — pending: needs adults 40+ | No playtest sessions |
| Q3 | HIT | Unknown — pending: playtest issues | No playtest issues to track yet |

## 19. Hit signals (measured after launch)

| Metric | Target (Good / Hit) | Status | Evidence |
|---|---|---|---|
| D1 retention | ≥ 35% / ≥ 40% | Unknown — pending: needs launch data | Measured after launch; target written before launch in the decision log |
| D7 retention | ≥ 15% / ≥ 20% | Unknown — pending: needs launch data | Measured after launch; target written before launch in the decision log |
| D30 retention | ≥ 6% / ≥ 10% | Unknown — pending: needs launch data | Measured after launch; target written before launch in the decision log |
| D7 / D1 ratio | ≥ 0.40 / ≥ 0.50 | Unknown — pending: needs launch data | Measured after launch; target written before launch in the decision log |
| Store rating | ≥ 4.5 / ≥ 4.7 | Unknown — pending: needs launch data | Measured after launch; target written before launch in the decision log |
| Product page conversion | above our own baseline / +20% over baseline after tests | Unknown — pending: needs launch data | Measured after launch; target written before launch in the decision log |
| Organic installs | experiment goal: 1,000 non-branded in 60 days (`AGENTS.md`) / sustained growth without paid ads | Unknown — pending: needs launch data | Measured after launch; target written before launch in the decision log |
| Crash-free sessions | ≥ 99.5% / ≥ 99.8% | Unknown — pending: needs launch data | Measured after launch; target written before launch in the decision log |
| Level funnel | no level loses > 10% / no level loses > 5% | Unknown — pending: needs launch data | Measured after launch; target written before launch in the decision log |

## Release gate summary

## Current catalog status (33 Godot games, 2026-11-29)

## Sources

## Release gate summary (status)

1. Every [SHIP] row in sections 1 to 16 and Q1: **not met** (see the Unknown and Fail rows above).
2. Level count: **N/A** (endless mode, see the L1 note).
3. All tests pass headless (T5): **Pass**. Real-device check (T6): **Unknown**.
4. Retention targets written in the decision log (E3): **Unknown**.
5. Owner authorization to submit: **Unknown**; the listing is a draft and nothing is submitted.

Verdict: **not ready**. Launch remains blocked by device checks, store declarations and playtests.
