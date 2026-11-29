# Godot catalog QA audit · re-score · 2026-11-29 (r2)

Re-scores the 99-check [QA checklist](../game-qa-master-checklist.md) for all 33 Godot games on branch `feat/store-catalog-release` after the improvement pass that followed the first audit (`godot-catalog-audit-2026-11-29.md`, main checkout, snapshot `802144cc`). Evidence is source and headless tests unless a row says otherwise. **Release sign-off still needs the device, player and owner checks in the last table.**

## What changed since the first audit

| Area | Change | Evidence |
|---|---|---|
| Hints (G8) | Two-press hints in all 33 games: first press points at a wrong mark or the row/region/word to look at; second press fills one step through the normal, undoable move. Free, counted, shown as "Solved with N hints." | `tests/test_hints.gd` per game: every one of the 60 levels is solved by hints alone, one step per reveal; mistakes leave the board unchanged; scene nudge → reveal → undo |
| Daily board (P3) | "Today's board" in every game (Good Eye and Takuzu Lab keep their own daily modes) with a streak that forgives one missed day; the daily board never changes journey progress | `scripts/daily.gd`, `tests/test_daily_milestones.gd`, `tests/test_daily_flow.gd` per game |
| Milestones (P2, P4) | Badges at 10, 25, 50 and every board; a badge/next-goal line under each level heading | `scripts/milestones.gd`, `test_daily_flow.gd` |
| Larger text, High contrast (X4, U7) | Two new switches beside Reduce motion, Sound and Vibration in every game, saved on the device; High contrast reaches 7:1 | `scripts/display.gd`, `tests/test_contrast.gd` |
| Contrast (U4) | Measured on the real scene; fixed white-on-cream text on switches that are on (8 games) and Quiet Shot's amber header | `tests/test_contrast.gd` (4.5:1 normal, 3:1 large, 7:1 High contrast) |
| Touch targets, sizes (U3, U5) | Every switch ≥ 44 pt; layout overflow fixed in Battleship Harbor, Quiet Shot, Word Ladder Lane, Word Search Shores | `tests/test_ui_sweep.gd`: 44 pt buttons, 375×667 · 414×896 · 430×932 · iPad portrait/landscape · phone landscape, with and without Larger text |
| Robustness (F2, T3 part) | 3,000 random taps incl. double taps, then reload | `tests/test_ui_sweep.gd` |
| Text size (U2) | Remaining 12–15 px text raised; design docs updated | `tests/test_text_size.gd` |
| Undo (G4) | Exact-state undo checked 1,000× per game (Good Eye, Odd Bloom, Quiet Shot have no undo: opposite move / retry checked instead). Shikaku Garden's undo rewritten (could remove the wrong rectangle); Nurikabe Bay, Shikaku Garden, Thermometer Studio, Vowel Garden now also re-lock the next board on undo | `tests/test_undo_fuzz.gd` |
| No duplicates (L3) | Every game checks its 60 boards under rotations/reflections and label swaps (word games: word sets, phrases). Word Search Shores boards 44/53 shared a word set — generator fixed | `tests/test_level_symmetry.gd` / `test_levels.gd` |
| Word content (L10) | Reuse ≤ 3 boards per word enforced in Word Ladder Lane, Word Search Shores, Word Square Studio generators; Vowel Garden content words ≤ 3; blocklist scans | generators in `tools/levelgen/`, word-game tests |
| Colour never alone (A2, X1) | Shape or text added where a state was colour-only: framed givens (Battleship, Futoshiki, Number Pyramid, Skyline, Kropki "fixed"), cage/room edges (Cage Hearth, Ripple Rooms), chevron and dot shapes (Futoshiki, Kropki, Renzoku), A/B letters (Good Eye), lit dot (Akari), connected ring (Pipe Garden), branch marker (Numberlink), current/start dot shapes (One Path), "ok" counts (Quiet Camp), spoken cell states | per-game reports, `DESIGN.md` § States |
| Design docs (C1, G1, G6, L5–L7, L9, E2) | Promise, Core loop, Level plan, Content runway, Hints/daily/badges and Events sections in all 33 `DESIGN.md`; stale "no sound / no haptics / 13 px" lines corrected | `games/*/DESIGN.md` |
| Level round (L5, G6, L7, L6) | Every game rebuilt from its generator with 84–200 boards (4,474 in all). Ideas (rules, solving techniques a board requires, sizes, clue types) arrive one at a time, at most 12 boards apart, to within 12 boards of the end; board 1 uses the core only. Breathers at every ninth board (±1) stay easier than the four boards before and the one after, by solver effort. Word games keep the reuse cap of 3 and drop slang and loaded words | `scripts/level_plan.gd`, `tests/test_level_plan.gd`, `tests/test_breathers.gd` per game; schedules and runway in each `DESIGN.md`; generators in `tools/levelgen/` |
| Release checks (R1, Z2, T4, R4, T7, A3, O1) | `tools/store_catalog/qa_checks.py`: no developer wording, store copy states 60, no network code, Android INTERNET off, IPA ≈ 27–30 MB / AAB ≈ 53–55 MB; asset register and 60 px icon sheet | `docs/qa/asset-register.md`, `docs/qa/icon-contact-sheet-60px.png` |
| Measurement (E1, E3) | Store-only measurement plan with title thresholds, cohort, review dates; dry run shows the API key cannot read analytics | `docs/qa/launch-measurement-plan-2026-11-29.md` |
| Live listing vs binary (Z2, O3) | All 33 iOS listings (1.0.0, build 4) checked through the API: no listing promises 60 boards; the only counts (Kakuro Compass, Quiet Camp: 8) match build 4 | decision log 2026-11-29 |

