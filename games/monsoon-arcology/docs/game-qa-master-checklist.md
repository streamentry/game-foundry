## Read this first (copied from the master checklist)

- **No checklist guarantees a hit.** A hit is a market result: players find the game, enjoy it, come back, and tell others. This list removes the reasons good games fail (confusion, bugs, thin content, ugly or unreadable screens, a weak store page) and defines the measurements that prove or disprove a hit. A game that passes every **Ship gate** is *ready*; it is a *hit* only when the **Hit signals** in §19 are measured and met.
- **Every item needs evidence**, not opinion: a test result, a screenshot, a measured number, a playtest note. Mark each item `Pass`, `Fail`, or `Unknown` (never guess; `Unknown` counts as `Fail` for a Ship gate).
- **Two tiers:**
  - **[SHIP]**: must pass before store submission. One failure blocks release.
  - **[HIT]**: what separates a good game from a chart game. Aim to pass most at launch; they become required for featuring, paid acquisition or a sequel.
- Do the sections in order. A game that fails §1–§4 should not get art or store polish yet (`AGENTS.md`: simplify and test before polishing).

---
# Game QA Master Checklist: Monsoon Arcology (GF-110)

> **Telemetry:** Configured native releases send minimal first-party usage statistics (such as app opens, sessions and active days) to count monthly active devices (a proxy for MAU). Collection is on by default with a Settings off switch; builds without telemetry configuration, Web exports and forks send nothing. No user content is sent. See [Game Foundry telemetry policy](../../../docs/TELEMETRY.md).

Copied from `docs/game-qa-master-checklist.md`: every section and ID is kept in the same order. Columns are `ID | Tier | Status | Evidence`. Status is Pass, Fail, Unknown or N/A, with a pointer to the evidence (a test file, a screenshot path, or a measured number). Items that need people or a store are `Unknown — pending`. No Pass is claimed without evidence.

**L1 note: endless mode.** This game has no level list. Its run is one endless board that the climate changes every 15 changing moves.

**Status of this build:** not ready to ship. Several [SHIP] rows are Fail or Unknown (see the release gate at the end). The build is a prototype with age fit not validated and demand unknown.

## 1. Concept and demand

| ID | Tier | Status | Evidence |
|---|---|---|---|
| C1 | SHIP | Pass | DESIGN.md Positioning: names the player (adults 40+, a swipe puzzle) and the gain; the age band is still unvalidated |
| C2 | SHIP | Pass | Icon drawn by tools/make_icon.py; tiles and season emblems are drawn in code (scripts/tile_view.gd, scripts/season_icon.gd); no third-party assets. Working title, trademark clearance not run (docs/ideas/merge-grid-variants-2026-11-29.md §1) |
| C3 | HIT | Unknown | Unknown — pending: not measured (docs/store/en-US.json: keyword_status unmeasured) |
| C4 | HIT | Unknown | Unknown — pending: not measured (no competitor table or dated reviews) |
| C5 | HIT | Unknown | Unknown — pending: needs adults 40+ (Q2) |

## 2. The hook: the first 60 seconds

| ID | Tier | Status | Evidence |
|---|---|---|---|
| H1 | SHIP | Unknown | Unknown — pending: not measured on a device. The first screen is the board, with no sign-up or consent wall (tests/test_scene.gd) |
| H2 | SHIP | Unknown | Unknown — pending: needs adults 40+ playtest (Q2) |
| H3 | SHIP | Unknown | Unknown — pending: not measured. No simulated policy reached an Arcology (tests/test_sim.gd, tests/test_greedy_sim.gd: 0 of 200) |
| H4 | HIT | Unknown | Unknown — pending: needs player reactions. The first new rule is the Heatwave at move 15 (scripts/climate.gd SEASON_LENGTH) |
| H5 | HIT | Unknown | Unknown — pending: not measured on a device. The win overlay shows in the same frame (scripts/main.gd _try_move); no sound or haptic exists |
| H6 | HIT | N/A | Endless mode, no next board (see L1). The run continues after the win |
| H7 | HIT | N/A | No tutorial steps; How to play is one overlay and no game-specific event-funnel analytics exist (E1, E2)  |

