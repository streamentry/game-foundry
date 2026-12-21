# Game QA Master Checklist: Spark & Ore

> **Telemetry:** Configured native releases send minimal first-party usage statistics (such as app opens, sessions and active days) to count monthly active devices (a proxy for MAU). Collection is on by default with a Settings off switch; builds without telemetry configuration, Web exports and forks send nothing. No user content is sent. See [Game Foundry telemetry policy](../../../docs/TELEMETRY.md).

Copied from `docs/game-qa-master-checklist.md` (every section and ID) with the status of `games/spark-and-ore`, dated 2026-11-29, updated 2026-12-07 (run 20261207-1203). Criteria and tiers are in the master file; this table keeps only ID, tier, status and evidence.

Status key: **Pass** = evidence listed. **Fail** = the criterion is not met. **Unknown** = needs people, a device, a store or a measurement; the pending item is named. **N/A** = the criterion does not apply, with the reason. Nothing here is a Pass without a pointer.

**Mode note (L1):** this game is endless mode. It has no level list, so the level rows (L1 to L10) are N/A and the count rule cannot be tested.

## 1. Concept and demand

| ID | Tier | Status | Evidence |
|---|---|---|---|
| C1 | SHIP | Pass | DESIGN.md "Positioning": adults aged 40 and older; age bands not yet separated |
| C2 | SHIP | Pass | original drawn shapes in scripts/element_glyph.gd; icon drawn by tools/make_icon.py; no copied art, levels or sound. Name clearance not run (README) |
| C3 | HIT | Unknown — pending: not measured | no keyword volume recorded; keyword_status unmeasured in docs/store/en-US.json |
| C4 | HIT | Unknown — pending: not measured | no competitor table with dated reviews |
| C5 | HIT | Unknown — pending: needs adults 40+ | playtest notes (Q2) not collected |

## 2. The hook: the first 60 seconds

| ID | Tier | Status | Evidence |
|---|---|---|---|
| H1 | SHIP | Unknown — pending: not measured | no cold-start timing on a device; no sign-up or intro screen in scripts/main.gd |
| H2 | SHIP | Unknown — pending: needs adults 40+ | first-time testers not observed |
| H3 | SHIP | N/A — endless mode, no level list (see L1) | no level 1 |
| H4 | HIT | N/A — endless mode, no levels | no levels |
| H5 | HIT | N/A — endless mode, no solve or win moment | reaction feedback is the log line and a cell pop (scripts/main.gd _refresh, _pop) |
| H6 | HIT | N/A — endless mode; New board is offered at game over | over_panel in scripts/main.gd |
| H7 | HIT | N/A — no tutorial and no game-specific event-funnel analytics by design | offline, no gameplay network code in scripts/.  |

## 3. Core loop and gameplay

| ID | Tier | Status | Evidence |
|---|---|---|---|
| G1 | SHIP | Pass | swipe or arrow, reactions shown on the log line, one spawn: scripts/rules.gd apply_move; tests/test_scene.gd |
| G2 | SHIP | Pass | tests/test_rules.gd 114 checks; tests/test_sim.gd 200 games, 0 invalid states; tests/test_greedy_sim.gd validity after every move (64,229 checks) |
| G3 | SHIP | N/A — endless; no unique solution is required | random spawns are part of the rules (see D1) |
| G4 | SHIP | Pass | tests/test_scene.gd: move then undo restores the full state 1,000 of 1,000 times; Restart waits for the confirm dialog |
| G5 | SHIP | N/A — endless; no answer is graded | no answer check exists |
| G6 | HIT | Fail | one rule set and no content schedule yet (DESIGN.md) |
| G7 | HIT | Unknown — pending: not measured | session length needs playtest; progress saves after every move (tests/test_scene.gd) |
| G8 | HIT | Pass | Hint button (scripts/hint.gd): fair, uses Rules.resolve only; tests/test_hint.gd 406 checks; hint policy median 50 vs random 39 moves (seeds 1000-1199); run 20261207-1203 |

## 4. Levels and content

Endless mode: no level list (L1). Level rows are N/A.