## Disposition by check (catalog-wide)

| Status | IDs | Notes |
|---|---|---|
| **Pass · source and headless tests** | C1, E3, L8, C2, G1, G2, G3, G4, G5, G6, G8, L1, L2, L3, L5, L9, L10, D1, D2, D4, F2, F3, F4, F5, L6, A3, U2, U3, U4, U6, U7, X2, X4, S1, P2, P3, P4, P5, M1, M2, T4, T5, T7, Z1, Z2, R1, R4, E1, E2, O1, O3 | F5 by code analysis: every glow is a single 0.39 s rise-and-fall per cell, the solve burst has no luminance flash. U6: every game is one screen; progress saves on every move. G3: uniqueness by solver in `test_rules`/`test_levels`; hints give a deduction order (a few boards fall back to "reveal one square" where no simple rule applies — noted per game). C1: every `DESIGN.md` § Promise states what the player gets and the band to test first (adults 40+, primary band 50–64); whether that band fits is a playtest question (H1–H3). E3: numeric D1/D7/D30 keep and hit thresholds per title are recorded in the decision log (2026-11-30) before any data exists; the weekly dry run waits for an analytics-enabled key. L8: every generator's `--fresh SEED` mode makes new boards from a new seed through all of its checks and rejects shipped duplicates; each fresh board gets a hand-written name from a reserve list (60–77 per game), Vowel Garden draws from 45 authored phrases and Nonogram Canvas from 32 hand-drawn pictures; 33/33 make 24 verified boards, more than a month's 20 (`docs/qa/fresh-levels-2026-11-30.md`). A person should still read each batch before it ships. L9: every game groups its boards into themed chapters of 10 (`scripts/chapters.gd`), shown under the heading on journey boards with "Chapter complete" on the tenth solve; names are distinct and follow the game's world in order (`tests/test_chapters.gd`). L5/G6: every game's `scripts/level_plan.gd` derives idea tags from the board data, and `tests/test_level_plan.gd` checks board 1 has the fewest, each board adds at most one new idea, gaps ≤ 12 boards, and the last idea lands within 12 boards of the end. |
| **Pass in code · device check pending** | U1, U5, A2, X1, S2, S3, T3, P1, G7, A1, A6, Z4 | Safe area, size sweep, colour cues, sounds and haptics exist and are tested headless; screenshots on a notched phone, grayscale captures, hearing and feeling them, and a 30-minute device run are still needed. P1: corrupted-save fallback is tested; kill-during-save and low storage need a device. G7: journey boards and a half-finished today's board both resume exactly after the app is closed (`tests/test_daily_resume.gd` in every game frees and reloads the real scene); board times (1–5 minutes) still need players. A1: every colour literal in each game's scripts is a DESIGN.md token and every game sets a system sans project font (`tools/store_catalog/a1_scan.py`: 33/33 clean; dead code copied from other games removed from 12 `main.gd` files); a screenshot review against the tokens is still owed. A6: every game plays a solve burst over its board (Renzoku Meadow added) plus its own reveal; a screen recording is still owed. Z4: every game keeps its UI text in `i18n/strings.csv` (74–113 keys), formatted strings go through `tr()`, colour and effect decisions no longer read English text, and `tests/test_pseudo_locale.gd` loads the real scene with every string 30% longer, normal and with Larger text, and checks nothing is untranslated, past the edge or under 44 pt (`tools/store_catalog/z4_scan.py`: 33/33, 0 missing); a pseudo-locale screenshot on a device is still owed. |
| **Partly met** | L7 | L7: 25 of 33 journeys reach about 10 hours at the per-board estimates (unmeasured); 8 fall short — Hitori Grove 9.5 h, Sliding Tiles 9.1 h, Numberlink Paths 9.1 h, Vowel Garden 9.9 h, Word Search Shores 9.7 h, Word Ladder Lane 8.3 h, Good Eye 6.7 h and Odd Bloom 3.3 h (both plus an endless Practice mode). G7: every move is saved, so a journey board resumes exactly; a half-finished daily board is kept only until the app closes, and board times are unmeasured. |
| **Fail · release package** | R2, Z3 | R2: no physical-iPhone recording for Apple. Z3: 76 store locales are machine drafts without native review (the in-game string tables are English only until translations are reviewed). |
| **Not done · needs people or devices** | H1, H2, H3, H4, H5, H6, H7, C3, C4, C5, D3, L4, F1, F6, A4, A5, U8, X3, X5, T1, T2, T6, Q1, Q2, Q3, O2, O4, O5, O6, R3, R5, R6 | Playtests with adults 40+, VoiceOver/TalkBack sessions, device timings and profiling, keyword and competitor evidence, store experiments, the Apple 4.3 portfolio review, and owner declarations. O2 passed for the build-4 screenshots; new screenshots are needed for 1.0.1. |
| **N/A** | M3 | No purchases. |

