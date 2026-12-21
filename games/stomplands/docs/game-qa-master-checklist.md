# Game QA master checklist: Stomplands (GF-104)

> **Telemetry:** Configured native releases send minimal first-party usage statistics (such as app opens, sessions and active days) to count monthly active devices (a proxy for MAU). Collection is on by default with a Settings off switch; builds without telemetry configuration, Web exports and forks send nothing. No user content is sent. See [Game Foundry telemetry policy](../../../docs/TELEMETRY.md).

Every ID from `docs/game-qa-master-checklist.md`, with its status and evidence for this prototype. Status is `Pass`, `Fail`, `Unknown` or `N/A`. Evidence is a test file, screenshot, measured number or a file in this game. Items that need people or a store are `Unknown — pending: ...`. Nothing here is a claim of a hit.

**Release status: not ready.** Ship gate: the SHIP rows marked Fail or Unknown block release (`Unknown` counts as `Fail`). This is an endless prototype: L1 is a `Fail` as written and needs an owner decision.

**Endless mode (L1):** Stomplands has no level list. The 60-level rule in §4 does not apply as written; the release gate needs an owner decision on whether endless play replaces it.

Legend: SHIP = must pass before store submission. HIT = needed for featuring or paid acquisition.

## 1. Concept and demand

| ID | Tier | Status | Evidence |
|---|---|---|---|
| C1 | SHIP | Fail | DESIGN.md Positioning gives the player promise, but names no adults 40+ band. `age fit not validated`. |
| C2 | SHIP | Pass | Original rules, names and art; icon drawn by `tools/make_icon.py`. Trademark clearance not run (`docs/ideas/merge-grid-variants-2026-11-29.md` §1). |
| C3 | HIT | Unknown | pending: not measured. No keyword volume recorded for the launch storefront. |
| C4 | HIT | Unknown | pending: not measured. No competitor table or dated review quotes. |
| C5 | HIT | Unknown | pending: needs adults 40+ playtest notes (§18). |

## 2. The hook: the first 60 seconds

| ID | Tier | Status | Evidence |
|---|---|---|---|
| H1 | SHIP | Unknown | pending: not measured on a device (cold start stopwatch). |
| H2 | SHIP | Unknown | pending: needs adults 40+ first-time testers. |
| H3 | SHIP | N/A | Endless mode, no level 1 (see L1). |
| H4 | HIT | N/A | Endless mode, no levels (see L1). |
| H5 | HIT | Pass | A hatch, won fight or power up names itself on the moment line and outlines your Giant in gold (`scripts/events.gd`, `tests/test_wiring.gd` hatch check). Device feel not reviewed. |
| H6 | HIT | N/A | Endless mode: the next board is the same run, not a new level. |
| H7 | HIT | N/A | No tutorial steps and no game-specific event-funnel analytics events in the prototype.  |

## 3. Core loop and gameplay

| ID | Tier | Status | Evidence |
|---|---|---|---|
| G1 | SHIP | Pass | Loop is built and drawn in `DESIGN.md` Core loop; `tests/test_scene.gd` `_check_moves`, `tests/test_wiring.gd`. |
| G2 | SHIP | Pass | `tests/test_rules.gd` 57 checks, 0 failures; `tests/test_sim.gd` 200 seeded games, 0 invalid states, all end in game over; `tests/test_greedy_sim.gd` 0 invalid states. |
| G3 | SHIP | Unknown | pending: no solver. Random spawns mean `provably solvable` is not established. |
| G4 | SHIP | Pass | `tests/test_undo_stress.gd`: 1,000 move/undo cycles on 5 seeds unwind to the starting state, determinism checked every 100 cycles (65 checks, 0 failures). Restart confirmed (`tests/test_scene.gd`). |
| G5 | SHIP | N/A | No authored answers; there is no grader. |
| G6 | HIT | Unknown | pending: no mechanic schedule in `DESIGN.md`. |
| G7 | HIT | Unknown | pending: session timings not measured. The save is written after every move (`main.gd` `_move`); a kill-app resume test is not written. |
| G8 | HIT | Pass | Suggest button: one-move look-ahead with a plain reason and the arrow focused (`scripts/hint.gd`; `tests/test_hint.gd` 1206 checks: always a changing side over 200 positions, pure, deterministic; hint-following median score 1137 vs random 1017). Not player-validated. |

