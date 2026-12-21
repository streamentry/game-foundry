# Made by Hand: game QA checklist

> **Telemetry:** Configured native releases send minimal first-party usage statistics (such as app opens, sessions and active days) to count monthly active devices (a proxy for MAU). Collection is on by default with a Settings off switch; builds without telemetry configuration, Web exports and forks send nothing. No user content is sent. See [Game Foundry telemetry policy](../../../docs/TELEMETRY.md).

Copied from `docs/game-qa-master-checklist.md` (every section and ID, in order). Status is **Pass**, **Fail**, **Unknown** or **N/A**, each with a concrete evidence pointer (test file, screenshot path, measured number). Unknown is never a Pass. Items that need people or a store are `Unknown — pending: needs adults 40+` or `Unknown — pending: not measured`.

Build reviewed: commit `b846ec99` plus the uncommitted finishing changes (2026-11-29). Paths are relative to `games/made-by-hand/`.

Evidence shorthand:
- **rules:** `tests/test_rules.gd` (273 checks), **sim:** `tests/test_sim.gd` (8234 checks, 200 games), **greedy:** `tests/test_greedy_sim.gd` (46225 checks)
- **glyphs:** `tests/test_glyphs.gd` (5268 checks), **touch:** `tests/test_touch.gd` (15 checks), **access:** `tests/test_access.gd` (23 checks), **qa:** `tests/test_qa.gd` (20 checks), **progress:** `tests/test_progress.gd` (19 checks), **scene:** `tests/test_scene.gd` (23 checks), **safe area:** `tests/test_safe_area.gd` (7 checks)
- **layout:** `docs/screenshots/*.png`, `QA_LAYOUT_DONE shots=20 issues=0` from `tools/qa_capture.gd`

L1 note: this is an endless game with no level list. Every L-row that counts levels is N/A for that reason, and the release gate asks the owner to decide whether an endless mode counts.

---

## 1. Concept and demand

| ID | Tier | Status | Evidence |
|---|---|---|---|
| C1 | SHIP | Fail | `DESIGN.md` Positioning names "adults" but no age band. Band is not chosen until research supports one (AGENTS.md). |
| C2 | SHIP | Pass | All art and copy are original: `tools/make_icon.py` draws the icon; no third-party fonts, images or sounds ship. Name is a working title, clearance not run (`README.md`). |
| C3 | HIT | Unknown — pending: not measured | No keyword volume recorded for "merge puzzle" or "spot the fake" (`docs/store/en-US.json` keyword_status: unmeasured). |
| C4 | HIT | Unknown — pending: not measured | No competitor table or dated review quotes. |
| C5 | HIT | Unknown — pending: needs adults 40+ | No playtest notes yet. |

## 2. The hook: the first 60 seconds

| ID | Tier | Status | Evidence |
|---|---|---|---|
| H1 | SHIP | Unknown — pending: not measured on a device | Code opens straight to the board with no sign-up or intro (`scripts/main.gd` `_ready`). Cold-start stopwatch not run. |
| H2 | SHIP | Unknown — pending: needs adults 40+ | No first-time testers yet. Rule is in the How to play text (`scripts/main.gd` `HOW_TO`). |
| H3 | SHIP | N/A | Endless mode: there is no level 1 and no first win (see L1). |
| H4 | HIT | N/A | Endless mode (L1). |
| H5 | HIT | Unknown — pending: needs adults 40+ | A merge that makes a new tier on this board frames the tile and says "First Mixtape on this board."; a lifetime first says "New in your gallery" (`tests/test_moments.gd`, `tests/test_gallery.gd`). Whether it feels like a win is untested. |
| H6 | HIT | N/A | Endless mode: the run ends at game over, not at a win. New board is one tap on the game-over panel. |
| H7 | HIT | N/A | No tutorial steps to log. The How to play panel is opened by one button; no game-specific event-funnel analytics exist.  |

## 3. Core loop and gameplay

