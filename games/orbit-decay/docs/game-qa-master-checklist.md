# Orbit Decay: game QA master checklist

> **Telemetry:** Configured native releases send minimal first-party usage statistics (such as app opens, sessions and active days) to count monthly active devices (a proxy for MAU). Collection is on by default with a Settings off switch; builds without telemetry configuration, Web exports and forks send nothing. No user content is sent. See [Game Foundry telemetry policy](../../../docs/TELEMETRY.md).

Every item from `docs/game-qa-master-checklist.md`, with this game's status and evidence. Status is `Pass`, `Fail`, `Unknown` (with what is pending) or `N/A` (with the reason). A `Pass` needs evidence: a test file, a screenshot path or a measured number. Nothing here is a hit: §19 metrics are measured after launch.

Build evidence used: headless tests in `games/orbit-decay/tests/`, windowed layout audit `games/orbit-decay/tools/qa_capture.gd` (`QA_LAYOUT_DONE shots=20 issues=0`, screenshots in `games/orbit-decay/docs/screenshots/`).

Status today: not ready for a release gate. Open items are the Fail rows above and the Unknown rows that need players, a device or the store.

## 1. Concept and demand

| ID | Tier | Status | Evidence |
|---|---|---|---|
| C1 | SHIP | Pass | games/orbit-decay/DESIGN.md §1 names adults aged 40 and older (audience hypothesis; age fit not validated) |
| C2 | SHIP | Pass | games/orbit-decay/icon drawn by tools/make_icon.py (original geometry); no third-party art, sound or levels |
| C3 | HIT | Unknown — pending: not measured | no keyword sheet; storefront search not run (docs/store/en-US.json keyword_status: unmeasured) |
| C4 | HIT | Unknown — pending: not measured | no competitor table with dated review quotes |
| C5 | HIT | Unknown — pending: needs adults 40+ | no playtest notes yet |

## 2. The hook: the first 60 seconds

| ID | Tier | Status | Evidence |
|---|---|---|---|
| H1 | SHIP | Unknown — pending: not measured | cold-start stopwatch on a device not recorded |
| H2 | SHIP | Unknown — pending: needs adults 40+ | no first-time tester sessions |
| H3 | SHIP | N/A — endless mode, no level list (L1) | games/orbit-decay/README.md |
| H4 | HIT | N/A — endless mode, no level list (L1) | games/orbit-decay/README.md |
| H5 | HIT | N/A | no solve state in endless mode; move feedback is the spin and status line (games/orbit-decay/scripts/main.gd) |
| H6 | HIT | N/A | endless mode; no next board |
| H7 | HIT | N/A | no tutorial steps; no game-specific event-funnel analytics by design (no gameplay network code in scripts/)  |

## 3. Core loop and gameplay

| ID | Tier | Status | Evidence |
|---|---|---|---|
| G1 | SHIP | Pass | games/orbit-decay/DESIGN.md §1 loop matches scripts/main.gd: move, spin, merge, launch, status line; tests/test_scene.gd |
| G2 | SHIP | Pass | games/orbit-decay/tests/test_rules.gd: 80 checks, 0 failures (fuel spend and refuel, game over within fuel, saved fields) |
| G3 | SHIP | N/A | endless game; no authored answer to solve |
| G4 | SHIP | Pass | games/orbit-decay/tests/test_undo_stress.gd: 1,000 seeded move/undo steps through the real scene; the state after every undo equals the recorded state exactly; 1535 checks, 0 failures |
| G5 | SHIP | N/A | no answer grader |
| G6 | HIT | N/A | no level plan; endless mode |
| G7 | HIT | Unknown — pending: session length not measured | resume of an exact board is covered by games/orbit-decay/tests/test_progress.gd (round trip) |
| G8 | HIT | Pass | Suggest names the allowed move with the largest merge gain in words and never moves (scripts/rules.gd suggest; games/orbit-decay/tests/test_suggest.gd, 200 seeded games, 86794 checks, 0 failures); helpfulness with players not measured |

## 4. Levels and content