## Score

Counting each check once for the catalog: **51 pass**, 12 pass in code with a device check pending, 1 partly met, 2 fail, 32 not done (people, devices or owner), 1 N/A — 99 checks. Since the level round: themed chapters (L9), the daily board kept across restarts (G7), fresh-board generators with hand-made reserve content (L8), in-game string tables with a 30%-longer pseudo-locale test (Z4), every colour a design token and a system font (A1), a solve burst in every game (A6), and retention targets in the decision log (E3). Full run: 33/33 games, 728/728 test files (`docs/qa/test-run-2026-11-30.md`). Every remaining open item needs a phone, a player, a native reviewer or the account owner: L7 needs measured solve times, R2 an iPhone recording, Z3 native translation review, and the 12 "pass in code" checks a device or screenshot pass.

## Per game

All 33 games pass every headless test file (see `docs/qa/test-run-2026-11-29.md` for exit codes and summary lines). Per-game findings that remain open are recorded at the end of each `DESIGN.md`:

| Game | Boards | Ideas (L5, G6) | Estimated runway (h, unmeasured) | Breathers (L6) |
|---|---|---|---|---|
| Akari Evening | 100 | 14 | 11.3 | yes |
| Battleship Harbor | 150 | 13 | 10.0 | yes |
| Bridge Isles | 180 | 16 | 10.2 | yes |
| Cage Hearth | 130 | 12 | 10.2 | yes |
| Futoshiki Terrace | 100 | 10 | 10.3 | yes |
| Good Eye | 200 | 18 | 6.7 + Practice | yes |
| Hidato Walk | 130 | 14 | 10.1 | yes |
| Hitori Grove | 84 | 7 | 9.5 | yes |
| Kakuro Compass | 120 | 13 | 10.4 | yes |
| Kropki Pairs | 120 | 12 | 10.0 | yes |
| Kuromasu Windows | 110 | 11 | 10.9 | yes |
| Loop Lantern | 100 | 15 | 10.3 | yes |
| Nonogram Canvas | 130 | 13 | 10.0 | yes |
| Number Pyramid | 200 | 20 | 10.0 | yes |
| Numberlink Paths | 110 | 12 | 9.1 | yes |
| Nurikabe Bay | 100 | 9 | 10.1 | yes |
| Odd Bloom | 200 | 20 | 3.3 + Practice | yes |
| One Path | 190 | 20 | 10.6 | yes |
| Pipe Garden | 100 | 9 | 12.8 | yes |
| Quiet Camp | 110 | 10 | 11.7 | yes |
| Quiet Shot | 200 | 19 | 10.0 | yes |
| Renzoku Meadow | 120 | 12 | 10.0 | yes |
| Ripple Rooms | 100 | 9 | 10.0 | yes |
| Shikaku Garden | 100 | 10 | 10.5 | yes |
| Skyline Steps | 100 | 9 | 10.0 | yes |
| Sliding Tiles | 180 | 16 | 9.1 | yes |
| Star Atlas | 100 | 12 | 10.1 | yes |
| Takuzu Lab | 120 | 10 | 11.4 | yes |
| Thermometer Studio | 100 | 11 | 10.0 | yes |
| Vowel Garden | 120 | 12 | 9.9 | yes |
| Word Ladder Lane | 200 | 16 | 8.3 | yes |
| Word Search Shores | 180 | 17 | 9.7 | yes |
| Word Square Studio | 190 | 10 | 10.0 | yes |

## Next actions (owner)

1. **Device pass** on one small and one recent phone per platform: first play, VoiceOver/TalkBack, safe area screenshots, sound and haptics, 30-minute session, interrupt and resume. Record Apple's requested recording (R2) from that build.
2. **Five unguided sessions** with adults 40+ for Kakuro Compass and Good Eye (H1–H3, Q2), as the first audit recommends.
3. **Runway** (L7): time real first solves with players; the per-board minute estimates drive every runway figure. If they hold, add boards to the eight shorter journeys (largest gaps: Odd Bloom, Good Eye, Word Ladder Lane).
4. **Native review** of submitted locales (Z3) and an App Store Connect key with analytics access or a manual weekly export (E3).