## 3. Core loop and gameplay

| ID | Tier | Status | Evidence |
|---|---|---|---|
| G1 | SHIP | Pass | Swipe moves, merges, wilts or crushes, spawns, then one message line and the season banner. tests/test_scene.gd (swipe changes the board, forecast, undo); DESIGN.md Puzzle feedback |
| G2 | SHIP | Pass | tests/test_rules.gd 76 checks, 0 failures. Game over only when no move changes the board (scripts/rules.gd has_legal_move); tests/test_sim.gd: 200 of 200 games end cleanly |
| G3 | SHIP | N/A | Not an authored logic puzzle. Spawns are random and there is no solution to check |
| G4 | SHIP | Pass | tests/test_access.gd: 1,000 random swipes, each undone, exact state restored (undo checks ≥ 400, 0 failures) |
| G5 | SHIP | N/A | No answer grading in this game |
| G6 | HIT | Fail | The four seasons repeat the same rules forever and no new mechanic arrives after the first cycle (scripts/climate.gd SEASONS; README Strongest criticism) |
| G7 | HIT | Unknown | Unknown — pending: play length not measured; endless run. Progress saves after every move (scripts/progress.gd, tests/test_progress.gd), so resume is checked at file level only |
| G8 | HIT | Pass | Tip button (scripts/hint.gd): unlimited, one suggested direction with a reason, never reads the RNG. tests/test_hint.gd 1765 checks: every tip changes the board; tip-following median 73 changing moves vs 64 random over 200 seeds (2026-12-04) |

## 4. Levels and content

| ID | Tier | Status | Evidence |
|---|---|---|---|
| L1 | SHIP | N/A | Endless mode: there is no level list. Score and season advance with each changing move |
| L2 | SHIP | N/A | No authored levels. Rules are verified by tests/test_rules.gd |
| L3 | SHIP | N/A | No levels to compare |
| L4 | SHIP | N/A | No level ramp. Difficulty is measured only by simulation: random median 64, greedy median 106 (README) |
| L5 | SHIP | N/A | No levels. Season rules arrive through the forecast (DESIGN.md Puzzle feedback) |
| L6 | HIT | N/A | No levels |
| L7 | HIT | Unknown | Unknown — pending: endless run length not measured by players |
| L8 | HIT | N/A | No generator; spawn odds are constants in scripts/climate.gd |
| L9 | HIT | N/A | No level list. Season and growth names exist (scripts/climate.gd NAMES, scripts/tile_view.gd NAMES) |
| L10 | HIT | N/A | No word content |

## 5. Difficulty and fairness

| ID | Tier | Status | Evidence |
|---|---|---|---|
| D1 | SHIP | Fail | Spawns are random (scripts/rules.gd _spawn), so a board can end without any recovery. The rule targets logic games; this merge is partly random. Owner decision needed: keep and say so, or add a deterministic mode. Eased, not closed (2026-12-04): wilt and crush risks are now drawn on tiles 3 moves ahead, and the Tip avoids moves that could leave no move after the next spawn |
| D2 | SHIP | Pass | No timers: no Timer node or timed rule in scripts/. The only timers are the debug autoplay and tests (DESIGN.md Motion) |
| D3 | HIT | Unknown | Unknown — pending: needs player data. No game-specific event-funnel analytics exist.  |
| D4 | HIT | Pass | Calm messages, e.g. "Nothing moves left. Try another direction." (scripts/main.gd). Owner copy review still pending |

## 6. Game feel and animation

| ID | Tier | Status | Evidence |
|---|---|---|---|
| F1 | SHIP | Unknown | Unknown — pending: 60 fps screen recording not made. Pressed state exists (scripts/main.gd _style_button) |
| F2 | SHIP | Pass | tests/test_access.gd: a second tap during the pop animation still moves the board |
| F3 | SHIP | Pass | tests/test_access.gd: with Reduce motion on, the changed tile does not pop, and play works. The game has no shake or burst |
| F4 | SHIP | Pass | tests/test_access.gd: every tile returns to its exact rest scale after the animation |
| F5 | HIT | Fail | The Arcology win shows text and an overlay only. No sound or haptic exists (DESIGN.md Sound and haptics: none) |
| F6 | HIT | Pass | Tile pop uses TRANS_BACK with EASE_OUT (scripts/main.gd _pop); no linear snaps |