| ID | Tier | Status | Evidence |
|---|---|---|---|
| L1 | SHIP | N/A — endless mode, no level list | the board is generated from a seed; there is no level count to test |
| L2 | SHIP | N/A — endless, no levels to verify | no generator |
| L3 | SHIP | N/A — endless, no levels | no levels |
| L4 | SHIP | N/A — endless, no difficulty ramp | no levels; spawn is uniform |
| L5 | SHIP | N/A — endless, no levels to teach in order | the How to play panel explains all reactions at once |
| L6 | HIT | N/A — endless, no levels | no levels |
| L7 | HIT | N/A — endless, no content runway to measure | no levels |
| L8 | HIT | N/A — no level generator | random spawn is the only generator |
| L9 | HIT | N/A — no levels; element names are the only named content | scripts/reactions.gd NAME table |
| L10 | HIT | N/A — not a word game | no words |

## 5. Difficulty and fairness

| ID | Tier | Status | Evidence |
|---|---|---|---|
| D1 | SHIP | Unknown — pending: rules review (random spawns decide the board; scripts/rules.gd spawn) | the game is not a logic puzzle with unique solutions |
| D2 | SHIP | Pass | no timer in any mode (DESIGN.md Motion; scripts/main.gd has no timer) |
| D3 | HIT | Unknown — pending: not measured | no game-specific event-funnel analytics; no completion curve |
| D4 | HIT | Pass | calm messages in scripts/main.gd: "No tile moves that way.", "No move is left. Undo or start a new board." |

## 6. Game feel and animation

| ID | Tier | Status | Evidence |
|---|---|---|---|
| F1 | SHIP | Unknown — pending: not measured | no 60 fps capture and no tap-latency measurement |
| F2 | SHIP | Pass | no input gate: a 0.14 s pop never blocks a move (scripts/main.gd _try_move); tests/test_scene.gd moves and undoes while a pop is running |
| F3 | SHIP | Pass | tests/test_scene.gd "reduce motion: no cell pops"; setting saved to user://spark-and-ore_settings.json |
| F4 | SHIP | Pass | tests/test_scene.gd "every pop tween ends at exactly scale 1" |
| F5 | HIT | Pass | three tiers: pop on change; ember frame for value 32+ or first forge; "First forged" text (scripts/ember_ring.gd, tests/test_scene.gd). No sound yet |
| F6 | HIT | Pass | pop uses EASE_OUT with TRANS_BACK (scripts/main.gd _pop) |

## 7. Art and visual identity

| ID | Tier | Status | Evidence |
|---|---|---|---|
| A1 | SHIP | Pass | palette and type scale are constants in scripts/main.gd matching DESIGN.md; docs/screenshots/w414_port_t100.png |
| A2 | SHIP | Pass | one drawn shape per element (scripts/element_glyph.gd) plus a name on every tile; grayscale check of w414_port_t100.png (converted for review, not committed) |
| A3 | SHIP | Pass | every visual is drawn in code or by tools/make_icon.py; no imported art |
| A4 | HIT | Unknown — pending: design review with screenshots | not done |
| A5 | HIT | Unknown — pending: needs adults 40+ | tester comments not collected |
| A6 | HIT | N/A — endless, no solve reveal | no solve state |

## 8. UI, layout and readability

| ID | Tier | Status | Evidence |
|---|---|---|---|
| U1 | SHIP | Unknown — pending: notched-device screenshot | code half passes: tests/test_safe_area.gd 7 checks; safe area applied to the root scroll; qa_capture fits notch insets at 414x896 |
| U2 | SHIP | Pass | tests/test_scene.gd "all labels and buttons are at least 16 px" and the 125% check; tests/test_cell_fit.gd 507 checks (every tile line >= 16 px at 100/125/150%); qa_capture MIN_FONT 16 with issues=0 |
| U3 | SHIP | Pass | buttons 54 px, toggles 48 px, arrows checked >= 48 px in tests/test_scene.gd; qa_capture MIN_TARGET 48 with issues=0. Tile text: no line breaks inside a word (hand-chosen splits, tests/test_cell_fit.gd) |
| U4 | SHIP | Pass | contrast table in DESIGN.md (WCAG formula, lowest light-element pair 5.09:1); no separate script in the repo |
| U5 | SHIP | Pass | qa_capture 20 shots, QA_LAYOUT_DONE shots=20 issues=0 (run 20261207-1203, after the Display panel change); 150% scrolls (QA_INFO only) |
| U6 | SHIP | Pass | How to play and Restart confirm; tests/test_scene.gd help toggle |
| U7 | HIT | Pass | Display button on the game screen opens Text size, Reduce motion and High contrast in one tap; no sound or haptics exist yet |
| U8 | HIT | Unknown — pending: copy review by a person | copy is short and plain; not reviewed by a person |

