# Game QA Master Checklist: Right of Way

> **Telemetry:** Configured native releases send minimal first-party usage statistics (such as app opens, sessions and active days) to count monthly active installs (a proxy for MAU). Collection is on by default with a Settings off switch; builds without telemetry configuration, Web exports and forks send nothing. No user content is sent. See [Game Foundry telemetry policy](../../../docs/TELEMETRY.md).

Copy of `docs/game-qa-master-checklist.md` (2026-11-29) for Right of Way (GF-108, slug `right-of-way`). Every section and ID is kept. Columns: ID, tier, status and evidence.

Status: **Pass** = evidence linked below. **Fail** = checked and not met. **Unknown** = not yet measured, with the reason. **N/A** = does not apply to this build, with the reason. Unknown counts as Fail for a Ship gate. Evidence paths are relative to `games/right-of-way/`.

Read the checklist's own note first: no checklist guarantees a hit. Endless mode: **L1** (no level list) is the note for every level item, so the level rows are N/A.

**Ship gate: not met.** 31 of 56 [SHIP] rows are not Pass: C1, H1, H2, H3, G3, G5, L1, L2, L3, L4, L5, D1, F1, U1, X3, P1, T1, T2, T3, T4, T6, Z1, O1, O2, R1, R2, R3, R4, R5, R6, Q1. Store submission is not ready.

## 1. Concept and demand

| ID | Tier | Status | Evidence |
|---|---|---|---|
| C1 | SHIP | Fail | DESIGN.md Positioning names adults 40+, but no age band is chosen; AGENTS.md leaves the band open |
| C2 | SHIP | Pass | DESIGN.md: "Every name, color, glyph and sentence here is original"; icon from tools/make_icon.py; no audio or third-party files |
| C3 | HIT | Unknown | Unknown — pending: not measured (no keyword volume for this listing; docs/store/en-US.json keyword_status unmeasured) |
| C4 | HIT | Unknown | Unknown — pending: not measured (no competitor table) |
| C5 | HIT | Unknown — pending: needs adults 40+ | Needs playtest notes from adults 40+ (Q2) |
## 2. The hook: the first 60 seconds

| ID | Tier | Status | Evidence |
|---|---|---|---|
| H1 | SHIP | Unknown | Unknown — pending: not measured (no cold-start stopwatch on a device). No sign-up; first tap is a move (tests/test_scene.gd) |
| H2 | SHIP | Unknown — pending: needs adults 40+ | Playtest (Q2) not run |
| H3 | SHIP | N/A | Endless mode: there is no level 1 and no solved state (see L1) |
| H4 | HIT | N/A | Endless mode: no levels (see L1) |
| H5 | HIT | Unknown | Unknown — pending: not measured. There is no solved state; merges pop (tests/test_access.gd), see F5 |
| H6 | HIT | N/A | Endless mode: no next board to reach |
| H7 | HIT | N/A | No tutorial steps; How to play is one screen; no event logging (see E2) |
## 3. Core loop and gameplay

| ID | Tier | Status | Evidence |
|---|---|---|---|
| G1 | SHIP | Pass | Loop: read board, swipe, pop or cue, score. docs/screenshots/w414_port_t100.png; tests/test_scene.gd |
| G2 | SHIP | Pass | tests/test_rules.gd 233 checks, 0 failures; tests/test_sim.gd 200 games, every step valid; tests/test_greedy_sim.gd 153,240 checks, 0 failures |
| G3 | SHIP | Unknown | Unknown — pending: not measured (endless; no solver; no solved state to prove) |
| G4 | SHIP | Pass | tests/test_scene.gd: undo restores board and RNG exactly; Restart opens a confirmation first. tests/test_undo_stress.gd: 1,000 seeded actions through the real scene, 301 undos each restore the exact state JSON (1,310 checks, 0 failures, 2026-12-05) |
| G5 | SHIP | N/A | Endless mode: no answer grading |
| G6 | HIT | Fail | No level plan; the rules are the same for the whole run (HIT) |
| G7 | HIT | Unknown | Unknown — pending: not measured (no device timings). Save round trip after every move: tests/test_progress.gd |
| G8 | HIT | Pass | Hint button names one good swipe in words and outlines its arrow; never moves, costs nothing (tests/test_hint.gd 44,181 checks: legal on 200 seeds, input unchanged; hint-only play median 70 moves vs seeded random 53). Player usefulness not measured |
## 4. Levels and content

