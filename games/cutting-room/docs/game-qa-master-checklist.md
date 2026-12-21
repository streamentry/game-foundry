# Cutting Room — game QA master checklist

> **Telemetry:** Configured native releases send minimal first-party usage statistics (such as app opens, sessions and active days) to count monthly active devices (a proxy for MAU). Collection is on by default with a Settings off switch; builds without telemetry configuration, Web exports and forks send nothing. No user content is sent. See [Game Foundry telemetry policy](../../../docs/TELEMETRY.md).

Copied from `docs/game-qa-master-checklist.md` (every section and ID). Status is `Pass`, `Fail`, `Unknown` or `N/A`, each with an evidence pointer. `Unknown — pending: …` marks items that need people, a store or a device. Nothing is marked Pass without a pointer.

Shape of this build: an endless, offline puzzle with no levels (L1 is N/A: no level list). It has one screen, a local save and no network, analytics, sound or haptics. ()

Status at the last run (game-improve 20261201-0003, see README for commands): all 16 headless test files pass; `docs/screenshots` passes the layout audit (QA_LAYOUT_DONE shots=20 issues=0).

## 1. Concept and demand

| ID | Tier | Status | Evidence |
|---|---|---|---|
| C1 | SHIP | Unknown | Unknown — pending: age band not chosen (DESIGN.md states adults 40+) |
| C2 | SHIP | Pass | Pass — DESIGN.md icon brief; icon drawn by tools/make_icon.py; all names and copy written for this game |
| C3 | HIT | Unknown | Unknown — pending: search demand not measured (no keyword sheet) |
| C4 | HIT | Unknown | Unknown — pending: no competitor table |
| C5 | HIT | Unknown | Unknown — pending: needs adults 40+ (playtest notes) |
## 2. The hook: the first 60 seconds

| ID | Tier | Status | Evidence |
|---|---|---|---|
| H1 | SHIP | Unknown | Unknown — pending: stopwatch cold start on a device (no sign-up; scene opens on the board, tests/test_scene.gd) |
| H2 | SHIP | Unknown | Unknown — pending: needs adults 40+ (playtest) |
| H3 | SHIP | N/A | N/A — endless mode, no level 1; a run ends in a wrap |
| H4 | HIT | N/A | N/A — endless mode, no levels |
| H5 | HIT | Unknown | Unknown — pending: screen recording. A cut now gives a tier-scaled pop and Tier 4-5 scenes are named in the status line (scripts/feel.gd, tests/test_scene.gd) |
| H6 | HIT | Unknown | Unknown — pending: screen recording of wrap to New film (New film needs a confirm tap) |
| H7 | HIT | Fail | Fail — no game-specific event-funnel analytics (offline by design; no tutorial steps)  |
## 3. Core loop and gameplay

| ID | Tier | Status | Evidence |
|---|---|---|---|
| G1 | SHIP | Pass | Pass — DESIGN.md Core loop matches the build (swipe, status line, fade, wrap) |
| G2 | SHIP | Pass | Pass — tests/test_rules.gd 2269 checks; tests/test_sim.gd 14091 checks; tests/test_greedy_sim.gd 27518 checks; no soft-lock (wrap only when no swipe changes the board) |
| G3 | SHIP | N/A | N/A — no win or unique-solution state; spawns are random; logic solvability does not apply |
| G4 | SHIP | Pass | Pass — tests/test_undo_fuzz.gd: 1,000 seeded sequences of moves, undos, replays and save round trips, state hash checked after every undo (71,054 checks, run 20261201-0003); restart covered by tests/test_scene.gd |
| G5 | SHIP | N/A | N/A — no authored answers; any board state is valid |
| G6 | HIT | Fail | Fail — one mode; the Montage rule is the only added rule; no level plan |
| G7 | HIT | Unknown | Unknown — pending: playtest timings; kill-app resume not run (tests/test_progress.gd covers reload only) |
| G8 | HIT | Pass | Pass (headless) — Next cut names the best swipe and what it makes (Rules.hint; tests/test_hint.gd 1,919 checks on hand-built and 500 seeded boards); usefulness not playtested |
## 4. Levels and content