## 7. Art and visual identity

| ID | Tier | Status | Evidence |
|---|---|---|---|
| A1 | SHIP | Pass | Palette and type come from DESIGN.md tokens (scripts/main.gd and tile_view.gd constants). tests/test_glyphs.gd: built-in font only, no system fallback |
| A2 | SHIP | Pass | Grayscale check of docs/screenshots/w375_port_t100.png: the tier number badge, name and shape keep every tile state distinct |
| A3 | SHIP | Pass | Original icon and drawn shapes (tools/make_icon.py, DESIGN.md Icon brief); no third-party assets |
| A4 | HIT | Unknown | Unknown — pending: design review with store screenshots not done; only QA captures exist |
| A5 | HIT | Unknown | Unknown — pending: adult tester comments (Q2) |
| A6 | HIT | Pass | First growth of a stage blooms on the tile (scripts/bloom.gd, off under Reduce motion); the win overlay shows the drawn Arcology tile (tests/test_journal.gd, 2026-12-04). Not yet judged on a device |

## 8. UI, layout and readability

| ID | Tier | Status | Evidence |
|---|---|---|---|
| U1 | SHIP | Unknown | Unknown — pending: notched-device screenshot not made. Code path: SafeArea.attach(scroll) in scripts/main.gd; tests/test_safe_area.gd 7 checks |
| U2 | SHIP | Pass | tools/qa_capture.gd at 100 percent: no label or button below 16 px (QA_LAYOUT_DONE issues=0). Title 22 px, body 16 px, buttons 17 px |
| U3 | SHIP | Pass | tools/qa_capture.gd: no button below 48 px (issues=0). Buttons are 52 px, the Reduce motion switch 48 px |
| U4 | SHIP | Pass | WCAG contrast computed for every text pair: lowest 5.42 (ink on disabled), 5.71 (ink on primary), 5.94 (tier 5). Badge white on ink 12.4. DESIGN.md Contrast |
| U5 | SHIP | Pass | docs/screenshots: 20 shots at 320×568, 375×812, 414×896, 768×1024, 1024×1366, portrait and landscape, 100 and 150 percent. issues=0. 375×667 is not in the list; 320×568 is shorter |
| U6 | SHIP | Pass | Every overlay has a way back (Got it, Keep growing, Cancel, Undo). Progress saves after each move (scripts/progress.gd) |
| U7 | HIT | Pass | Settings sheet one tap from the main screen: Reduce motion, High contrast and Text size (tests/test_access.gd, tests/test_contrast.gd, 2026-12-04) |
| U8 | HIT | Unknown | Unknown — pending: lower-secondary readability check not run |

## 9. Accessibility (adults 40+)

| ID | Tier | Status | Evidence |
|---|---|---|---|
| X1 | SHIP | Pass | Tile number badge, name and shape; season has an emblem and name; water is a wave. Grayscale check in A2. Weather risk is a "!" or drop mark plus a border and a banner sentence, not colour alone (tests/test_risk.gd) |
| X2 | SHIP | Pass | Arrow buttons, arrow keys, WASD and swipe all move the board; no gesture is required (tests/test_scene.gd) |
| X3 | SHIP | Unknown | Unknown — pending: VoiceOver and TalkBack not run. Names are set on every button and cell and tested (tests/test_access.gd, 83 checks) |
| X4 | HIT | Pass | Text size (125, 150 percent), Reduce motion and High contrast (ink on white name plates 12.3:1; tile fills against the dark well at least 8.2:1; tests/test_contrast.gd 50 checks, 2026-12-04) |
| X5 | HIT | Unknown | Unknown — pending: needs adults 40+ sessions (Q2) |

## 10. Audio and haptics

| ID | Tier | Status | Evidence |
|---|---|---|---|
| S1 | SHIP | Pass | No sound or haptic code exists (grep: no audio, vibrate or haptic calls), so nothing needs a toggle. The game is fully playable |
| S2 | HIT | Fail | No sound at all (DESIGN.md Sound and haptics: none) |
| S3 | HIT | Fail | No haptics at all |

