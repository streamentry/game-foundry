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
| Release checks (R1, Z2, T4, R4, T7, A3, O1) | `tools/store_catalog/qa_checks.py`: no developer wording, store copy states 60, no network code, Android INTERNET off, IPA ≈ 27–30 MB / AAB ≈ 53–55 MB; asset register and 60 px icon sheet | `docs/qa/asset-register.md`, `docs/qa/icon-contact-sheet-60px.png` |
| Measurement (E1, E3) | Store-only measurement plan with title thresholds, cohort, review dates; dry run shows the API key cannot read analytics | `docs/qa/launch-measurement-plan-2026-11-29.md` |
| Live listing vs binary (Z2, O3) | All 33 iOS listings (1.0.0, build 4) checked through the API: no listing promises 60 boards; the only counts (Kakuro Compass, Quiet Camp: 8) match build 4 | decision log 2026-11-29 |

## Disposition by check (catalog-wide)

| Status | IDs | Notes |
|---|---|---|
| **Pass · source and headless tests** | C2, G1, G2, G3, G4, G5, G8, L1, L2, L3, L10, D1, D2, D4, F2, F3, F4, F5, A3, U2, U3, U4, U6, U7, X2, X4, S1, P2, P3, P4, P5, M1, M2, T4, T5, T7, Z1, Z2, R1, R4, E1, E2, O1, O3 | F5 by code analysis: every glow is a single 0.39 s rise-and-fall per cell, the solve burst has no luminance flash. U6: every game is one screen; progress saves on every move. G3: uniqueness by solver in `test_rules`/`test_levels`; hints give a deduction order (a few boards fall back to "reveal one square" where no simple rule applies — noted per game). |
| **Pass in code · device check pending** | U1, U5, A2, X1, S2, S3, T3, P1 | Safe area, size sweep, colour cues, sounds and haptics exist and are tested headless; screenshots on a notched phone, grayscale captures, hearing and feeling them, and a 30-minute device run are still needed. P1: corrupted-save fallback is tested; kill-during-save and low storage need a device. |
| **Partly met** | C1, G7, A1, A6, L9, E3, L8 | C1: promise written, primary age band (50–64) unverified. A1: tokens and docs match; screenshot review not done. A6: solve celebration in all games; Nonogram's picture is the strongest reward. L9: 60 distinct names per game, no themed packs. E3: thresholds recorded; dry run blocked (API key lacks analytics access). L8: every game has a generator; a fresh 20-level run was not demonstrated. G7: every move is saved, so a journey board resumes exactly; a half-finished daily board is kept only until the app closes, and board times are unmeasured. |
| **Fail · design work remaining** | L5, L6, L7, G6 | Most games show every rule on board 1 (no introduce → test → combine), no game places a breather every 8–10 boards, and 60 boards give an estimated 1–8.4 h of play against the 10 h runway target (Loop Lantern closest at 8.4 h, Odd Bloom shortest at about 1 h). Needs reordered and additional boards per game — see each `DESIGN.md` § Level plan and § Content runway. |
| **Fail · release package** | R2, Z3, Z4 | R2: no physical-iPhone recording for Apple. Z3: 76 locales are machine drafts without native review. Z4: in-game text is English only (no string tables). |
| **Not done · needs people or devices** | H1, H2, H3, H4, H5, H6, H7, C3, C4, C5, D3, L4, F1, F6, A4, A5, U8, X3, X5, T1, T2, T6, Q1, Q2, Q3, O2, O4, O5, O6, R3, R5, R6 | Playtests with adults 40+, VoiceOver/TalkBack sessions, device timings and profiling, keyword and competitor evidence, store experiments, the Apple 4.3 portfolio review, and owner declarations. O2 passed for the build-4 screenshots; new screenshots are needed for 1.0.1. |
| **N/A** | M3 | No purchases. |

## Score

Counting each check once for the catalog: **44 pass**, 8 pass in code with a device check pending, 7 partly met, 7 fail, 32 not done (people, devices or owner), 1 N/A — 99 checks. The first audit had 6 passes on source (L1, F3, F4, D2, M2, T5 plus O2 on documentation). Every remaining open item needs a phone, a player, a native reviewer or the account owner, except L5, L6, L7 and G6, which need a level-design round (reordered and additional boards per game).

## Per game

All 33 games pass every headless test file (see `docs/qa/test-run-2026-11-29.md` for exit codes and summary lines). Per-game findings that remain open are recorded at the end of each `DESIGN.md`:

| Game | Estimated runway (h, unmeasured) | Breathers | Rules introduced alone |
|---|---|---|---|
| Akari Evening | 7.3 | no | no |
| Battleship Harbor | 4.0 | no | no |
| Bridge Isles | 3.4 | no | no |
| Cage Hearth | 4.9 | no | no |
| Futoshiki Terrace | 7.3 | partial (6, 14) | no |
| Good Eye | 2.0 | no | single rule |
| Hidato Walk | 4.8 | no | single rule |
| Hitori Grove | 5.7 | no | no |
| Kakuro Compass | 5.7 | no | no |
| Kropki Pairs | 5.0 | no | no |
| Kuromasu Windows | 5.7 | no | no |
| Loop Lantern | 8.4 | early only | no |
| Nonogram Canvas | 4.8 | no | single rule |
| Number Pyramid | 3.0 | no | single rule |
| Numberlink Paths | 5.9 | no | yes (one change per step) |
| Nurikabe Bay | 5.3 | no | no |
| Odd Bloom | 1.0 | no | yes (boards 1–6) |
| One Path | 3.3 | early only | yes (boards 1–8) |
| Pipe Garden | 6.4 | no | no |
| Quiet Camp | 5.6 | no | no |
| Quiet Shot | 3.0 | partial (9, 20) | yes |
| Renzoku Meadow | 5.0 | no | no |
| Ripple Rooms | 6.0 | no | no |
| Shikaku Garden | 6.0 | one block (9–13) | single rule |
| Skyline Steps | 6.0 | no | no |
| Sliding Tiles | 3.4 | no | single rule |
| Star Atlas | 6.4 | no | single rule |
| Takuzu Lab | 5.4 | no | no |
| Thermometer Studio | 4–6 | early only (7–10) | no |
| Vowel Garden | 5.2 | no | single rule |
| Word Ladder Lane | 2.5 | no | single rule |
| Word Search Shores | 3.5 | early run (7–20) | single rule |
| Word Square Studio | 3.3 | no | single rule |

## Next actions (owner)

1. **Device pass** on one small and one recent phone per platform: first play, VoiceOver/TalkBack, safe area screenshots, sound and haptics, 30-minute session, interrupt and resume. Record Apple's requested recording (R2) from that build.
2. **Five unguided sessions** with adults 40+ for Kakuro Compass and Good Eye (H1–H3, Q2), as the first audit recommends.
3. **Level design round** (L5, L6, L7, G6): reorder each game's boards to teach one rule at a time and add a breather every 8–10 boards, then extend the strongest titles toward 10 hours with the existing generators.
4. **Native review** of submitted locales (Z3) and an App Store Connect key with analytics access or a manual weekly export (E3).
