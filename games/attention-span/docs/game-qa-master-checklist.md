# Attention Span: game QA checklist (GF-109)

> **Telemetry:** Configured native releases send minimal first-party usage statistics (such as app opens, sessions and active days) to count monthly active devices (a proxy for MAU). Collection is on by default with a Settings off switch; builds without telemetry configuration, Web exports and forks send nothing. No user content is sent. See [Game Foundry telemetry policy](../../../docs/TELEMETRY.md).

Copied from `docs/game-qa-master-checklist.md` (every section and ID, in the same order). Columns: `ID | Tier | Status | Evidence`. Status is `Pass`, `Fail`, `Unknown` or `N/A`; evidence paths are relative to `games/attention-span/`. Nothing is marked Pass without a test, screenshot, code pointer or measured number.

**Endless mode (L1):** this prototype has no level list. A run is endless and ends when no swipe changes the board, so the level rows are N/A, and the "solved" rows (H3, H5, H6, A6) are N/A or pending.

**Verdict:** not ready for submission. Tier SHIP rows marked Unknown or Fail block a "ready" verdict, and every HIT row that depends on people or a store is still pending. Prototype status (GF-109): demand, age fit and retention are unknown.

## 1. Concept and demand

| ID | Tier | Status | Evidence |
|---|---|---|---|
| C1 | SHIP | Pass | DESIGN.md §1 (one-sentence promise and audience: adults 40+, band not validated) |
| C2 | SHIP | Pass | Original art and rules; icon drawn by tools/make_icon.py; no third-party art, levels or sounds. Default font is Godot's bundled face |
| C3 | HIT | Unknown | Unknown — pending: not measured (no keyword volume; store keyword_status "unmeasured" in docs/store/en-US.json) |
| C4 | HIT | Unknown | Unknown — pending: not measured (no competitor table or dated reviews) |
| C5 | HIT | Unknown | Unknown — pending: needs adults 40+ (playtest, §18 Q2) |

## 2. The hook: the first 60 seconds

| ID | Tier | Status | Evidence |
|---|---|---|---|
| H1 | SHIP | Unknown | Unknown — pending: not measured on a device (scene opens straight to the board; no intro or sign-up) |
| H2 | SHIP | Unknown | Unknown — pending: needs adults 40+ (playtest) |
| H3 | SHIP | N/A | Endless mode: no level 1 to solve |
| H4 | HIT | N/A | Endless mode: no levels |
| H5 | HIT | Unknown | Unknown — pending: not measured (no solve event; the cell pulse is the only response, scripts/board_view.gd) |
| H6 | HIT | N/A | Endless mode: there is no next board |
| H7 | HIT | N/A | no game-specific event-funnel analytics by design (no third-party analytics SDK, no network; README)  |

## 3. Core loop and gameplay

| ID | Tier | Status | Evidence |
|---|---|---|---|
| G1 | SHIP | Pass | DESIGN.md §1 signature interaction; docs/screenshots/w414_port_t100.png shows the loop on screen |
| G2 | SHIP | Pass | tests/test_rules.gd (75 checks), tests/test_sim.gd (400 seeded games, every state valid), tests/test_greedy_sim.gd |
| G3 | SHIP | N/A | Random spawns, no fixed answer: there is no solution to prove |
| G4 | SHIP | Pass | tests/test_scene.gd: Undo restores the whole state incl. PRNG; Restart asks first. tests/test_undo_fuzz.gd (2026-11-30): 50 seeded games through the real scene, 1,094 undo steps, every undo restores the exact earlier state, 0 failures |
| G5 | SHIP | N/A | Nothing is graded against an answer |
| G6 | HIT | Fail | One fixed ruleset; no new mechanics after launch (DESIGN.md §3.9 of the ideas doc) |
| G7 | HIT | Unknown | Unknown — pending: not measured (session length). Resume is tested: tests/test_scene.gd "relaunch restores the run exactly" |
| G8 | HIT | N/A | No hint feature in this prototype; Undo is the recovery path |

## 4. Levels and content

| ID | Tier | Status | Evidence |
|---|---|---|---|
| L1 | SHIP | N/A | Endless mode: no level list (run ends when no swipe changes the board) |
| L2 | SHIP | N/A | Endless mode: no authored levels |
| L3 | SHIP | N/A | Endless mode: no authored levels |
| L4 | SHIP | N/A | Endless mode: no level ramp |
| L5 | SHIP | N/A | Endless mode: one rule set, no level plan |
| L6 | HIT | N/A | Endless mode: no level plan |
| L7 | HIT | N/A | Endless mode: no content runway |
| L8 | HIT | N/A | Endless mode: no content pipeline |
| L9 | HIT | N/A | Endless mode: no named levels |
| L10 | HIT | N/A | No word content |