| ID | Tier | Status | Evidence |
|---|---|---|---|
| L1 | SHIP | N/A | N/A — endless mode (no level list) |
| L2 | SHIP | N/A | N/A — endless mode (no level list) |
| L3 | SHIP | N/A | N/A — endless mode (no level list) |
| L4 | SHIP | N/A | N/A — endless mode (no level list); random spawns, no ramp |
| L5 | SHIP | N/A | N/A — endless mode (no level list); How to play teaches the rules (main.gd) |
| L6 | HIT | N/A | N/A — endless mode (no level list) |
| L7 | HIT | N/A | N/A — endless mode (greedy median 32 moves, tests/test_greedy_sim.gd) |
| L8 | HIT | N/A | N/A — endless mode (seeded random spawns, no level generator) |
| L9 | HIT | Unknown | Unknown — pending: tile names reviewed by builder only; needs playtest |
| L10 | HIT | N/A | N/A — no word grid; poster titles are checked against a film-title denylist (tests/test_poster.gd) |
## 5. Difficulty and fairness

| ID | Tier | Status | Evidence |
|---|---|---|---|
| D1 | SHIP | Unknown | Unknown — pending: rules review (random spawns decide part of each run) |
| D2 | SHIP | Pass | Pass — no Timer nodes or timer code in scripts/ or scenes/; DESIGN.md states no timers |
| D3 | HIT | Unknown | Unknown — pending: no game-specific event-funnel analytics or playtests |
| D4 | HIT | Pass | Pass — builder copy review of MSG_* strings in scripts/main.gd (calm wording); independent review not done |
## 6. Game feel and animation

| ID | Tier | Status | Evidence |
|---|---|---|---|
| F1 | SHIP | Unknown | Unknown — pending: 60 fps recording on a device |
| F2 | SHIP | Pass | Pass — tests/test_touch.gd: back-to-back swipes register; the fade only tweens modulate and never gates a move |
| F3 | SHIP | Pass | Pass — tests/test_scene.gd: reduce motion keeps every cell at full opacity; play is unchanged |
| F4 | SHIP | Pass | Pass — tests/test_scene.gd: every fade ends at exactly full white |
| F5 | HIT | Pass | Pass (headless) — pop size rises with the tier made, 1.04 to 1.12 (scripts/feel.gd, tests/test_feel.gd); spawns keep the plain fade. Not seen on a device |
| F6 | HIT | Pass | Pass — scripts/main.gd _flash_changes uses TRANS_CUBIC with EASE_OUT |
## 7. Art and visual identity

| ID | Tier | Status | Evidence |
|---|---|---|---|
| A1 | SHIP | Pass | Pass — DESIGN.md colours and type scale; palette constants in scripts/main.gd match the hex values; docs/screenshots |
| A2 | SHIP | Unknown | Unknown — pending: grayscale screenshot check (every cell has a name and tier text) |
| A3 | SHIP | Pass | Pass — asset list: icon.png from tools/make_icon.py; built-in font; no sounds or third-party images |
| A4 | HIT | Unknown | Unknown — pending: design review with screenshots |
| A5 | HIT | Unknown | Unknown — pending: needs adults 40+ (tester comments) |
| A6 | HIT | Unknown | Unknown — pending: device recording. Cuts pop by tier, big scenes are named, wrapped films stay on the Film shelf (run 20261201-0003) |
## 8. UI, layout and readability

| ID | Tier | Status | Evidence |
|---|---|---|---|
| U1 | SHIP | Unknown | Unknown — pending: notched-device screenshot (tests/test_safe_area.gd covers inset math and scroll wiring) |
| U2 | SHIP | Pass | Pass — tests/test_scene.gd: every label at least 16 px at 100%; buttons 17 px |
| U3 | SHIP | Pass | Pass — tests/test_scene.gd: arrows and text-size buttons at least 48 px; every button at least 48 px tall |
| U4 | SHIP | Pass | Pass — computed WCAG ratios: ink on surface 12.3, muted on empty cell 8.6, dark ink on tier 3 6.5; all text at least 4.5:1 |
| U5 | SHIP | Pass | Pass — docs/screenshots: QA_LAYOUT_DONE shots=20 issues=0 at 100%, 125% and 150% text, portrait and landscape. At 150% the page scrolls (info only); tests/test_labels.gd checks every line |
| U6 | SHIP | Pass | Pass — one screen; How to play toggles; Restart confirmation can be cancelled |
| U7 | HIT | Fail | Fail — text size and reduce motion are on screen; no high-contrast option; no sound or haptic toggles |
| U8 | HIT | Unknown | Unknown — pending: copy review for reading level |
## 9. Accessibility (adults 40+)