| ID | Tier | Status | Evidence |
|---|---|---|---|
| G1 | SHIP | Pass | Swipe or arrow → merge, Bait, Bloat or spawn → status line and forecast update (`scripts/main.gd` `move`, `refresh`). The loop is described in text in `DESIGN.md` Puzzle feedback; there is no diagram. |
| G2 | SHIP | Pass | Pure rules in `scripts/rules.gd`. `rules` 273 checks, `sim` 8234 checks over 200 games with every state validated, `greedy` 46225 checks. Game over is `has_legal_move` false (no soft-lock). |
| G3 | SHIP | N/A | No solution state: score game with random spawns. Nothing to solve or prove solvable. |
| G4 | SHIP | Pass | Undo is unlimited and restores board, score, moves and RNG (`tests/test_rules.gd` `_test_moves_and_undo`). Restart asks first (`tests/test_scene.gd`, "restart asks through a confirmation dialog"). |
| G5 | SHIP | N/A | No authored answers to grade. |
| G6 | HIT | Fail | Same rules for the whole run. No planned twist schedule; `DESIGN.md` has no level plan. |
| G7 | HIT | Unknown — pending: not measured | Resume after reload is tested (`tests/test_progress.gd`, "the run resumes exactly after a reload"). The 1–5 minute board length is not measured with people (random-policy median 37 moves, greedy median 64; not human play). |
| G8 | HIT | Pass (code) | Hint button names one direction and the reason; it never reads the RNG and never suggests a Bait-making direction when a Bait-free one exists (`tests/test_hints.gd`, 35472 checks, 200 seeds; hint-policy median 61 moves vs random 37). Helpfulness to people not tested. |

## 4. Levels and content

| ID | Tier | Status | Evidence |
|---|---|---|---|
| L1 | SHIP | N/A | Endless mode, no level list (see the note above). Owner decision needed. |
| L2 | SHIP | N/A | No levels. Rules are verified by `rules`, `sim` and `greedy`. |
| L3 | SHIP | N/A | No levels. |
| L4 | SHIP | N/A | No levels. Difficulty is spawn cadence (every third changing move brings a Slop). |
| L5 | SHIP | Unknown — pending: needs adults 40+ | The first Slop on a device gets a one-time lesson naming its row, column and tells (`tests/test_lesson.gd`). Introduction order exists in code: Slop on move 3, Bait on the first fuse, Bloat on the second Slop merge. Not tested with new players. |
| L6 | HIT | N/A | Endless mode. |
| L7 | HIT | Unknown — pending: not measured | Endless, so there is no level runway to count. The 10-hour claim needs play-time data. |
| L8 | HIT | N/A | No level generator; endless rules. |
| L9 | HIT | N/A | No levels. Tile ladder names (Sketch to Masterpiece) are themed but are not level names. |
| L10 | HIT | N/A | Not a word game. |

## 5. Difficulty and fairness

| ID | Tier | Status | Evidence |
|---|---|---|---|
| D1 | SHIP | Fail | Spawns are random (seeded per run) and a Slop's mimic tier is random, so outcomes include luck. This is part of the design; playtesters should judge whether it feels fair. |
| D2 | SHIP | Pass | No timer anywhere (`grep` finds no Timer or timeout in `scripts/`). Settings screen shows Tell strength, Text size, Reduce motion only. |
| D3 | HIT | Unknown — pending: needs analytics or playtests | No completion data. |
| D4 | HIT | Pass | Calm, specific copy in `scripts/main.gd` `COPY`: "Nothing moved that way. Try another direction." Self-reviewed by the builder; an independent copy review is still open. |

## 6. Game feel and animation

| ID | Tier | Status | Evidence |
|---|---|---|---|
| F1 | SHIP | Unknown — pending: not measured at 60 fps on a device | Local response is immediate: pulse 160 ms and tray dim 140 ms start on the same frame as the move. No frame capture. |
| F2 | SHIP | Pass | A move made while a pulse runs is applied at once (`tests/test_access.gd`, "a move made while the pulse runs is applied at once"). Nothing gates input. |
| F3 | SHIP | Pass | Reduce motion on: no tile pulses (`tests/test_access.gd`); off: a changed tile starts its pulse. |
| F4 | SHIP | Pass | After 0.4 s every tile is at scale 1 and the tray at white (`tests/test_access.gd`, "every pulse ends at rest"). |
| F5 | HIT | Fail | Merges now pop larger (0.86 → 1, 240 ms) than plain moves, and a first tier on the board gets an ink frame (`tests/test_moments.gd`). Still no sound or haptic, so this row stays Fail. |
| F6 | HIT | Pass | Pulse uses TRANS_BACK / EASE_OUT; the no-op tray dim uses TRANS_SINE / EASE_OUT (`scripts/main.gd`). No linear tweens. |