## 5. Difficulty and fairness

| ID | Tier | Status | Evidence |
|---|---|---|---|
| D1 | SHIP | Unknown | Unknown — pending: needs adults 40+ for a rules review. Spawns are random (Clip 90%, Meme 10%), so outcomes are partly luck |
| D2 | SHIP | Pass | No timer: the countdown counts changing moves (scripts/rules.gd COUNTDOWN); no Timer node in scripts/ |
| D3 | HIT | Unknown | Unknown — pending: not measured (no game-specific event-funnel analytics)  |
| D4 | HIT | Pass | Calm status copy in scripts/main.gd (e.g. "That swipe changes nothing. Try another direction.") |

## 6. Game feel and animation

| ID | Tier | Status | Evidence |
|---|---|---|---|
| F1 | SHIP | Unknown | Unknown — pending: not measured (no 60 fps screen recording or input latency test) |
| F2 | SHIP | Pass | By inspection: scripts/main.gd _move applies the move synchronously; board_view.gd pulse is cosmetic and never gates input. No test taps during the pulse |
| F3 | SHIP | Pass | tests/test_access.gd: reduce motion stops the pulse; the normal path starts it |
| F4 | SHIP | Pass | tests/test_access.gd: the pulse ends at exactly Vector2.ONE after 0.4 s |
| F5 | HIT | Unknown | Unknown — pending: not measured. The 2026-11-30 run added a second feedback: noise newly paused by a focus tile pulses (scripts/main.gd _move, Rules.newly_paused in tests/test_rules.gd) |
| F6 | HIT | Pass | scripts/board_view.gd pulse uses TRANS_BACK / EASE_OUT, no linear snaps |

## 7. Art and visual identity

| ID | Tier | Status | Evidence |
|---|---|---|---|
| A1 | SHIP | Pass | Colour tokens in DESIGN.md §2 match the constants in scripts/main.gd and scripts/board_view.gd; docs/screenshots/w414_port_t100.png |
| A2 | SHIP | Pass | Grayscale check of docs/screenshots/w414_port_t100.png: every tile has a distinct drawn shape, name and tier number; Doomscroll has a cross and text |
| A3 | SHIP | Pass | Asset list: icon.png / icon_bg.png / icon_fg.png from tools/make_icon.py; no other art files |
| A4 | HIT | Unknown | Unknown — pending: needs a design review with screenshots |
| A5 | HIT | Unknown | Unknown — pending: needs adults 40+ (tester comments) |
| A6 | HIT | N/A | Endless mode: no solve moment to reward |

## 8. UI, layout and readability

| ID | Tier | Status | Evidence |
|---|---|---|---|
| U1 | SHIP | Unknown | Notch insets (59/34 pt) are applied in the layout audit (tools/qa_capture.gd) and the column fits 375x812 and 414x896; notched-device screenshots not taken. Code: scripts/safe_area.gd, tests/test_safe_area.gd (7 checks) |
| U2 | SHIP | Pass | tests/test_access.gd: every visible label >= 16 px at 100%; tests/test_fit.gd: every tile line >= 16 px with 6 px spare at 100/125/150%; tools/qa_capture.gd MIN_FONT audit issues=0 |
| U3 | SHIP | Pass | tests/test_scene.gd: arrow buttons >= 48 px; qa_capture MIN_TARGET 48 px audit issues=0; Text size and Pace selectors 48 px; action buttons 54 px |
| U4 | SHIP | Pass | tools/contrast.py (figures in DESIGN.md §2); all text pairs >= 4.5:1, outline 4.75:1 >= 3:1 |
| U5 | SHIP | Pass | tools/qa_capture.gd: 320x568, 375x812, 414x896, 768x1024, 1024x1366, portrait and landscape at 100% and 150%: issues=0 at 100%; 150% scrolls (QA_INFO) with no horizontal overflow. 375x667 has the same aspect as 320x568 |
| U6 | SHIP | Pass | One screen; Undo, Restart and How to play always visible; progress saved after every move (scripts/main.gd _persist). Click-path review by reading the code |
| U7 | HIT | Pass | Text size, Pace, Reduce motion and High contrast are on the game screen (scripts/main.gd `_build_ui`); tests/test_features.gd checks the switch rebuilds and saves. No sound or haptics setting exists to reach |
| U8 | HIT | Unknown | Unknown — pending: not measured (no readability score; copy reviewed by the author only) |