| ID | Tier | Status | Evidence |
|---|---|---|---|
| X1 | SHIP | Pass | Pass — every cell shows name, glyph and tier text; poster rating is drawn stars plus text (scripts/star_row.gd) |
| X2 | SHIP | Pass | Pass — tests/test_scene.gd: arrow buttons move the board; no gesture is required |
| X3 | SHIP | Unknown | Unknown — pending: VoiceOver and TalkBack inspector pass (names covered by tests/test_access.gd) |
| X4 | HIT | Fail | Fail — text size and reduce motion exist; no high-contrast option (target 7:1 not met) |
| X5 | HIT | Unknown | Unknown — pending: needs adults 40+ (sessions in the 40-49, 50-64 and 65+ bands) |
## 10. Audio and haptics

| ID | Tier | Status | Evidence |
|---|---|---|---|
| S1 | SHIP | Pass | Pass — no sound exists; fully playable silent (DESIGN.md Sound and haptics: none) |
| S2 | HIT | Fail | Fail — no sound (DESIGN.md Sound and haptics: none) |
| S3 | HIT | Fail | Fail — no haptics |
## 11. Progression and retention design

| ID | Tier | Status | Evidence |
|---|---|---|---|
| P1 | SHIP | Pass | Pass (headless) — saves after every move (tests/test_progress.gd); an unreadable save now shows a notice once and keeps a .bad copy (Progress.load_result; tests/test_progress.gd, tests/test_shelf.gd) |
| P2 | HIT | Pass | Pass (headless) — Film shelf lists the last five wrapped films, newest first (tests/test_shelf.gd); five films is a thin journey, not playtested |
| P3 | HIT | Fail | Fail — no daily mode |
| P4 | HIT | Fail | Fail — no milestones |
| P5 | SHIP | Pass | Pass — no streaks, guilt copy, timers or loot; New film asks for confirmation (scripts/main.gd) |
## 12. Monetization (when added)

| ID | Tier | Status | Evidence |
|---|---|---|---|
| M1 | SHIP | N/A | N/A — free; no ads or purchases (docs/store/en-US.json) |
| M2 | SHIP | N/A | N/A — no monetization |
| M3 | HIT | N/A | N/A — no ads or purchases |
## 13. Technical quality and performance

| ID | Tier | Status | Evidence |
|---|---|---|---|
| T1 | SHIP | Unknown | Unknown — pending: device launch timing |
| T2 | SHIP | Unknown | Unknown — pending: profiler capture on a mid-range phone |
| T3 | SHIP | Unknown | Unknown — pending: 30-minute monkey test (headless suite runs without crashes) |
| T4 | SHIP | Unknown | Plays offline by design: no gameplay step needs a connection. Since 2026-12-19 the shared first-party telemetry sender queues usage events on the device and sends them later over HTTPS; play never waits on it. Airplane-mode device test not run. |
| T5 | SHIP | Pass | Pass — all 16 test files exit 0 with no SCRIPT ERROR, Parse Error or FAIL lines (last full run) |
| T6 | SHIP | Unknown | Unknown — pending: real iPhone and Android device check |
| T7 | HIT | Unknown | Unknown — pending: export build size |
## 14. Localization

| ID | Tier | Status | Evidence |
|---|---|---|---|
| Z1 | SHIP | N/A | N/A — English only; the spec asks for no i18n files (docs/store/en-US.json) |
| Z2 | SHIP | Pass | Pass — docs/store/en-US.json describes the rules as implemented; no level counts |
| Z3 | HIT | Unknown | Unknown — pending: native review of en-US copy (not started) |
| Z4 | HIT | Fail | Fail — UI strings live in code, not string tables; tile names use language-specific line breaks (scripts/tile_labels.gd) that would need redoing per language |
## 15. Store page and discoverability (ASO)

