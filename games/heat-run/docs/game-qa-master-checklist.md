# Game QA Master Checklist: Heat Run

> **Telemetry:** Configured native releases send minimal first-party usage statistics (such as app opens, sessions and active days) to count monthly active devices (a proxy for MAU). Collection is on by default with a Settings off switch; builds without telemetry configuration, Web exports and forks send nothing. No user content is sent. See [Game Foundry telemetry policy](../../../docs/TELEMETRY.md).

Copied from `docs/game-qa-master-checklist.md` with one row per ID. Status is `Pass`, `Fail`, `N/A` or `Unknown`; every `Pass` has an evidence pointer. Items that need people or a store are `Unknown — pending: needs adults 40+` or `Unknown — pending: not measured`. Snapshot: 2026-11-29, updated 2026-12-02 (game-improve run 20261202-2003).

**Release gate: not met.** Heat Run is endless (L1), has no playtests with adults 40+, no audio or haptics, no device run, and no store listing. The store listing is a draft in `docs/store/STORE.md`, not submitted.

## 1. Concept and demand

| ID | Tier | Status | Evidence |
|---|---|---|---|
| C1 | SHIP | Fail | DESIGN.md header states the player gain and the town, but names no age band; the 40+ band is not chosen yet |
| C2 | SHIP | Pass | Original palette and shapes in scripts/catalog.gd and scripts/glyph_shape.gd; icon from tools/make_icon.py; name clearance still open (R3) |
| C3 | HIT | Unknown — pending: not measured | No keyword volume recorded for Heat Run (docs/store/en-US.json keyword_status: unmeasured) |
| C4 | HIT | Unknown — pending: not measured | No competitor table or dated reviews yet |
| C5 | HIT | Unknown — pending: needs adults 40+ | No playtest notes; Q2 not run |
## 2. The hook: the first 60 seconds

| ID | Tier | Status | Evidence |
|---|---|---|---|
| H1 | SHIP | Unknown — pending: not measured | No device stopwatch. Build has no sign-up, consent wall or intro: the board is the first screen (scripts/main.gd) |
| H2 | SHIP | Unknown — pending: needs adults 40+ | No first-time tester has been recorded (Q2) |
| H3 | SHIP | N/A | Endless run, no levels and no first-win state (see L1) |
| H4 | HIT | N/A | No levels (see L1) |
| H5 | HIT | Pass | A new lifetime job (tier 3 and up) shows a brass "New job" ribbon and status sentence (scripts/board_view.gd celebrate; tests/test_reward.gd, 42 checks). Not yet seen by players |
| H6 | HIT | N/A | Endless run: New run after game over is the next step; there is no level to move on from |
| H7 | HIT | Pass | Three-step first-run coach advancing on real actions (slide, merge, Patrol rule) in tests/test_coach.gd (29 checks); event list in DESIGN.md. No game-specific event-funnel analytics in the build by design.  |
## 3. Core loop and gameplay

| ID | Tier | Status | Evidence |
|---|---|---|---|
| G1 | SHIP | Pass | Loop is read board, swipe, pop, status line, Heat. DESIGN.md Motion and Puzzle feedback; tests/test_scene.gd (17 checks) |
| G2 | SHIP | Pass | tests/test_rules.gd 99 checks, 0 failures; tests/test_sim.gd 200 games, invalid=0; tests/test_greedy_sim.gd 74610 checks, 0 failures |
| G3 | SHIP | N/A | Random-spawn merge game, not a logic puzzle with a unique answer; luck comes from spawns (see D1) |
| G4 | SHIP | Pass | Undo is unlimited (tests/test_scene.gd Undo check); tests/test_sim.gd checks 2352 undos restore the exact state; Restart asks first (confirm dialog) |
| G5 | SHIP | N/A | Nothing is graded; there is no answer to accept or reject |
| G6 | HIT | Fail | One rule set in DESIGN.md; no later mechanics planned yet |
| G7 | HIT | Unknown — pending: not measured | No playtest timings. Save round trip keeps the whole run (tests/test_progress.gd, 29 checks). Simulated median 108 moves is not human play |
| G8 | HIT | Pass | Hint button: Rules.suggest_move names the safest slide with a reason and outlines its arrow; tests/test_hint.gd (32028 checks over 200 seeded runs: never a no-op, never mutates, deterministic) |
## 4. Levels and content