| ID | Tier | Status | Evidence |
|---|---|---|---|
| L1 | SHIP | N/A | Endless mode (no level list). Endless board, no level count. Level tests do not apply |
| L2 | SHIP | N/A | No levels. Rules are checked by tests/test_rules.gd and tests/test_sim.gd instead |
| L3 | SHIP | N/A | No levels |
| L4 | SHIP | N/A | No levels. Simulated difficulty only: greedy median 95 moves, seeded random median 53 (tests/test_greedy_sim.gd) |
| L5 | SHIP | N/A | No levels. How to play explains the one rule on one screen |
| L6 | HIT | N/A | No levels |
| L7 | HIT | N/A | No levels; session length not measured (see G7) |
| L8 | HIT | N/A | No level generator; seeded games come from Rules.new_game |
| L9 | HIT | N/A | No level list. Tier names exist in Rules.NAMES |
| L10 | HIT | N/A | Not a word game |
## 5. Difficulty and fairness

| ID | Tier | Status | Evidence |
|---|---|---|---|
| D1 | SHIP | Fail | Each spawn is a random draw from a seeded RNG (Scooter, E-Bike or Override), so outcomes depend partly on luck. A strict reading of D1 fails; owner decision needed |
| D2 | SHIP | Pass | No timer in gameplay. grep: no Timer or create_timer outside the debug-only autoplay; DESIGN.md "no timer" |
| D3 | HIT | Unknown | Unknown — pending: not measured (no detailed gameplay analytics)  |
| D4 | HIT | Unknown | Unknown — pending: needs an independent copy review (status copy in scripts/main.gd is calm) |
## 6. Game feel and animation

| ID | Tier | Status | Evidence |
|---|---|---|---|
| F1 | SHIP | Unknown | Unknown — pending: not measured (no 60 fps screen recording) |
| F2 | SHIP | Pass | Moves apply synchronously; pops and cues are visual only (scripts/cell_view.gd). tests/test_touch.gd swipes do not wait for tweens |
| F3 | SHIP | Pass | tests/test_access.gd: no tile pop with reduce motion, cues static; setting saved (tests/test_scene.gd) |
| F4 | SHIP | Pass | tests/test_access.gd: every cell returns to offset scale 1.0 after the pop; the cue clears after 0.9 s |
| F5 | HIT | Unknown | Unknown — pending: player reaction not measured. A first-ever tier above 2 now gets a gold ring and "New on your street" line (tests/test_garage.gd) |
| F6 | HIT | Pass | Pops use back ease-out and cues use elastic ease-out (scripts/cell_view.gd); no linear snaps |
## 7. Art and visual identity

| ID | Tier | Status | Evidence |
|---|---|---|---|
| A1 | SHIP | Pass | scripts/palette.gd tokens match DESIGN.md; screenshots in docs/screenshots/ |
| A2 | SHIP | Pass | Tiles carry name, tier number and axis glyph; blocked = outline, band and word. Grayscale check of docs/screenshots/w414_port_t100.png (run during QA; not committed) |
| A3 | SHIP | Pass | DESIGN.md Icon brief: original art from tools/make_icon.py; no third-party assets |
| A4 | HIT | Unknown | Unknown — pending: needs design review with store-style screenshots (HIT) |
| A5 | HIT | Unknown | Unknown — pending: needs adults 40+ and a design review (HIT) |
| A6 | HIT | Pass | No solve state; the reward is the first arrival of each vehicle: gold ring plus status line, static with Reduce motion (tests/test_garage.gd). Player reaction not measured |
## 8. UI, layout and readability

| ID | Tier | Status | Evidence |
|---|---|---|---|
| U1 | SHIP | Unknown | Unknown — pending: not measured on a notched device. Inset maths: tests/test_safe_area.gd 7 checks; qa fit check uses notch insets (59/34) and passes at 375x812 and 414x896 |
| U2 | SHIP | Pass | tests/test_qa_hooks.gd: every base font 16 px or larger at 100%; scales with text size. qa_capture audit checks labels |
| U3 | SHIP | Pass | qa_capture audit: every button 48 px or taller; tests/test_qa_hooks.gd: Text size buttons 48 px. Board cells are 84 px and not buttons |
| U4 | SHIP | Pass | tests/test_scene.gd contrast pairs: every text pair and tier fill at least 4.5:1 |
| U5 | SHIP | Pass | qa_capture: QA_LAYOUT_DONE shots=20 issues=0 (100% portrait and landscape). 150% scrolls, does not clip (QA_INFO lines) |
| U6 | SHIP | Pass | How to play has Close, Escape closes it; game over offers Undo and New game; Restart asks first (tests/test_scene.gd) |
| U7 | HIT | Pass | Reduce motion and Text size on the main screen: docs/screenshots/w414_port_t100.png |
| U8 | HIT | Unknown | Unknown — pending: copy review not done by someone other than the builder |
## 9. Accessibility (adults 40+)