## 4. Levels and content

| ID | Tier | Status | Evidence |
|---|---|---|---|
| L1 | SHIP | Fail | Endless mode: no level list, so the 60-level count does not apply as written. Owner decision needed before any submission. |
| L2 | SHIP | N/A | Endless mode, no levels, no generator (see L1). |
| L3 | SHIP | N/A | Endless mode, no levels (see L1). |
| L4 | SHIP | N/A | Endless mode, no levels (see L1). |
| L5 | SHIP | N/A | Endless mode, no levels (see L1). |
| L6 | HIT | N/A | Endless mode, no levels (see L1). |
| L7 | HIT | N/A | Endless mode, no levels (see L1). |
| L8 | HIT | N/A | Endless mode, no level generator (see L1). |
| L9 | HIT | N/A | Endless mode, no level names (see L1). |
| L10 | HIT | N/A | No word content. |

## 5. Difficulty and fairness

| ID | Tier | Status | Evidence |
|---|---|---|---|
| D1 | SHIP | Unknown | pending: rules review. Spawns are seeded draws (`scripts/prng.gd`), visible on the board. |
| D2 | SHIP | Pass | No timer in the code (no `Timer` nodes; the only timer is the scene test watchdog). `DESIGN.md` says no timers. |
| D3 | HIT | Unknown | Unknown — pending: not measured (player completion curve). |
| D4 | HIT | Pass | Game-over copy is calm: "No move can change your city any more." (`main.gd` `_refresh`). Moves that change nothing are ignored, with no error. |

## 6. Game feel and animation

| ID | Tier | Status | Evidence |
|---|---|---|---|
| F1 | SHIP | Fail | A blocked swipe now nudges the board 6 px and says "Nothing can slide that way" (`tests/test_wiring.gd`, `tests/test_motion.gd`). No 60 fps device recording yet. |
| F2 | SHIP | Pass | Moves apply synchronously in `main.gd` `_move`; the 0.12 s fade never gates input. Taps during the fade are not tested. |
| F3 | SHIP | Pass | `tests/test_motion.gd`: with Reduce motion on, 12 real moves leave the board at white and start no tween; a blocked move under Reduce motion starts no nudge (`tests/test_wiring.gd`). |
| F4 | SHIP | Pass | `tests/test_motion.gd`: pulse ends at `Color.WHITE`, nudge ends at offset zero with the board position unchanged. |
| F5 | HIT | Fail | No solve moment, sound or haptics. Only the fade. |
| F6 | HIT | Pass | Pulse and nudge use cubic ease-out (`board_view.gd`); motion table in `DESIGN.md`. |

## 7. Art and visual identity

| ID | Tier | Status | Evidence |
|---|---|---|---|
| A1 | SHIP | Pass | Palette tokens in `scripts/palette.gd` match `DESIGN.md`; default font only. Reviewed in `docs/screenshots/`. |
| A2 | SHIP | Pass | Every cell shows name, glyph and tier number (`board_view.gd` `_draw_cell`). Grayscale capture not run. |
| A3 | SHIP | Pass | Original `icon.png` from `tools/make_icon.py`; Godot default font; no third-party art or sound. |
| A4 | HIT | Unknown | pending: design review by a second person with the screenshots. |
| A5 | HIT | Unknown | Unknown — pending: needs adults 40+ (tester comments on tone). |
| A6 | HIT | Pass | Gold outline around your Giant after a hatch, won fight or power up, plus the named moment (`board_view.gd` `set_highlight`). Second-person design review not done. |

## 8. UI, layout and readability