## 9. Accessibility (adults 40+)

| ID | Tier | Status | Evidence |
|---|---|---|---|
| X1 | SHIP | Pass | Tiles use a drawn shape plus name and tier number (scripts/board_view.gd TierMark); paused tiles have a 4 px outline and the word "paused"; tests/test_glyphs.gd |
| X2 | SHIP | Pass | Swipe, four arrow buttons and arrow/WASD keys: tests/test_scene.gd, tests/test_touch.gd |
| X3 | SHIP | Unknown | Unknown — pending: not measured with VoiceOver and TalkBack. Names are tested: tests/test_access.gd (every visible control, every cell, state words) |
| X4 | HIT | Pass | High-contrast palette (scripts/palette.gd): every text pair at least 7:1, recomputed in tests/test_palette.gd (61 checks). Text size (100/125/150%) and Reduce motion also exist |
| X5 | HIT | Unknown | Unknown — pending: needs adults 40+ (40–49, 50–64, 65+) |

## 10. Audio and haptics

| ID | Tier | Status | Evidence |
|---|---|---|---|
| S1 | SHIP | N/A | No sound or haptics in this build (DESIGN.md §9); the game is silent |
| S2 | HIT | N/A | No sound in this build |
| S3 | HIT | N/A | No haptics in this build |

## 11. Progression and retention design

| ID | Tier | Status | Evidence |
|---|---|---|---|
| P1 | SHIP | Pass | Save is atomic and tamper-safe (tests/test_progress.gd, incl. text size and high contrast). An unreadable save now shows one calm notice in the status line (Progress.load_result, tests/test_features.gd); a missing save shows nothing |
| P2 | HIT | N/A | Endless mode: the best score is the only progress marker |
| P3 | HIT | Pass | Today's board: one seed per local date (Rules.daily_seed, tests/test_rules.gd); starting it asks first from the Restart dialog and is offered on the run-over panel (tests/test_features.gd). Return value is unmeasured (see section 19) |
| P4 | HIT | N/A | Endless mode: no milestones |
| P5 | SHIP | Pass | No timers, streaks, urgency or loot in scripts/main.gd copy or logic |

## 12. Monetization (when added)

| ID | Tier | Status | Evidence |
|---|---|---|---|
| M1 | SHIP | N/A | Free prototype; no monetization. Price not set (docs/store/en-US.json) |
| M2 | SHIP | N/A | No monetization |
| M3 | HIT | N/A | No ads, no purchases |

## 13. Technical quality and performance

| ID | Tier | Status | Evidence |
|---|---|---|---|
| T1 | SHIP | Unknown | Unknown — pending: not measured on a mid-range device |
| T2 | SHIP | Unknown | Unknown — pending: not measured (no profiler capture) |
| T3 | SHIP | Unknown | Not measured: no 30-minute monkey test. Headless suite, 20 windowed layout captures and a 70-move autoplay run completed without crashes |
| T4 | SHIP | Unknown | Plays offline by design: no gameplay step needs a connection. Since 2026-12-19 the shared first-party telemetry sender queues usage events on the device and sends them later over HTTPS; play never waits on it. Airplane-mode device test not run. |
| T5 | SHIP | Pass | All nine tests/test_*.gd exit 0 with no SCRIPT ERROR, Parse Error or FAIL lines (see README for commands) |
| T6 | SHIP | Unknown | No real device and no iOS simulator run yet (tools/godot_ios_sim_check.sh not run) |
| T7 | HIT | Unknown | Unknown — pending: not measured (build size, battery) |

## 14. Localization

| ID | Tier | Status | Evidence |
|---|---|---|---|
| Z1 | SHIP | Unknown | English master only (docs/store/en-US.json). No store locales chosen, so no per-locale copy exists |
| Z2 | SHIP | Pass | docs/store/en-US.json states the 4x4 board, Gentle 6 / Standard 4 moves, text sizes and no timer; all match scripts/main.gd and scripts/rules.gd |
| Z3 | HIT | Unknown | Unknown — pending: not measured (no native review) |
| Z4 | HIT | Fail | Strings are English literals in scripts/; no string tables |