| ID | Tier | Status | Evidence |
|---|---|---|---|
| X1 | SHIP | Pass | No color-only cue: tile name, tier number, axis glyph; blocked cue is outline, band and word. Grayscale check run during QA |
| X2 | SHIP | Pass | Arrow buttons and arrow keys call the same move path as swipes (tests/test_scene.gd); swipe is optional |
| X3 | SHIP | Unknown | Unknown — pending: accessibility inspector and VoiceOver not run. Names exist: tests/test_access.gd (72 checks) |
| X4 | HIT | Pass | Text size (100, 125, 150%) and reduce motion persist. No separate toggle: every text pair is already at least 7:1 by default (tests/test_contrast_7.gd, lowest MUTED/PANEL 8.45) |
| X5 | HIT | Unknown — pending: needs adults 40+ | Sessions with adults 40–49, 50–64 and 65+ not run |
## 10. Audio and haptics

| ID | Tier | Status | Evidence |
|---|---|---|---|
| S1 | SHIP | Pass | No sound or haptics in the build (DESIGN.md Sound and haptics); the game is fully playable silent |
| S2 | HIT | Fail | No sound in this build (HIT); DESIGN.md defers sound |
| S3 | HIT | Fail | No haptics in this build (HIT) |
## 11. Progression and retention design

| ID | Tier | Status | Evidence |
|---|---|---|---|
| P1 | SHIP | Unknown | Progress saves after every move; tests/test_progress.gd (54 checks) covers atomic write, corrupt-file reset and old saves without top_tier. A corrupt save now shows a calm note saying whether the best score was kept (tests/test_garage.gd). App kill, update and low storage on a device are not tested |
| P2 | HIT | Pass | How to play shows "Your garage": reached vehicles by name, the rest "not reached yet" (Main.garage_text, tests/test_garage.gd). Overlay screenshot not captured |
| P3 | HIT | Fail | No daily puzzle (HIT) |
| P4 | HIT | Pass | No levels; milestones are the first arrival of tiers 3 to 8, saved as top_tier and noted once each (tests/test_garage.gd, tests/test_progress.gd) |
| P5 | SHIP | Pass | No timers, no streak resets, no urgency copy; no ads or purchases |
## 12. Monetization (when added)

| ID | Tier | Status | Evidence |
|---|---|---|---|
| M1 | SHIP | Pass | Free, no ads, no purchases in the build; docs/store/en-US.json says so (draft, not submitted) |
| M2 | SHIP | Pass | No monetization in the build |
| M3 | HIT | N/A | No ads and no purchases |
## 13. Technical quality and performance

| ID | Tier | Status | Evidence |
|---|---|---|---|
| T1 | SHIP | Unknown | Unknown — pending: device timing not measured |
| T2 | SHIP | Unknown | Unknown — pending: profiler capture not run |
| T3 | SHIP | Unknown | Unknown — pending: 30-minute monkey test and store vitals not run. Full headless test run is clean (T5) |
| T4 | SHIP | Unknown | Plays offline by design: no gameplay step needs a connection. Since 2026-12-19 the shared first-party telemetry sender queues usage events on the device and sends them later over HTTPS; play never waits on it. Airplane-mode device test not run. |
| T5 | SHIP | Pass | All 14 tests/test_*.gd exit 0 with no SCRIPT ERROR, Parse Error or FAIL lines (2026-12-05 improvement run) |
| T6 | SHIP | Unknown | Unknown — pending: no iPhone or Android device check. tools/godot_ios_sim_check.sh right-of-way not run |
| T7 | HIT | Unknown | Unknown — pending: build size not measured (no export run) |
## 14. Localization

| ID | Tier | Status | Evidence |
|---|---|---|---|
| Z1 | SHIP | Unknown | Unknown — pending: not measured (en-US master only; check_i18n.py not run for this game) |
| Z2 | SHIP | Pass | docs/store/en-US.json describes only implemented behaviour: endless, 4 by 4 board, text sizes, no ads or account |
| Z3 | HIT | Unknown | Unknown — pending: no native review (single locale) |
| Z4 | HIT | Fail | UI strings are hard-coded English; no string tables (HIT) |
## 15. Store page and discoverability (ASO)