| ID | Tier | Status | Evidence |
|---|---|---|---|
| U1 | SHIP | Unknown | pending: notched-device screenshot. The QA fit check passes with 59/34 px insets (`docs/screenshots/`); `tests/test_safe_area.gd` 7 checks. |
| U2 | SHIP | Pass | `tests/test_scene.gd` `_check_layout`: every label and button is 16 px or larger at 100%. Buttons 17 px. |
| U3 | SHIP | Pass | Arrows and actions 52 px, Reduce motion 48 px, Text size 52 px (`tests/test_scene.gd`). Cells about 67 px at 352 px board. |
| U4 | SHIP | Pass | `tests/test_scene.gd` `_check_palette`: 13 text pairs, all at least 4.5:1. |
| U5 | SHIP | Pass | `tools/qa_capture.gd` run windowed: `QA_LAYOUT_DONE shots=20 issues=0` (320, 375, 414, 768, 1024; portrait and landscape; 100% and 150%). |
| U6 | SHIP | Pass | How to play has Close; game over has New game; Restart asks first (`tests/test_scene.gd`). |
| U7 | HIT | Pass | Text size and Reduce motion sit under the buttons on the game screen (`docs/screenshots/w414_port_t100.png`). |
| U8 | HIT | Unknown | pending: copy review for reading level. |

## 9. Accessibility (adults 40+)

| ID | Tier | Status | Evidence |
|---|---|---|---|
| X1 | SHIP | Pass | Each cell has name, glyph and tier; each Giant has a title and a number. No colour-only cue. Grayscale and colour-blind captures not run. |
| X2 | SHIP | Pass | Arrow buttons and keyboard make every move without a swipe (`tests/test_scene.gd` `_check_moves`). |
| X3 | SHIP | Unknown | pending: VoiceOver and TalkBack not run. Names are checked by `tests/test_access.gd` (13 checks). |
| X4 | HIT | Fail | Text size 100/125/150% and Reduce motion exist. No high-contrast option (target 7:1). |
| X5 | HIT | Unknown | Unknown — pending: needs adults 40+ (bands 40-49, 50-64, 65+). |

## 10. Audio and haptics

| ID | Tier | Status | Evidence |
|---|---|---|---|
| S1 | SHIP | Pass | Silent by design (`DESIGN.md` Sound and haptics). Fully playable; nothing plays, so there are no toggles. |
| S2 | HIT | Fail | No sound in the prototype. |
| S3 | HIT | Fail | No haptics in the prototype. |

## 11. Progression and retention design

| ID | Tier | Status | Evidence |
|---|---|---|---|
| P1 | SHIP | Pass | `tests/test_progress.gd` 22 checks (round trip, tampered file reset); `tests/test_settings.gd` 12 checks (corrupt settings reset). Save after every move. App-kill and low-storage tests not run. |
| P2 | HIT | Fail | Score, Best and City records (tallest building, Giants hatched, Wild Giants defeated, games finished; `scripts/records.gd`, `tests/test_records.gd`). No journey map. |
| P3 | HIT | Fail | No daily puzzle or daily set. |
| P4 | HIT | Pass | First Downtown, Tower and Skyscraper are lifetime records announced once on the moment line (`Records.broken`, `tests/test_records.gd`). |
| P5 | SHIP | Pass | No streaks, timers, purchases or guilt copy (`main.gd`, `DESIGN.md`). |

## 12. Monetization (when added)

| ID | Tier | Status | Evidence |
|---|---|---|---|
| M1 | SHIP | N/A | No monetization. Store copy says no ads and no account. |
| M2 | SHIP | N/A | No monetization. |
| M3 | HIT | N/A | No monetization. |

## 13. Technical quality and performance