## 7. Art and visual identity

| ID | Tier | Status | Evidence |
|---|---|---|---|
| A1 | SHIP | Pass | One palette in `scripts/ui_kit.gd` and `scripts/tile_style.gd`, matching `DESIGN.md` tokens. One font family (engine default). |
| A2 | SHIP | Pass | Grayscale check of the board: every tile carries a word, tier number and glyph, and empty cells are visibly blank (shown in review, not saved). Bait and Bloat read as words. |
| A3 | SHIP | Pass | Original icon from `tools/make_icon.py`; no stock art. Asset list is this table plus `DESIGN.md` icon brief. |
| A4 | HIT | Unknown — pending: needs design review with store screenshots | Layout reviewed in `docs/screenshots/`; no external design review. |
| A5 | HIT | Unknown — pending: needs adults 40+ comments | No tester comments yet. |
| A6 | HIT | Unknown — pending: needs adults 40+ | No solve exists; the closest reward is the drawn new-tier frame and gallery entry. Not reviewed by players. |

## 8. UI, layout and readability

| ID | Tier | Status | Evidence |
|---|---|---|---|
| U1 | SHIP | Unknown — pending: no notched-device screenshot | Safe-area math is tested (`tests/test_safe_area.gd`, 7 checks). The layout audit assumes notch insets 59/34 for 375×812 and 414×896 and fits (`docs/screenshots/w375_port_t100.png`, `w414_port_t100.png`). No device or simulator capture. |
| U2 | SHIP | Pass | At 100% every label is 16 px or more (`tests/test_access.gd`, "every label is at least 16 px"). Tile names stay 16 px at 100%. At 150% a few names shrink to fit (down to 12 px) and labels are at least 24 px. |
| U3 | SHIP | Pass | Visible buttons and dropdowns are at least 48 px after layout (`tests/test_access.gd`). Buttons and dropdowns are 52 px tall. Tiles are not targets; swipes start on the tray. |
| U4 | SHIP | Pass | Palette contrast in `DESIGN.md` Contrast table (ink on card 15.80:1, ink on paper 14.15:1, muted ink on tray 7.02:1). No colours changed since the table was computed. Dropdowns and toggle now use the same ink. |
| U5 | SHIP | Pass | Rerun 2026-12-04 after the gallery line and new settings rows: `QA_LAYOUT_DONE shots=20 issues=0`: 320×568, 375×812, 414×896, 768×1024, 1024×1366, portrait and landscape, 100% and 150%. Portrait 100% fits without scrolling. 150% scrolls (QA_INFO only). |
| U6 | SHIP | Pass | One screen. How to play opens and closes with the same button; game-over panel has New board; Restart asks first. |
| U7 | HIT | Pass | Tell strength, Text size, Reduce motion and How to play are on the game screen (`docs/screenshots/w414_port_t100.png`). Sound and haptics do not exist. |
| U8 | HIT | Unknown — pending: needs copy review by adults 40+ | Terms such as Slop, Bait and Bloat are explained in How to play, but no plain-language review has been done. |

## 9. Accessibility (adults 40+)

| ID | Tier | Status | Evidence |
|---|---|---|---|
| X1 | SHIP | Pass | Tiles show a tier number, a name and a glyph, with tilt and stroke marks for tells (`scripts/tile_style.gd`). Grayscale view of the board checked (A2). The Labeled badge is text. |
| X2 | SHIP | Pass | Every action works with taps: four labelled arrow buttons, Undo, Restart, How to play. Keyboard arrows and WASD also work (`tests/test_access.gd`, "the right arrow key moves the board"). Swipe is optional. |
| X3 | SHIP | Unknown — pending: not tested with VoiceOver or TalkBack | Names are set and tested: every visible button and every cell (`tests/test_access.gd`). Cell names read "Row r, column c: name, tier t". Screen reader pass on a device not run. |
| X4 | HIT | Pass (code) | Larger text, reduce motion and a High contrast switch (3 px ink outlines, muted text to ink, thicker tell strokes). Every text pair ≥ 7.12:1 (`tests/test_high_contrast.gd`). Not reviewed on a device. |
| X5 | HIT | Unknown — pending: needs adults 40+ | Not tested with adults 40+. |