| ID | Tier | Status | Evidence |
|---|---|---|---|
| L1 | SHIP | N/A — endless mode, no level list (L1) | games/orbit-decay/README.md; endless mode by design (DESIGN.md §1) |
| L2 | SHIP | N/A — endless mode, no level list (L1) | no generator; no levels |
| L3 | SHIP | N/A — endless mode, no level list (L1) | no levels |
| L4 | SHIP | N/A — endless mode, no level list (L1) | no levels |
| L5 | SHIP | N/A — endless mode, no level list (L1) | no levels |
| L6 | HIT | N/A — endless mode, no level list (L1) | no levels |
| L7 | HIT | N/A — endless mode, no level list (L1) | no levels |
| L8 | HIT | N/A — endless mode, no level list (L1) | no levels |
| L9 | HIT | N/A — endless mode, no level list (L1) | no levels |
| L10 | HIT | N/A | no word content |

## 5. Difficulty and fairness

| ID | Tier | Status | Evidence |
|---|---|---|---|
| D1 | SHIP | Partial — simulated, not playtested | spawns are seeded draws (scripts/rules.gd). Balance over seeds 1000–1199 (README): random median 74, greedy median 423, 0 of 200 capped at 2000 moves; no human playtest recorded |
| D2 | SHIP | Pass | no Timer nodes or timers in scripts/ (grep); DESIGN.md §1 'nothing is timed' |
| D3 | HIT | Unknown — pending: needs adults 40+ | no completion data |
| D4 | HIT | Unknown — pending: not measured | status copy has not had a copy review; messages are listed in games/orbit-decay/tests/test_glyphs.gd |

## 6. Game feel and animation

| ID | Tier | Status | Evidence |
|---|---|---|---|
| F1 | SHIP | Unknown — pending: not measured | no 60 fps screen recording |
| F2 | SHIP | Pass | games/orbit-decay/tests/test_undo_stress.gd part 2: a move made during the spin is applied at once |
| F3 | SHIP | Pass | games/orbit-decay/tests/test_access.gd: reduce motion skips the orbit sweep and the setting is saved |
| F4 | SHIP | Pass | games/orbit-decay/tests/test_undo_stress.gd part 2: board progress is 0 after the spin |
| F5 | HIT | Unknown — pending: not measured | no feedback tier table or flash-rate check |
| F6 | HIT | Pass | games/orbit-decay/scripts/main.gd _animate: cubic ease-out tween |

## 7. Art and visual identity

| ID | Tier | Status | Evidence |
|---|---|---|---|
| A1 | SHIP | Pass | games/orbit-decay/DESIGN.md §2 tokens used in scripts/main.gd and board_view.gd; built-in font only (games/orbit-decay/tests/test_glyphs.gd) |
| A2 | SHIP | Unknown — pending: not measured | shape and number cues exist (DESIGN.md §5); no grayscale screenshot taken |
| A3 | SHIP | Pass | games/orbit-decay/icon.png from tools/make_icon.py; no other art assets in the project |
| A4 | HIT | Unknown — pending: not measured | builder review of the contact sheets only; no external design review |
| A5 | HIT | Unknown — pending: needs adults 40+ | no tester comments |
| A6 | HIT | Unknown — pending: needs adults 40+ | first-of-tier moment: status line names the tier and the cell outline fades over 0.6 s (games/orbit-decay/tests/test_peak.gd); not seen on a device or by players |

## 8. UI, layout and readability