Note L1: endless mode (no level list). Section 4 items apply to levels, so most are N/A.

| ID | Tier | Status | Evidence |
|---|---|---|---|
| L1 | SHIP | N/A | Endless mode, no level list: the run ends when no swipe can move. The 60-level count does not apply |
| L2 | SHIP | N/A | No levels; every reachable state is validated instead (tests/test_sim.gd, tests/test_greedy_sim.gd) |
| L3 | SHIP | N/A | No levels |
| L4 | SHIP | N/A | No levels |
| L5 | SHIP | N/A | No levels. The Patrol rule first appears at 5 Heat, which is the only ramp (scripts/rules.gd) |
| L6 | HIT | N/A | No levels |
| L7 | HIT | Unknown — pending: not measured | No playtest timings; simulated median is not human play |
| L8 | HIT | N/A | No level generator; random spawns are the content |
| L9 | HIT | N/A | No levels; tier names are fixed in scripts/catalog.gd |
| L10 | HIT | N/A | Not a word game |
## 5. Difficulty and fairness

| ID | Tier | Status | Evidence |
|---|---|---|---|
| D1 | SHIP | Unknown — pending: not measured | Rules review by a person not done. Spawns are seeded random draws (scripts/rules.gd _roll_crime), so outcomes depend partly on luck |
| D2 | SHIP | Pass | No timer anywhere in scripts/ or scenes/ (grep); DESIGN.md Brisk; How to play says nothing is timed |
| D3 | HIT | Unknown — pending: not measured | no game-specific event-funnel analytics and no playtest completion data |
| D4 | HIT | Pass | Calm copy: "Nothing can slide up. Try another way." and "Patrol busted 2 job(s)." (scripts/main.gd, scripts/rules.gd _note) |
## 6. Game feel and animation

| ID | Tier | Status | Evidence |
|---|---|---|---|
| F1 | SHIP | Unknown — pending: not measured | No 60 fps device recording. Pop starts on the next frame; the no-op fade starts at once |
| F2 | SHIP | Pass | apply_direction is synchronous and no tween gates input; tests/test_access.gd: two moves in one frame are both applied |
| F3 | SHIP | Pass | tests/test_access.gd: with Reduce motion on, no tile pops; the game stays fully playable |
| F4 | SHIP | Pass | tests/test_access.gd: after repeated moves every tile is at exactly Vector2.ONE; no-op tint returns to exactly white |
| F5 | HIT | Pass | Tile pop for each merge, and a larger ribbon only for a new lifetime job (rarer as play goes on). No flashing elements; reduce motion skips the ribbon |
| F6 | HIT | Pass | Tile pop uses a back ease-out and the no-op fade a sine ease-out (scripts/board_view.gd _pop, nudge) |
## 7. Art and visual identity

| ID | Tier | Status | Evidence |
|---|---|---|---|
| A1 | SHIP | Pass | Palette tokens in scripts/catalog.gd match the DESIGN.md colour table; built-in font only (DESIGN.md Type scale) |
| A2 | SHIP | Pass | Each tile has a drawn shape, a name and a tier number, so cells read without colour. docs/screenshots/grayscale_w414_port_t100.png |
| A3 | SHIP | Pass | Original assets only: icon from tools/make_icon.py, no imported art, font, sound or image files (DESIGN.md Icon brief) |
| A4 | HIT | Unknown — pending: needs adults 40+ | Builder review only; no independent design review yet |
| A5 | HIT | Unknown — pending: needs adults 40+ | No tester comments yet |
| A6 | HIT | Pass | New-job ribbon in brass with dark ink, 9.41:1 (DESIGN.md Contrast; tests/test_reward.gd) |
## 8. UI, layout and readability