| ID | Tier | Status | Evidence |
|---|---|---|---|
| T1 | SHIP | Unknown | Unknown — pending: not measured (device cold start). |
| T2 | SHIP | Unknown | Unknown — pending: not measured (profiler capture). |
| T3 | SHIP | Unknown | pending: 30-minute monkey test not run. All headless tests exit 0 with no script errors. |
| T4 | SHIP | Pass | Plays offline by design: no gameplay step needs a connection. Since 2026-12-19 the shared first-party telemetry sender queues usage events on the device and sends them later over HTTPS; play never waits on it. Airplane-mode device test not run. |
| T5 | SHIP | Pass | All 17 test files exit 0 with no `SCRIPT ERROR` or `Parse Error` lines (see report). |
| T6 | SHIP | Unknown | pending: real iPhone and Android not run. |
| T7 | HIT | Unknown | Unknown — pending: not measured (build size). |

## 14. Localization

| ID | Tier | Status | Evidence |
|---|---|---|---|
| Z1 | SHIP | Unknown | pending: `check_i18n.py` not run. English only, no i18n files by design. |
| Z2 | SHIP | Pass | `docs/store/en-US.json` describes the 5x5 board and states no level counts. |
| Z3 | HIT | Unknown | pending: no second locale and no native review. |
| Z4 | HIT | Fail | UI strings are hard-coded English; no string tables. |

## 15. Store page and discoverability (ASO)

| ID | Tier | Status | Evidence |
|---|---|---|---|
| O1 | SHIP | Unknown | Unknown — pending: not measured (60 px icon contact sheet). |
| O2 | SHIP | Unknown | pending: store screenshot set not made. `docs/screenshots/` holds layout captures of real play. |
| O3 | SHIP | Pass | `docs/store/en-US.json` says only what is built: no ads, no account, no network, prototype status. The store copy now describes first-party monthly-active-device statistics and the Settings off switch. |
| O4 | HIT | Unknown | pending: keyword volume not measured (`keyword_status` unmeasured). |
| O5 | HIT | Unknown | pending: no preview video. |
| O6 | HIT | Unknown | pending: no store-page test. |

## 16. Store policy and compliance

| ID | Tier | Status | Evidence |
|---|---|---|---|
| R1 | SHIP | Pass | Grep of player-facing strings in `scripts/main.gd` finds no `prototype`, `TODO`, `test` or `debug` text. |
| R2 | SHIP | Unknown | pending: review notes not written (`tools/store_catalog/review_notes.py` not run). |
| R3 | SHIP | Unknown | pending: portfolio review (33 games on one account; Apple 4.3 risk). |
| R4 | SHIP | Unknown — pending: owner to enter the telemetry answers in both consoles | Telemetry decision 2026-12-19: App Privacy "Data Not Linked to You: Usage Data (Product Interaction), Identifiers (Device ID); not used for tracking"; Play Data safety "App activity: App interactions; Device or other IDs" — collected, not shared, encrypted in transit; Android INTERNET permission on. Owner to enter both answers in the consoles. |
| R5 | SHIP | Unknown | pending: store console age rating record. |
| R6 | SHIP | Unknown | pending: account owner declarations. |

## 17. Analytics and experiment readiness

| ID | Tier | Status | Evidence |
|---|---|---|---|
| E1 | HIT | Unknown | pending: not launched. No game-specific event-funnel analytics exists in the code.  |
| E2 | HIT | Pass | Event list in `DESIGN.md` Event list (E2); in-game events produced by `Events.describe`. No game-specific event-funnel analytics in the build.  |
| E3 | HIT | Unknown | pending: retention targets not yet written to `docs/research/decision-log.md`. |

## 18. Playtest evidence

| ID | Tier | Status | Evidence |
|---|---|---|---|
| Q1 | SHIP | Unknown | pending: internal play-through by someone other than the builder. |
| Q2 | HIT | Unknown | Unknown — pending: needs adults 40+ (5 testers, 15 minutes each). |
| Q3 | HIT | Unknown | pending: no playtest issue list yet. |

## Sources

Criteria, tiers and sources are those of `docs/game-qa-master-checklist.md` (see that file for links).