## 10. Audio and haptics

| ID | Tier | Status | Evidence |
|---|---|---|---|
| S1 | SHIP | Pass | No audio or haptics exist, so the game is fully playable silently. Toggles will be needed when sound is added. |
| S2 | HIT | Fail | No sound (`DESIGN.md` Sound and haptics). |
| S3 | HIT | Fail | No haptics. |

## 11. Progression and retention design

| ID | Tier | Status | Evidence |
|---|---|---|---|
| P1 | SHIP | Fail | Save after every move, atomic temp-and-rename, strict per-field validation (`scripts/progress.gd`, `tests/test_progress.gd`). A corrupt file resets to a fresh game with no message shown (silent reset). Low-storage and app-update cases not tested. |
| P2 | HIT | Unknown — pending: needs adults 40+ | Gallery line: "Gallery: 3 of 7 made. Next to make: Short Film." remembers the highest tier ever made on this device (`tests/test_gallery.gd`). Whether it gives a reason to return is untested. |
| P3 | HIT | Fail | No daily puzzle or streak. |
| P4 | HIT | N/A | Milestones are for levels; endless mode (L1). |
| P5 | SHIP | Pass | No ads, guilt copy, loot boxes, streaks or fake urgency in `scripts/main.gd` COPY. |

## 12. Monetization (when added)

| ID | Tier | Status | Evidence |
|---|---|---|---|
| M1 | SHIP | N/A | No monetization in this build. Store copy says no ads and no account (`docs/store/en-US.json`). |
| M2 | SHIP | N/A | No monetization. |
| M3 | HIT | N/A | No ads and no purchases. |

## 13. Technical quality and performance

| ID | Tier | Status | Evidence |
|---|---|---|---|
| T1 | SHIP | Unknown — pending: not measured on a device | Cold start not timed. |
| T2 | SHIP | Unknown — pending: no profiler capture | Not profiled. |
| T3 | SHIP | Unknown — pending: 30-minute monkey test not run | All 10 headless suites exit 0 with no error lines (`T5`). No monkey test. |
| T4 | SHIP | Unknown — pending: airplane-mode device test | Plays offline by design: no gameplay step needs a connection. Since 2026-12-19 the shared first-party telemetry sender queues usage events on the device and sends them later over HTTPS; play never waits on it. Airplane-mode device test not run. |
| T5 | SHIP | Pass | Headless run on Godot 4.7.2 after import: every `tests/test_*.gd` exits 0 with no `SCRIPT ERROR`, `Parse Error`, `ERROR:` or `FAIL` line. |
| T6 | SHIP | Unknown — pending: no real device or simulator run | Not run. |
| T7 | HIT | Unknown — pending: no export | Build size not measured. |

## 14. Localization

| ID | Tier | Status | Evidence |
|---|---|---|---|
| Z1 | SHIP | Fail | English (en-US) store copy only. No `i18n` files by design for this draft. |
| Z2 | SHIP | Pass | Store copy matches the build: every third changing move (`SLOP_EVERY = 3`), Bait −20 (`BAIT_PENALTY`), Bloat ejection +30 (`EJECT_BONUS`), seven tiers, 16 cells (`scripts/rules.gd`). |
| Z3 | HIT | N/A | No locales beyond English. |
| Z4 | HIT | Fail | UI strings are literals in `scripts/main.gd` and `scripts/tile_style.gd`, not string tables. No pseudo-locale test. |

## 15. Store page and discoverability (ASO)

| ID | Tier | Status | Evidence |
|---|---|---|---|
| O1 | SHIP | Unknown — pending: distinctness not checked | Icon legible at 60 px (viewed as a contact preview; no text). Distinct from other games and competitors not checked. |
| O2 | SHIP | Unknown — pending: no store screenshot set | Real rendered frames exist in `docs/screenshots/`, but no store set has been made or reviewed. |
| O3 | SHIP | Pass | `docs/store/en-US.json` and `docs/store/STORE.md` describe only implemented behaviour. Owner review pending (`english_review`). |
| O4 | HIT | Unknown — pending: not measured | No keyword demand. Subtitle "Spot the fake, then merge" does not stuff keywords. |
| O5 | HIT | Fail | No preview video. |
| O6 | HIT | Unknown — pending: no live listing | No product page tests. |