| ID | Tier | Status | Evidence |
|---|---|---|---|
| U1 | SHIP | Unknown — pending: not measured | Safe-area helper tested (tests/test_safe_area.gd, 7 checks); qa_capture fits 320x568, 375x812 and 414x896 insets. No notched-device screenshot |
| U2 | SHIP | Pass | tests/test_access.gd: no text under 16 px at 100%, 125% or 150%; docs/screenshots QA_LAYOUT_DONE shots=20 issues=0 (MIN_FONT 16) |
| U3 | SHIP | Pass | qa_capture issues=0 at the 48 px minimum: arrows 68x50, side buttons 50, text size 50, Reduce motion 48 |
| U4 | SHIP | Pass | DESIGN.md Contrast table, lowest 4.80:1 (tier 6 ink on fill); all text pairs at or above 4.5:1 |
| U5 | SHIP | Pass | qa_capture issues=0 at 320x568, 375x812, 414x896, 768x1024, 1024x1366, portrait and landscape, at 100% and 150%. At 150% the screen scrolls (QA_INFO lines) |
| U6 | SHIP | Pass | Every overlay has a close (Got it, Keep playing, Undo last move, New run); progress saves on every move |
| U7 | HIT | Fail | Text size and Reduce motion are one tap away; there is no contrast option and no sound or haptic toggles |
| U8 | HIT | Unknown — pending: needs adults 40+ | Copy written by the builder; no plain-language review yet |
## 9. Accessibility (adults 40+)

| ID | Tier | Status | Evidence |
|---|---|---|---|
| X1 | SHIP | Pass | Tiles show shape, name and tier; Heat is a number plus pips; docs/screenshots/grayscale_w414_port_t100.png |
| X2 | SHIP | Pass | Every action has a single tap (arrows, Undo, Restart, How to play, text size, Reduce motion); swipe is optional (tests/test_scene.gd) |
| X3 | SHIP | Unknown — pending: not measured | Names set and tested (tests/test_access.gd, 38 checks); VoiceOver and TalkBack not run |
| X4 | HIT | Fail | No high-contrast option (7:1 target). Text size and Reduce motion exist |
| X5 | HIT | Unknown — pending: needs adults 40+ | No sessions with adults in any band |
## 10. Audio and haptics

| ID | Tier | Status | Evidence |
|---|---|---|---|
| S1 | SHIP | N/A | No sound or haptics in this build, so there is no toggle to test |
| S2 | HIT | Fail | No sound (no AudioStream or player nodes in scripts/ or scenes/) |
| S3 | HIT | Fail | No haptics (no vibration call in scripts/) |
## 11. Progression and retention design

| ID | Tier | Status | Evidence |
|---|---|---|---|
| P1 | SHIP | Pass | Saves after every move and rejects tampered files; an unreadable save is copied aside and the player is told a new run started (tests/test_progress.gd 50 checks, tests/test_coach.gd). App-kill and low-storage device tests not run |
| P2 | HIT | Fail | Only Score and Best are shown; no journey view |
| P3 | HIT | Fail | No daily puzzle or streak |
| P4 | HIT | N/A | No levels or milestones |
| P5 | SHIP | Pass | No timers, streaks, loot boxes or pressure copy; nothing is forced (DESIGN.md; scripts/main.gd) |
## 12. Monetization (when added)

| ID | Tier | Status | Evidence |
|---|---|---|---|
| M1 | SHIP | N/A | No monetization in this build: no ads, purchases or payment code |
| M2 | SHIP | N/A | No monetization in this build |
| M3 | HIT | N/A | No monetization in this build |
## 13. Technical quality and performance