## 11. Progression and retention design

| ID | Tier | Status | Evidence |
|---|---|---|---|
| P1 | SHIP | Pass | Saves after every move with atomic temp-and-rename. An unreadable save is kept as `.bad` and the player sees a calm notice (Progress.load_status; tests/test_progress.gd 34 checks, tests/test_scene.gd). Optional keys added 2026-12-04 never discard an older save |
| P2 | HIT | Pass | Growth journal: 11 stages with their glyphs, first-grown move and "N of 11 stages grown" (scripts/journal.gd; tests/test_journal.gd 35 checks, 2026-12-04) |
| P3 | HIT | Fail | No daily set; endless only |
| P4 | HIT | Fail | Stage milestones exist (first growth of each of 11 stages, announced and saved in the journal), but no 10/25/50/100 count milestones |
| P5 | SHIP | Pass | No timers, no guilt copy, no streak loss. New run asks for confirmation (scripts/main.gd confirm overlay). No ads or purchases |

## 12. Monetization (when added)

| ID | Tier | Status | Evidence |
|---|---|---|---|
| M1 | SHIP | N/A | No monetization in the build. The store draft says free with no ads (docs/store/en-US.json) |
| M2 | SHIP | N/A | No monetization |
| M3 | HIT | N/A | No ads or purchases |

## 13. Technical quality and performance

| ID | Tier | Status | Evidence |
|---|---|---|---|
| T1 | SHIP | Unknown | Unknown — pending: device cold-start timing not measured |
| T2 | SHIP | Unknown | Unknown — pending: profiler capture not made |
| T3 | SHIP | Unknown | Unknown — pending: 30-minute monkey test not run. All headless suites exit 0 (T5) |
| T4 | SHIP | Unknown | Plays offline by design: no gameplay step needs a connection. Since 2026-12-19 the shared first-party telemetry sender queues usage events on the device and sends them later over HTTPS; play never waits on it. Airplane-mode device test not run. |
| T5 | SHIP | Pass | All ten tests exit 0 with no SCRIPT ERROR, Parse Error or FAIL (README: last run). Import exit 0 |
| T6 | SHIP | Unknown | Unknown — pending: needs a real iPhone and a real Android phone. Simulator run not yet done (tools/godot_ios_sim_check.sh) |
| T7 | HIT | Unknown | Unknown — pending: build size and battery not measured |

## 14. Localization

| ID | Tier | Status | Evidence |
|---|---|---|---|
| Z1 | SHIP | Fail | English (en-US) listing only. No other locales written |
| Z2 | SHIP | Pass | docs/store/en-US.json states endless play, a 4 by 4 board and the four season names, which match scripts/climate.gd. No level count appears |
| Z3 | HIT | Unknown | Unknown — pending: no native review (en-US only) |
| Z4 | HIT | Fail | UI strings are inline English in scripts/main.gd; no string tables. Layouts were checked at 150 percent text (qa_capture) |

## 15. Store page and discoverability (ASO)

| ID | Tier | Status | Evidence |
|---|---|---|---|
| O1 | SHIP | Unknown | Unknown — pending: 60 px legibility checked by eye on icon.png; distinctness from the other catalog icons not compared |
| O2 | SHIP | Unknown | Unknown — pending: store screenshots not produced; docs/screenshots are QA captures |
| O3 | SHIP | Pass | docs/store/en-US.json describes endless play, the seasons and the swipe, and states no ads, no account and offline play. Checked against scripts/ |
| O4 | HIT | Unknown | Unknown — pending: keyword demand not measured (keyword_status unmeasured) |
| O5 | HIT | Unknown | Unknown — pending: preview video not made |
| O6 | HIT | Unknown | Unknown — pending: no conversion test run |

## 16. Store policy and compliance