## 9. Accessibility (adults 40+)

| ID | Tier | Status | Evidence |
|---|---|---|---|
| X1 | SHIP | Pass | every element has its own shape and name; pending Lodestone says "Pulling" and has a gold edge; grayscale check of w414_port_t100.png |
| X2 | SHIP | Pass | arrow buttons and keys make every move; swipe is optional (tests/test_scene.gd) |
| X3 | SHIP | Unknown — pending: VoiceOver and TalkBack pass | names are set on every button and cell and tested (tests/test_scene.gd); not run with a screen reader |
| X4 | HIT | Pass | text size, reduce motion and High contrast (7:1, tests/test_palette.gd lowest 7.60:1) persist in user://spark-and-ore_settings.json (tests/test_settings.gd) |
| X5 | HIT | Unknown — pending: needs adults 40+ | no sessions recorded |

## 10. Audio and haptics

| ID | Tier | Status | Evidence |
|---|---|---|---|
| S1 | SHIP | N/A — no sound or haptics in this build (DESIGN.md Sound and haptics); the game is fully silent | no toggles needed yet |
| S2 | HIT | Fail | no sound |
| S3 | HIT | Fail | no haptics |

## 11. Progression and retention design

| ID | Tier | Status | Evidence |
|---|---|---|---|
| P1 | SHIP | Pass | saves after every move; an unreadable save starts fresh with a calm note (scripts/progress.gd recovered flag, tests/test_progress.gd, tests/test_scene.gd) |
| P2 | HIT | Pass | Forge book: lifetime list of 16 elements with recipes and "n of 16 forged" (scripts/forge_book.gd, forge_book_panel.gd, tests/test_forge_book.gd) |
| P3 | HIT | Fail | no daily set |
| P4 | HIT | Pass | Forge book count and "First forged" moments; no streaks or pressure |
| P5 | SHIP | Pass | no timers, streaks, ads, purchases or guilt copy (scripts/main.gd texts) |

## 12. Monetization (when added)

| ID | Tier | Status | Evidence |
|---|---|---|---|
| M1 | SHIP | N/A — free, no monetization | store copy says no ads and no purchases |
| M2 | SHIP | N/A — no monetization | no monetization |
| M3 | HIT | N/A — no monetization | no monetization |

## 13. Technical quality and performance

| ID | Tier | Status | Evidence |
|---|---|---|---|
| T1 | SHIP | Unknown — pending: device timing | not measured on a device |
| T2 | SHIP | Unknown — pending: profiler capture on a mid-range phone | not measured |
| T3 | SHIP | Unknown — pending: 30-minute monkey test | headless suite ran with no crash; monkey test and store vitals not done |
| T4 | SHIP | Unknown — pending: airplane-mode device test | Plays offline by design: no gameplay step needs a connection. Since 2026-12-19 the shared first-party telemetry sender queues usage events on the device and sends them later over HTTPS; play never waits on it. Airplane-mode device test not run. |
| T5 | SHIP | Pass | all 10 headless tests exit 0 with no SCRIPT ERROR, Parse Error or FAIL line (README table) |
| T6 | SHIP | Unknown — pending: real iPhone and Android check | no device session yet |
| T7 | HIT | Unknown — pending: not measured | no export, so no build size |

## 14. Localization

| ID | Tier | Status | Evidence |
|---|---|---|---|
| Z1 | SHIP | Unknown — pending: not measured | en-US only; no i18n files by design of this prototype |
| Z2 | SHIP | Pass | docs/store/en-US.json describes the build: 4x4 board, endless, text size, reduce motion; no level count |
| Z3 | HIT | Unknown — pending: native review, no translations yet | not applicable until a second locale exists |
| Z4 | HIT | Fail | UI strings are hard-coded English constants in scripts/main.gd; no string table |

## 15. Store page and discoverability (ASO)

| ID | Tier | Status | Evidence |
|---|---|---|---|
| O1 | SHIP | Unknown — pending: 60 px icon check and comparison with the other catalog icons | icon is drawn by tools/make_icon.py |
| O2 | SHIP | Unknown — pending: store screenshots of real play not made | QA captures in docs/screenshots are layout checks, not store frames |
| O3 | SHIP | Pass | docs/store/en-US.json describes implemented behaviour only (checked against DESIGN.md and scripts/reactions.gd) |
| O4 | HIT | Unknown — pending: not measured | keyword_status unmeasured |
| O5 | HIT | Fail | no preview video |
| O6 | HIT | Unknown — pending: not measured | no live store listing |