## 16. Store policy and compliance

| ID | Tier | Status | Evidence |
|---|---|---|---|
| R1 | SHIP | Pass | Player-facing strings (`COPY`, `HOW_TO`, tile labels) have no "prototype", "TODO" or developer notes. QA hooks run only through `qa_*` methods and the debug-only autoplay. |
| R2 | SHIP | Unknown — pending: review notes not written | `review_notes.py` not run. Submission not authorized. |
| R3 | SHIP | Unknown — pending: portfolio review | Distinct mechanic, but the 33-game portfolio needs review before submission (checklist note on Apple 4.3). |
| R4 | SHIP | Unknown — pending: owner to enter the telemetry answers in both consoles | Telemetry decision 2026-12-19: App Privacy "Data Not Linked to You: Usage Data (Product Interaction), Identifiers (Device ID); not used for tracking"; Play Data safety "App activity: App interactions; Device or other IDs" — collected, not shared, encrypted in transit; Android INTERNET permission on. Owner to enter both answers in the consoles. |
| R5 | SHIP | Unknown — pending: owner questionnaire | Age rating not answered (`release_decisions.age_rating`). |
| R6 | SHIP | Unknown — pending: account owner | Trader status and export compliance belong to the account owner. |

## 17. Analytics and experiment readiness

| ID | Tier | Status | Evidence |
|---|---|---|---|
| E1 | HIT | Unknown — pending: no store analytics yet | no game-specific event-funnel analytics ship.  |
| E2 | HIT | Fail | No event list in `DESIGN.md`. |
| E3 | HIT | Unknown — pending: targets not written | Retention targets must be written in `docs/research/decision-log.md` before launch. |

## 18. Playtest evidence

| ID | Tier | Status | Evidence |
|---|---|---|---|
| Q1 | SHIP | Unknown — pending: no playtest by someone other than the builder | Builder ran the autoplay and the layout capture only. |
| Q2 | HIT | Unknown — pending: needs adults 40+ | No sessions. |
| Q3 | HIT | N/A | No playtest issues yet. |

## 19. Hit signals (measured after launch)

| Metric | Status | Evidence |
|---|---|---|
| D1 retention ≥ 35% (hit ≥ 40%) | Unknown — pending: not launched | No install data. |
| D7 retention ≥ 15% (hit ≥ 20%) | Unknown — pending: not launched | No install data. |
| D30 retention ≥ 6% (hit ≥ 10%) | Unknown — pending: not launched | No install data. |
| D7 / D1 ratio ≥ 0.40 (hit ≥ 0.50) | Unknown — pending: not launched | No install data. |
| Store rating ≥ 4.5 (hit ≥ 4.7) | Unknown — pending: not launched | No ratings. |
| Product page conversion above own baseline | Unknown — pending: not launched | No store page. |
| Organic installs: 1,000 non-branded in 60 days | Unknown — pending: not launched | No install attribution. |
| Crash-free sessions ≥ 99.5% (hit ≥ 99.8%) | Unknown — pending: not launched | No store vitals. |
| Level funnel | N/A | Endless mode; no levels. |

Day-7 retention threshold: not yet predeclared. Write it in the decision log before launch (E3).

---

## Release gate summary

A game may be submitted only when:

1. Every **[SHIP]** row in §1–§16 and §18 Q1 is `Pass` with evidence linked. **Status: not met.** Open SHIP rows include C1, D1, H1, H2, L5, F1, U1, X3, P1, T1–T4, T6, Z1, R1–R6 (see the table above).
2. The level count is ≥ 60 and `test_levels.gd` proves it (L1–L3). **Status: not applicable as written.** Endless mode has no level list. The owner must decide whether endless mode satisfies this gate.
3. All tests pass headless, and a real-device check is recorded (T5, T6). **Status: T5 Pass; T6 not met** (no device run).
4. Retention targets are written in the decision log (E3). **Status: not met.**
5. The owner has authorized the submission (`AGENTS.md`). **Status: not authorized.**

A game is called a **hit** only when §19 targets are met on real data. This build is **ready for playtests, not for submission.**