| ID | Tier | Status | Evidence |
|---|---|---|---|
| R1 | SHIP | Pass | No "prototype", "test", "TODO" or "debug" in player-facing strings (grep of scripts/main.gd, climate.gd, tile_view.gd, season_icon.gd). The name is a working title and needs clearance (C2) |
| R2 | SHIP | Unknown | Unknown — pending: review notes not written |
| R3 | SHIP | Unknown | Unknown — pending: owner portfolio review (distinct mechanic, not a reskin) |
| R4 | SHIP | Unknown — pending: owner to enter the telemetry answers in both consoles | Telemetry decision 2026-12-19: App Privacy "Data Not Linked to You: Usage Data (Product Interaction), Identifiers (Device ID); not used for tracking"; Play Data safety "App activity: App interactions; Device or other IDs" — collected, not shared, encrypted in transit; Android INTERNET permission on. Owner to enter both answers in the consoles. |
| R5 | SHIP | Unknown | Unknown — pending: age questionnaire and audience declaration by the account owner |
| R6 | SHIP | Unknown | Unknown — pending: owner declarations (trader, export, content rights) |

## 17. Analytics and experiment readiness

| ID | Tier | Status | Evidence |
|---|---|---|---|
| E1 | HIT | Pass | No third-party analytics (grep). Store analytics review still to do each week.  |
| E2 | HIT | Fail | No events defined |
| E3 | HIT | Fail | No retention targets written in docs/research/decision-log.md for this game |

## 18. Playtest evidence

| ID | Tier | Status | Evidence |
|---|---|---|---|
| Q1 | SHIP | Unknown | Unknown — pending: no internal play-through by someone other than the builder |
| Q2 | HIT | Unknown | Unknown — pending: needs 5 adults 40+ (not run) |
| Q3 | HIT | N/A | No playtest issues yet |

## 19. Hit signals (measured after launch)

These decide whether a game is a hit, measured after launch. The master gives no IDs for this section, so each metric is a row here.

| Metric | Target | Tier | Status | Evidence |
|---|---|---|---|---|
| D1 retention | Good ≥ 35%, Hit ≥ 40% | HIT | Unknown — pending: not measured (not launched) | none |
| D7 retention | Good ≥ 15%, Hit ≥ 20% | HIT | Unknown — pending: not measured (not launched) | none |
| D30 retention | Good ≥ 6%, Hit ≥ 10% | HIT | Unknown — pending: not measured (not launched) | none |
| D7 / D1 ratio | Good ≥ 0.40, Hit ≥ 0.50 | HIT | Unknown — pending: not measured (not launched) | none |
| Store rating | Good ≥ 4.5, Hit ≥ 4.7 | HIT | Unknown — pending: not measured (not launched) | none |
| Product page conversion | above our own baseline | HIT | Unknown — pending: not measured (not launched) | none |
| Organic installs | experiment goal 1,000 in 60 days | HIT | Unknown — pending: not measured (not launched) | none |
| Crash-free sessions | Good ≥ 99.5%, Hit ≥ 99.8% | HIT | Unknown — pending: not measured (not launched) | none |
| Level funnel | no level loses > 10% | HIT | Unknown — pending: not measured (not launched) | none |

---

## Release gate summary (evaluated for this build)

A game may be submitted only when:

1. Every **[SHIP]** row in §1–§16 and §18 Q1 is `Pass` with evidence linked. **Not met:** see the list below.
2. The level count is ≥ 60 and `test_levels.gd` proves it (L1–L3). **Not applicable:** endless mode, no levels. The gate needs an owner decision on what replaces it.
3. All tests pass headless (T5: **met**), and a real-device check is recorded (T6: **not met**).
4. Retention targets are written in the decision log (E3: **not met**).
5. The owner has authorized the submission (`AGENTS.md`): **not given**.

SHIP rows still Fail or Unknown (22): H1 Unknown, H2 Unknown, H3 Unknown, D1 Fail, F1 Unknown, U1 Unknown, X3 Unknown, P1 Fail, T1 Unknown, T2 Unknown, T3 Unknown, T4 Unknown, T6 Unknown, Z1 Fail, O1 Unknown, O2 Unknown, R2 Unknown, R3 Unknown, R4 Unknown, R5 Unknown, R6 Unknown, Q1 Unknown.

Status counts across all rows: Fail 17, N/A 17, Pass 28, Unknown 37.

A game is called a **hit** only when §19 targets are met on real data. This build is **ready: no**. It is a prototype with age fit not validated and demand unknown.