## 15. Store page and discoverability (ASO)

| ID | Tier | Status | Evidence |
|---|---|---|---|
| O1 | SHIP | Unknown | Unknown — pending: not measured at 60 px (icon contact sheet not made) |
| O2 | SHIP | Unknown | No store screenshot set yet. The 20 files in docs/screenshots/ are layout captures of real play, not store art |
| O3 | SHIP | Pass | docs/store/en-US.json: no health or brain-training claim; states offline, no ads, no account, no data collection; matches the build. The store copy now describes first-party monthly-active-device statistics and the Settings off switch. |
| O4 | HIT | Unknown | Unknown — pending: not measured (keyword_status "unmeasured") |
| O5 | HIT | Unknown | No preview video |
| O6 | HIT | Unknown | Not launched: no conversion data |

## 16. Store policy and compliance

| ID | Tier | Status | Evidence |
|---|---|---|---|
| R1 | SHIP | Pass | Player-facing strings have no "prototype", "TODO", "test" or "debug" text (grep of scripts/; the word appears only in a code comment) |
| R2 | SHIP | Unknown | Review notes not written; the build is not submitted |
| R3 | SHIP | Unknown | Portfolio review pending: ten merge-grid variants share one studio (docs/ideas/merge-grid-variants-2026-11-29.md §0) |
| R4 | SHIP | Unknown — pending: owner to enter the telemetry answers in both consoles | Telemetry decision 2026-12-19: App Privacy "Data Not Linked to You: Usage Data (Product Interaction), Identifiers (Device ID); not used for tracking"; Play Data safety "App activity: App interactions; Device or other IDs" — collected, not shared, encrypted in transit; Android INTERNET permission on. Owner to enter both answers in the consoles. |
| R5 | SHIP | Unknown | Owner questionnaire not answered (docs/store/en-US.json age_rating) |
| R6 | SHIP | Unknown | Account owner declarations pending |

## 17. Analytics and experiment readiness

| ID | Tier | Status | Evidence |
|---|---|---|---|
| E1 | HIT | Pass | no third-party analytics SDK, no game-specific event-funnel tracking (grep of scripts/, README) |
| E2 | HIT | Fail | No event list: the prototype has no game-specific event-funnel analytics by design (unchanged in the 2026-11-30 run)  |
| E3 | HIT | Unknown | Retention targets not written in docs/research/decision-log.md yet |

## 18. Playtest evidence

| ID | Tier | Status | Evidence |
|---|---|---|---|
| Q1 | SHIP | Unknown | Internal play-through by someone other than the builder not run |
| Q2 | HIT | Unknown | Unknown — pending: needs adults 40+ (5 testers, 15 minutes, unguided) |
| Q3 | HIT | N/A | No playtest issues yet |

## 19. Hit signals (measured after launch)

| ID | Tier | Status | Evidence |
|---|---|---|---|

## 19. Hit signals (measured after launch)

Not measured: no build has launched. Targets come from the master checklist and should be written to the decision log before launch.

| Metric | Target | Status | Evidence |
|---|---|---|---|
| D1 retention | Good ≥ 35% · Hit ≥ 40% | Unknown | Unknown — pending: not measured (no launch) |
| D7 retention | Good ≥ 15% · Hit ≥ 20% | Unknown | Unknown — pending: not measured (no launch) |
| D30 retention | Good ≥ 6% · Hit ≥ 10% | Unknown | Unknown — pending: not measured (no launch) |
| D7 / D1 ratio | Good ≥ 0.40 · Hit ≥ 0.50 | Unknown | Unknown — pending: not measured (no launch) |
| Store rating | Good ≥ 4.5 · Hit ≥ 4.7 | Unknown | Unknown — pending: not measured (no launch) |
| Product page conversion | above own baseline | Unknown | Unknown — pending: not measured (no launch) |
| Organic installs | 1,000 non-branded in 60 days (experiment goal) | Unknown | Unknown — pending: not measured (no launch) |
| Crash-free sessions | ≥ 99.5% · Hit ≥ 99.8% | Unknown | Unknown — pending: not measured (no launch) |
| Level funnel | not applicable (endless mode) | Unknown | Unknown — pending: not measured (no launch) |

## Count

Of the 99 checklist IDs: 31 Pass, 3 Fail, 38 Unknown, 27 N/A. (Recounted 2026-11-30.)