| ID | Tier | Status | Evidence |
|---|---|---|---|
| T1 | SHIP | Unknown — pending: not measured | No device timing |
| T2 | SHIP | Unknown — pending: not measured | No profiler capture |
| T3 | SHIP | Unknown — pending: not measured | No 30-minute monkey test. Full headless run exits 0 with no errors (see T5) |
| T4 | SHIP | Unknown — pending: not measured | Plays offline by design: no gameplay step needs a connection. Since 2026-12-19 the shared first-party telemetry sender queues usage events on the device and sends them later over HTTPS; play never waits on it. Airplane-mode device test not run. |
| T5 | SHIP | Pass | All ten headless files exit 0 with no SCRIPT ERROR or FAIL lines, 2026-11-29 (test_rules 99, test_progress 29, test_scene 17, test_safe_area 7, test_sim 3, test_glyphs 8749, test_touch 12, test_access 38, test_autoplay 18, test_greedy_sim 74610 checks, 0 failures) |
| T6 | SHIP | Unknown — pending: not measured | No real iPhone or Android run. tools/godot_ios_sim_check.sh heat-run not run |
| T7 | HIT | Unknown — pending: not measured | Build size and battery not measured |
## 14. Localization

| ID | Tier | Status | Evidence |
|---|---|---|---|
| Z1 | SHIP | Pass | One listed locale, en-US (docs/store/en-US.json): subtitle 26/30, keywords 64/100 bytes, short 57/80, description 774/4000; no i18n files |
| Z2 | SHIP | Pass | Store copy names the board, the Patrol rule, text size and offline play; no level count or stale numbers (grep) |
| Z3 | HIT | Unknown — pending: not measured | Owner review of en-US not done (english_review: not yet reviewed) |
| Z4 | HIT | Fail | UI strings are hard-coded English; no string tables |
## 15. Store page and discoverability (ASO)

| ID | Tier | Status | Evidence |
|---|---|---|---|
| O1 | SHIP | Unknown — pending: not measured | No 60 px icon contact sheet made |
| O2 | SHIP | Unknown — pending: not measured | No store screenshots exported from a device; real play frames are in docs/screenshots/ |
| O3 | SHIP | Pass | Store copy checked against the build: rules, text size and offline play match scripts/rules.gd and scripts/main.gd; owner review pending |
| O4 | HIT | Unknown — pending: not measured | keyword_status: unmeasured |
| O5 | HIT | Fail | No preview video made |
| O6 | HIT | Unknown — pending: not measured | No store listing is live, so no A/B test |
## 16. Store policy and compliance

| ID | Tier | Status | Evidence |
|---|---|---|---|
| R1 | SHIP | Pass | grep of scripts/ and scenes/: no prototype, TODO, test or debug in player text; tests/test_glyphs.gd collects every visible string |
| R2 | SHIP | Unknown — pending: not measured | Review notes not written; needed only at submission |
| R3 | SHIP | Unknown — pending: not measured | Name clearance not done (docs/ideas/merge-grid-variants-2026-11-29.md section 1: not cleared yet); portfolio review not done |
| R4 | SHIP | Unknown — pending: owner to enter the telemetry answers in both consoles | Telemetry decision 2026-12-19: App Privacy "Data Not Linked to You: Usage Data (Product Interaction), Identifiers (Device ID); not used for tracking"; Play Data safety "App activity: App interactions; Device or other IDs" — collected, not shared, encrypted in transit; Android INTERNET permission on. Owner to enter both answers in the consoles. |
| R5 | SHIP | Unknown — pending: not measured | Age questionnaire not answered (docs/store/en-US.json age_rating) |
| R6 | SHIP | Unknown — pending: not measured | Owner declarations not made |
## 17. Analytics and experiment readiness

| ID | Tier | Status | Evidence |
|---|---|---|---|
| E1 | HIT | Unknown — pending: not measured | No store analytics live; the build has no game-specific event-funnel analytics.  |
| E2 | HIT | Pass | DESIGN.md Event list maps nine events to code paths; nothing is collected |
| E3 | HIT | Fail | No Heat Run retention targets in docs/research/decision-log.md |
## 18. Playtest evidence

| ID | Tier | Status | Evidence |
|---|---|---|---|
| Q1 | SHIP | Unknown — pending: needs adults 40+ | No internal play-through by a tester other than the builder |
| Q2 | HIT | Unknown — pending: needs adults 40+ | Five adults in the target bands not recruited |
| Q3 | HIT | Unknown — pending: not measured | No issue list from testers yet |
## 19. Hit signals (measured after launch)

| ID | Tier | Status | Evidence |
|---|---|---|---|