| ID | Tier | Status | Evidence |
|---|---|---|---|
| U1 | SHIP | Unknown — pending: not measured | code half: SafeArea.attach(page_scroll) with games/orbit-decay/tests/test_safe_area.gd; no notched-device screenshot |
| U2 | SHIP | Pass | games/orbit-decay/tests/test_scene.gd checks every label >= 16 px; qa_capture audit issues=0 at 100% and 150% |
| U3 | SHIP | Pass | games/orbit-decay/tests/test_scene.gd checks buttons >= 48 px; qa_capture audit target check issues=0 |
| U4 | SHIP | Unknown — pending: not measured | DESIGN.md §2 lists computed ratios; no contrast script run on this build |
| U5 | SHIP | Pass | qa_capture.gd windowed run: QA_LAYOUT_DONE shots=20 issues=0 (320 to 1024 wide, portrait and landscape, 100% and 150%) |
| U6 | SHIP | Pass | How to play has Back to orbit; the locked panel offers Start new orbit and Undo; Restart asks first (games/orbit-decay/scripts/main.gd) |
| U7 | HIT | Fail | text size, reduce motion and high contrast are on the main screen (games/orbit-decay/tests/test_contrast_mode.gd); no sound or haptic toggles (the game has neither) |
| U8 | HIT | Unknown — pending: not measured | copy review not done |

## 9. Accessibility (adults 40+)

| ID | Tier | Status | Evidence |
|---|---|---|---|
| X1 | SHIP | Unknown — pending: not measured | tier shapes, numbers, debris X and broom bar (DESIGN.md §5); no grayscale or colour-blind screenshot |
| X2 | SHIP | Pass | every action has a button (orbit, thrust, undo, restart); swipe is optional (games/orbit-decay/tests/test_scene.gd) |
| X3 | SHIP | Unknown — pending: not measured | accessibility names on all buttons and 24 cells (games/orbit-decay/tests/test_access.gd); not tested with VoiceOver or TalkBack |
| X4 | HIT | Pass | text size 100/125/150%, reduce motion and a saved high-contrast switch (games/orbit-decay/tests/test_contrast_mode.gd, test_progress.gd) |
| X5 | HIT | Unknown — pending: needs adults 40+ | no 40+ sessions |

## 10. Audio and haptics

| ID | Tier | Status | Evidence |
|---|---|---|---|
| S1 | SHIP | Pass | the game plays no sound and has no audio nodes (grep of scripts/ and scenes/) |
| S2 | HIT | Fail | no sound in this build |
| S3 | HIT | Fail | no haptics in this build |

## 11. Progression and retention design

| ID | Tier | Status | Evidence |
|---|---|---|---|
| P1 | SHIP | Pass | progress saves after every move; an unusable save starts a new orbit and says so (games/orbit-decay/tests/test_progress.gd, test_recovered.gd) |
| P2 | HIT | N/A | endless mode; score and best are shown |
| P3 | HIT | Fail | no daily set |
| P4 | HIT | N/A — endless mode, no level list (L1) | no levels or milestones |
| P5 | SHIP | Pass | no ads, timers, accounts or streak penalties in scripts/; status copy is plain (see D4) |

## 12. Monetization (when added)

| ID | Tier | Status | Evidence |
|---|---|---|---|
| M1 | SHIP | N/A | no monetization |
| M2 | SHIP | N/A | no monetization |
| M3 | HIT | N/A | no monetization |

## 13. Technical quality and performance

| ID | Tier | Status | Evidence |
|---|---|---|---|
| T1 | SHIP | Unknown — pending: not measured | no device timing |
| T2 | SHIP | Unknown — pending: not measured | no profiler capture |
| T3 | SHIP | Unknown — pending: 30-minute monkey test not run | games/orbit-decay/tests/all headless tests exit 0 (see README) |
| T4 | SHIP | Unknown — pending: not measured | Plays offline by design: no gameplay step needs a connection. Since 2026-12-19 the shared first-party telemetry sender queues usage events on the device and sends them later over HTTPS; play never waits on it. Airplane-mode device test not run. |
| T5 | SHIP | Pass | every tests/test_*.gd exits 0 with no SCRIPT ERROR, Parse Error or FAIL lines (README lists the commands) |
| T6 | SHIP | Unknown — pending: not measured | no real-device check recorded |
| T7 | HIT | Unknown — pending: not measured | build size not measured |

## 14. Localization