## 16. Store policy and compliance

| ID | Tier | Status | Evidence |
|---|---|---|---|
| R1 | SHIP | Pass | tests/test_glyphs.gd collects 273 player-facing strings; none say prototype, TODO or debug |
| R2 | SHIP | Unknown — pending: store submission not started, review notes not written | docs/store/en-US.json is a draft; not submitted |
| R3 | SHIP | Unknown — pending: portfolio review (AGENTS.md, Apple 4.3) | not done |
| R4 | SHIP | Unknown — pending: owner to enter the telemetry answers in both consoles | Telemetry decision 2026-12-19: App Privacy "Data Not Linked to You: Usage Data (Product Interaction), Identifiers (Device ID); not used for tracking"; Play Data safety "App activity: App interactions; Device or other IDs" — collected, not shared, encrypted in transit; Android INTERNET permission on. Owner to enter both answers in the consoles. |
| R5 | SHIP | Unknown — pending: store console record (age rating not answered) | docs/store/en-US.json |
| R6 | SHIP | Unknown — pending: owner declarations by the account owner | not started |

## 17. Analytics and experiment readiness

| ID | Tier | Status | Evidence |
|---|---|---|---|
| E1 | HIT | N/A — no game-specific event-funnel analytics (offline by design); store analytics not connected | no game-specific event-funnel analytics code.  |
| E2 | HIT | Fail | no event list in DESIGN.md (no game-specific event-funnel analytics planned yet) |
| E3 | HIT | Fail | no numeric retention targets written; docs/research/decision-log.md is outside this game folder and was not edited |

## 18. Playtest evidence

| ID | Tier | Status | Evidence |
|---|---|---|---|
| Q1 | SHIP | Unknown — pending: internal play-through by someone other than the builder | no notes file yet |
| Q2 | HIT | Unknown — pending: needs adults 40+ | no docs/qa playtest file yet |
| Q3 | HIT | Unknown — pending: playtest issues not yet found | no playtest issues recorded |

## 19. Hit signals (measured after launch)

| ID | Tier | Status | Evidence |
|---|---|---|---|

These are measured after launch. None is measured yet.

| ID | Metric | Target | Status | Evidence |
|---|---|---|---|---|
| HS1 | D1 retention | Good >= 35%, Hit >= 40% | Unknown — pending: not measured | none (launch metric) |
| HS2 | D7 retention | Good >= 15%, Hit >= 20% | Unknown — pending: not measured | none (launch metric) |
| HS3 | D30 retention | Good >= 6%, Hit >= 10% | Unknown — pending: not measured | none (launch metric) |
| HS4 | D7 / D1 ratio | Good >= 0.40, Hit >= 0.50 | Unknown — pending: not measured | none (launch metric) |
| HS5 | Store rating | Good >= 4.5, Hit >= 4.7 | Unknown — pending: not measured | none (launch metric) |
| HS6 | Product page conversion | above own baseline, then +20% | Unknown — pending: not measured | none (launch metric) |
| HS7 | Organic installs | experiment goal 1,000 non-branded in 60 days | Unknown — pending: not measured | none (launch metric) |
| HS8 | Crash-free sessions | Good >= 99.5%, Hit >= 99.8% | Unknown — pending: not measured | none (launch metric) |
| HS9 | Level funnel | not applicable to endless mode | Unknown — pending: not measured | none (launch metric) |

## Release gate summary

A game may be submitted only when:

1. Every **[SHIP]** row in §1–§16 and §18 Q1 is `Pass` with evidence linked.
2. The level count is ≥ 60 and `test_levels.gd` proves it (L1–L3). **N/A: endless mode, no level list.**
3. All tests pass headless, and a real-device check is recorded (T5, T6).
4. Retention targets are written in the decision log (E3).
5. The owner has authorized the submission (`AGENTS.md`).

**Status: not ready for submission.** SHIP rows that are not Pass (N/A rows excluded): H1, H2, D1, F1, U1, X3, P1, T1, T2, T3, T4, T6, Z1, O1, O2, R2, R3, R4, R5, R6, Q1.

All headless tests pass (T5). The layout audit passes (U5). Every remaining gap is either a designed-in missing feature (for example sound, a daily set, a high-contrast option), a measurement that needs people or a device, or a store step the owner must do.