| ID | Tier | Status | Evidence |
|---|---|---|---|
| O1 | SHIP | Unknown | Unknown — pending: not measured (no 60 px icon contact sheet) |
| O2 | SHIP | Unknown | Unknown — pending: no store screenshots yet; docs/screenshots are QA captures, not store frames |
| O3 | SHIP | Pass | docs/store/en-US.json states only what the build does; owner review pending |
| O4 | HIT | Unknown | Unknown — pending: not measured (keyword demand) |
| O5 | HIT | Unknown | Unknown — pending: no preview video |
| O6 | HIT | Unknown | Unknown — pending: no store test run |
## 16. Store policy and compliance

| ID | Tier | Status | Evidence |
|---|---|---|---|
| R1 | SHIP | Unknown | Unknown — pending: full human play-through. grep of player-facing strings finds no "prototype", "TODO", "test" or "debug" |
| R2 | SHIP | Unknown | Unknown — pending: review notes not written |
| R3 | SHIP | Unknown | Unknown — pending: portfolio review (distinct mechanic; similar-app count not checked here) |
| R4 | SHIP | Unknown — pending: owner to enter the telemetry answers in both consoles | Telemetry decision 2026-12-19: App Privacy "Data Not Linked to You: Usage Data (Product Interaction), Identifiers (Device ID); not used for tracking"; Play Data safety "App activity: App interactions; Device or other IDs" — collected, not shared, encrypted in transit; Android INTERNET permission on. Owner to enter both answers in the consoles. |
| R5 | SHIP | Unknown | Unknown — pending: store console record |
| R6 | SHIP | Unknown | Unknown — pending: account owner |
## 17. Analytics and experiment readiness

| ID | Tier | Status | Evidence |
|---|---|---|---|
| E1 | HIT | Pass | no detailed gameplay analytics code (grep); see the shared telemetry disclosure above.  |
| E2 | HIT | Pass | Event list in DESIGN.md "Key events (E2)". Nothing is logged or sent |
| E3 | HIT | Fail | No retention targets written; the decision log is outside this game folder |
## 18. Playtest evidence

| ID | Tier | Status | Evidence |
|---|---|---|---|
| Q1 | SHIP | Unknown | Unknown — pending: needs a tester other than the builder |
| Q2 | HIT | Unknown — pending: needs adults 40+ | Five unguided sessions not run |
| Q3 | HIT | N/A | No playtest issues exist yet |
## 19. Hit signals (measured after launch)

| ID | Tier | Status | Evidence |
|---|---|---|---|
| D1 retention | HIT | Unknown — pending: not measured | Measured after launch; target in the decision log (not written here) |
| D7 retention | HIT | Unknown — pending: not measured | Measured after launch; target in the decision log (not written here) |
| D30 retention | HIT | Unknown — pending: not measured | Measured after launch; target in the decision log (not written here) |
| D7 / D1 ratio | HIT | Unknown — pending: not measured | Measured after launch; target in the decision log (not written here) |
| Store rating | HIT | Unknown — pending: not measured (no store listing) | Measured after launch; target in the decision log (not written here) |
| Product page conversion | HIT | Unknown — pending: not measured (no store listing) | Measured after launch; target in the decision log (not written here) |
| Organic installs | HIT | Unknown — pending: not measured (not launched) | Measured after launch; target in the decision log (not written here) |
| Crash-free sessions | HIT | Unknown — pending: not measured (not launched) | Measured after launch; target in the decision log (not written here) |
| Level funnel | HIT | N/A — endless mode: no levels | Measured after launch; target in the decision log (not written here) |

Rule in the checklist (D1 below 25% or D7 below 8% after 1,000 installs: fix the first session) applies after launch; it is not yet triggered.

## Release gate summary

A game may be submitted only when:

1. Every **[SHIP]** row in §1–§16 and §18 Q1 is `Pass` with evidence linked. **Not met:** 31 rows are not Pass (see the ship-gate line at the top). The endless-mode N/A rows (L1–L5) count against this gate as written; the owner needs to decide how an endless game is judged.
2. The level count is ≥ 60 and `test_levels.gd` proves it (L1–L3). **Not applicable:** endless mode has no level list, so this gate is not met as written.
3. All tests pass headless (T5), and a real-device check is recorded (T6). **T5 Pass** (all 10 test files, this run). **T6 not met:** no device check.
4. Retention targets are written in the decision log (E3). **Not met.** The decision log is outside this game folder.
5. The owner has authorized the submission (`AGENTS.md`). **Not given.**

## Source

Master: `docs/game-qa-master-checklist.md`. Game-specific evidence: `tests/`, `docs/screenshots/`, `docs/store/en-US.json`, `README.md`, `DESIGN.md`.