| ID | Tier | Status | Evidence |
|---|---|---|---|
| Z1 | SHIP | Fail | store copy in en-US only (docs/store/en-US.json); no i18n files |
| Z2 | SHIP | Pass | docs/store/en-US.json describes 3 rings, 8 sectors, 8 tiers, as in the build |
| Z3 | HIT | Unknown — pending: not measured | no translations to review |
| Z4 | HIT | Fail | UI strings are literals in scripts/main.gd; no string table |

## 15. Store page and discoverability (ASO)

| ID | Tier | Status | Evidence |
|---|---|---|---|
| O1 | SHIP | Unknown — pending: not measured | no 60 px icon contact sheet |
| O2 | SHIP | Unknown — pending: not measured | store screenshots not captured (docs/screenshots holds QA layout shots, not store art) |
| O3 | SHIP | Pass | games/orbit-decay/docs/store/en-US.json: describes the rule, no ads, no account, no data collection. The store copy now describes first-party monthly-active-device statistics and the Settings off switch. |
| O4 | HIT | Unknown — pending: not measured | no keyword sheet |
| O5 | HIT | Unknown — pending: not measured | no preview video |
| O6 | HIT | Unknown — pending: not measured | no product page test |

## 16. Store policy and compliance

| ID | Tier | Status | Evidence |
|---|---|---|---|
| R1 | SHIP | Pass | no 'prototype', 'debug' or 'test' text in player-facing strings (test_glyphs.gd gathers them; grep of scripts/) |
| R2 | SHIP | Unknown — pending: not measured | review notes not written |
| R3 | SHIP | Unknown — pending: not measured | portfolio review not run |
| R4 | SHIP | Unknown — pending: owner to enter the telemetry answers in both consoles | Telemetry decision 2026-12-19: App Privacy "Data Not Linked to You: Usage Data (Product Interaction), Identifiers (Device ID); not used for tracking"; Play Data safety "App activity: App interactions; Device or other IDs" — collected, not shared, encrypted in transit; Android INTERNET permission on. Owner to enter both answers in the consoles. |
| R5 | SHIP | Unknown — pending: not measured | no rating questionnaire answered |
| R6 | SHIP | Unknown — pending: not measured | owner declarations not made |

## 17. Analytics and experiment readiness

| ID | Tier | Status | Evidence |
|---|---|---|---|
| E1 | HIT | Unknown — pending: not measured | no store analytics yet; no game-specific event-funnel analytics.  |
| E2 | HIT | Pass | games/orbit-decay/DESIGN.md §10 lists the events; nothing is recorded or sent |
| E3 | HIT | Fail | no retention targets in docs/research/decision-log.md |

## 18. Playtest evidence

| ID | Tier | Status | Evidence |
|---|---|---|---|
| Q1 | SHIP | Unknown — pending: not measured | no internal play-through by someone other than the builder |
| Q2 | HIT | Unknown — pending: needs adults 40+ | no adults 40+ playtest |
| Q3 | HIT | Unknown — pending: not measured | no playtest issues yet |

## 19. Hit signals (measured after launch)

Metrics are measured after launch; no data exists yet.

| ID | Tier | Status | Evidence |
|---|---|---|---|
| §19 D1 retention | HIT | Unknown — pending: not measured | no store or analytics data yet; no decision-log target written |
| §19 D7 retention | HIT | Unknown — pending: not measured | no store or analytics data yet; no decision-log target written |
| §19 D30 retention | HIT | Unknown — pending: not measured | no store or analytics data yet; no decision-log target written |
| §19 D7 / D1 ratio | HIT | Unknown — pending: not measured | no store or analytics data yet; no decision-log target written |
| §19 Store rating | HIT | Unknown — pending: not measured | no store or analytics data yet; no decision-log target written |
| §19 Product page conversion | HIT | Unknown — pending: not measured | no store or analytics data yet; no decision-log target written |
| §19 Organic installs | HIT | Unknown — pending: not measured | no store or analytics data yet; no decision-log target written |
| §19 Crash-free sessions | HIT | Unknown — pending: not measured | no store or analytics data yet; no decision-log target written |
| §19 Level funnel | HIT | N/A | endless mode; no levels to measure |