| ID | Tier | Status | Evidence |
|---|---|---|---|
| O1 | SHIP | Unknown | Unknown — pending: 60 px contact sheet of icon.png |
| O2 | SHIP | Unknown | Unknown — pending: store screenshot set (qa captures in docs/screenshots show real play) |
| O3 | SHIP | Pass | Pass — docs/store/en-US.json states the rules, no ads, no account, offline; checked against scripts/main.gd |
| O4 | HIT | Unknown | Unknown — pending: keyword demand not measured (keyword_status unmeasured) |
| O5 | HIT | Fail | Fail — no preview video |
| O6 | HIT | Unknown | Unknown — pending: no A/B test run |
## 16. Store policy and compliance

| ID | Tier | Status | Evidence |
|---|---|---|---|
| R1 | SHIP | Pass | Pass — grep of scripts/ and scenes/ finds no prototype, TODO, debug or test wording in player-facing strings |
| R2 | SHIP | Unknown | Unknown — pending: App Review notes not written (no submission planned) |
| R3 | SHIP | Unknown | Unknown — pending: owner portfolio review (Apple 4.3; see docs/ideas/merge-grid-variants-2026-11-29.md) |
| R4 | SHIP | Unknown — pending: owner to enter the telemetry answers in both consoles | Telemetry decision 2026-12-19: App Privacy "Data Not Linked to You: Usage Data (Product Interaction), Identifiers (Device ID); not used for tracking"; Play Data safety "App activity: App interactions; Device or other IDs" — collected, not shared, encrypted in transit; Android INTERNET permission on. Owner to enter both answers in the consoles. |
| R5 | SHIP | Unknown | Unknown — pending: owner age rating record |
| R6 | SHIP | Unknown | Unknown — pending: account owner declarations |
## 17. Analytics and experiment readiness

| ID | Tier | Status | Evidence |
|---|---|---|---|
| E1 | HIT | Pass | Pass — no game-specific event-funnel analytics in scripts/; store analytics not live yet.  |
| E2 | HIT | Pass | Pass — DESIGN.md Events lists proposed game-specific events; shared first-party MAU statistics are described in the telemetry note above. |
| E3 | HIT | Unknown | Unknown — pending: retention targets not in the decision log |
## 18. Playtest evidence

| ID | Tier | Status | Evidence |
|---|---|---|---|
| Q1 | SHIP | Unknown | Unknown — pending: internal play-through by someone other than the builder |
| Q2 | HIT | Unknown | Unknown — pending: needs adults 40+ (five unguided 15-minute sessions) |
| Q3 | HIT | N/A | N/A — no playtest issues yet |
## 19. Hit signals (measured after launch)

These are measured after launch. None is measured yet.

| ID | Tier | Status | Evidence |
|---|---|---|---|
| HS1 | HIT | Unknown | Unknown — pending: not measured (D1 retention) |
| HS2 | HIT | Unknown | Unknown — pending: not measured (D7 retention) |
| HS3 | HIT | Unknown | Unknown — pending: not measured (D30 retention) |
| HS4 | HIT | Unknown | Unknown — pending: not measured (D7 / D1 ratio) |
| HS5 | HIT | Unknown | Unknown — pending: not measured (Store rating) |
| HS6 | HIT | Unknown | Unknown — pending: not measured (Product page conversion) |
| HS7 | HIT | Unknown | Unknown — pending: not measured (Organic installs) |
| HS8 | HIT | Unknown | Unknown — pending: not measured (Crash-free sessions) |
| HS9 | HIT | Unknown | Unknown — pending: not measured (Level funnel) |

**Rule (from the checklist):** if D1 < 25% or D7 < 8% after 1,000 installs, stop adding content and fix the first session. Not applicable until launch data exists.

## Release gate summary

A game may be submitted only when:

1. Every **[SHIP]** row in §1–§16 and §18 Q1 is `Pass` with evidence linked. **Not met:** see Unknown and Fail SHIP rows.
2. The level count is ≥ 60 and `test_levels.gd` proves it. **N/A:** endless mode, no levels (L1).
3. All tests pass headless, and a real-device check is recorded (T5, T6). **T5 met; T6 pending.**
4. Retention targets are written in the decision log (E3). **Pending.**
5. The owner has authorized the submission. **Pending owner.**

A game is called a **hit** only when §19 targets are met on real data. Until then it is "ready", never "a hit".
