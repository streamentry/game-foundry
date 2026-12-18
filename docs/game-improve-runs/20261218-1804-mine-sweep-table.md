# Game improve run 20261218-1804: Minesweeper Table (mine-sweep-table)

Chosen because it was one of six Godot games never improved, and first alphabetically. Store state at the start: iOS 1.0.1 (build 2) **WAITING_FOR_REVIEW**, 1.0.0 live; Play app created today, 1.0.1 (code 2) on production as `completed` (first review, Changes in review). Before the cycle, open PR #451 (catalog audit and review-eligibility harness) had a decision-log conflict; it was resolved by keeping both entries, its 6 checks passed and it was merged.

Skills used: `gamedev:puzzle`, `gamedev:game-feel`, `gamedev:game-ui-ux`, `gamedev:godot-ui-control`, `gamedev:godot-gdscript-headless-testing`. Proposal: `games/mine-sweep-table/docs/improvements/ideas-20261218-1804.md`. Implementation by Haiku agents (four feature agents, one i18n wiring agent, five translators). Opus reviewed every diff, reran every gate and made the fixes listed below.

## The five ideas (all shipped)
1. **Guess-free audit and undo stress.** `test_board_audit`: 900 boards (300 seeds × 3 levels, seeded first dig). Every board was generated guess-free, and hints alone cleared all of them (16,994 hints). No hint opened a mine; every "why" has at most 25 words, no "!" and no condescending words. `test_undo_stress`: 6,000 random actions (tap, hold, flag mode, hint, undo) over 101 boards, with 1,095 undos (93 after a loss) each restoring the exact prior state. There were 60 save/reload round trips, and the undo cap held. No game bug was found.
2. **What the numbers said after a mine.** New pure `rules.loss_reason(before, dug)`, using the same deduction as the hint. A proved mine names its number and gets the hint's dashed outline: "This 1 had only one hidden square left. It was a mine." If the numbers had not decided it, the board lights one square they had proved safe. The end sheet and the "?" sheet's "Why?" carry the sentence. Undo, retry and a new board clear it, and a reloaded lost board derives it again. Save format unchanged. `test_loss_reason`: 1,528 checks (pure cases, 300-board fuzz, scene).
3. **Journey: milestones and a forgiving daily line.** The shared templates `daily.gd`, `milestones.gd` and `safe_file.gd` are copied byte-identical. Badges come at 10, 25, 50, 100, 150 and 200 distinct boards. The menu's Journey section shows boards cleared, the badges, the next goal and the daily line. The end sheet names a new badge. A daily board counts for the date it was dealt, even across midnight. Old saves are credited once and silently from `cleared` (capped at 200 legacy keys). Tests: `test_journey` (21), `test_daily_milestones` (87).
4. **The field blooms.** On a won board every mine becomes a drawn paper flower: five persimmon petals with an ink outline and centre, flat on the dug face so it reads in grayscale. The flowers ripple from the last opened square, 30 ms a step, capped at 0.6 s, and scale to exactly 1.0. With Reduce motion they appear at once. Accessibility name: "Row r, column c, mine, cleared". `test_bloom`: 17 checks.
5. **76 languages in game.** `scripts/i18n.gd`, `tools/i18n_build.py` and `tools/make_cjk_fonts.py` are adapted from Killer Sudoku and Hearts Table. 151 keys; count-dependent English became whole sentences (no glued plurals; `flag_words` removed). The menu has a Language row and picker; the choice is saved as an optional `lang` key, and old saves load. Fonts are Lato subset (Cyrillic/Greek/Vietnamese) and Noto Sans SC/TC subsets (OFL). The 75 translations are machine drafts, **native review pending**; 44 shared strings reuse Killer Sudoku's wording. The store listing in 74 locales was updated to the new description, promo and What's New; be and ml have no store file.

## Fixes made in review
- **Fallback fonts raised every line in English.** Attaching the CJK system font to Figtree and Literata grew line heights by about 4 px (`Font.get_height()` takes the tallest fallback). The Advanced 8 × 10 board at 375 × 667 dropped to 43 px squares (`test_board_fit` 4 failures). Now the chain is Lato alone when the current language needs nothing more. The language list gets the full chain while open. The digit font has no fallbacks.
- **The toolbar wrapped to two rows** in German, Russian and others (120 px tall) because long labels widened the keys. Now there are four equal keys in one `HBoxContainer`, labels shrink toward 16 px (ported from Killer Sudoku's tool key), and the minimum key is 64 × 52 (about 83 × 52 at 375).
- **Status lines wrapped** in French, Finnish, Russian and others. They now shrink toward 16 px before wrapping. Page gap 6 → 5 px, bottom margin 8 → 6 px. The Japanese and Greek first-tap lines were shortened.
- `board_label()` now uses the date the daily board was dealt. Legacy milestone credit is capped at the last badge step (one write per key).
- `qa_mode` accepts `mode@locale` for captures.

Result of a per-locale sweep (Advanced board, 375 × 667, fresh): 70 of 76 languages keep 44 px squares with no scrolling. Six do not: Armenian, Khmer, Malayalam, Burmese, Punjabi and Tamil (taller macOS system fonts, plus 2-line status in ml, my and ta). They get 43 px squares and a small scroll. This is recorded in DESIGN.md Known limits and was not checked on a device.

## Tests (from `games/mine-sweep-table`, Godot 4.7.2 headless, sandbox off because user:// must be writable)
`$G --headless --import` (rc=0), then each `tests/test_*.gd` with a 1,500 s timeout; logs in `/Volumes/SSD/game-foundry-builds/logs-msw/final2-*.log`.

| Test | Result |
| --- | --- |
| test_bloom | 17 checks, 0 failures |
| test_board_audit | 54,582 checks, 0 failures |
| test_board_fit | 54 checks, 0 failures |
| test_contrast | 36 checks, 0 failures |
| test_daily_milestones | 87 checks, 0 failures |
| test_help_sheet | 24 checks, 0 failures |
| test_hold_flag | 21 checks, 0 failures |
| test_journey | 21 checks, 0 failures |
| test_locales | 361,706 checks, 0 failures, 76 locales |
| test_loss_reason | 1,528 checks, 0 failures |
| test_rules | 66 checks, 0 failures |
| test_safe_area | 7 checks, 0 failures |
| test_scene | 42 checks, 0 failures |
| test_text_budget | 31 checks, 0 failures |
| test_text_size | 3 checks, 0 failures |
| test_ui_sweep | 28 checks, 0 failures, 3,000 taps |
| test_undo_stress | 16,833 checks, 0 failures |

Every file rc=0 with no SCRIPT ERROR, Parse Error or FAIL lines. Baseline before the run: 10/10 suites green. `test_rules` went from 67 to 66 checks: the `flag_words` assertion was removed with the function, and the flag-hint loop now also requires the sentence's second half. `python3 tools/i18n_build.py`: 75 languages, 0 problems. `python3 tools/store_catalog/check_i18n.py`: 4,254 files, 0 problems.

Captures reviewed one by one (414 × 896): swept (blooms), win, lose (reason line and dashed anchor), mid@ja, mid@ru, menu@de, lose@fr.

## Checklist rows moved (evidence above)
- G3, L2, L8, G8: test_board_audit (900 boards guess-free, hints alone clear them).
- G4, F2, P1: test_undo_stress.
- G8, D4, H5: loss reason (test_loss_reason, captures).
- P2, P3, P4, P5: Journey section, badges, forgiving daily line (test_journey, test_daily_milestones).
- A6, F4, F6, A2: blooms (test_bloom, swept capture).
- Z-series and U5: 76 in-game locales with the locale gate. Store copy is in 74 locales; native review (Z3) is still open.

## Competitor comparison (founder criterion)
No new competitor capture this run. Evidence on file (`docs/research/aso-daily/20261218.md`, same day): leaders' 1–3★ reviews complain about ads (89 of 213), forced guesses (11) and flag mis-taps (8). This build:
- answers the forced-guess complaint with a 900-board guess-free audit;
- explains a loss, which no comparison in that record does (untested claim; no player data);
- has no ads.

We still lag or are unknown on board variety (three sizes, no custom size), first-30-second timing on a device, and player-observed readability. Those are not measured, so no "better" claim is made.

## Art and image generation log
- Play feature graphic and lockup: the cream-on-cream backdrop read poorly at thumbnail size. `tools/brand/brands.json` now gives this brand an ink backdrop (#2A3B52 to #1E2A38) with paper type and a persimmon rule; `brand_kit.py` regenerated `store/assets/mine-sweep-table/v1/play-feature-1024x500.png` and `lockup-1600x600.png`. The icon is unchanged: 1.0.0 is live, and a live app's icon changes only by owner decision.
- Codex image generation: not run. No new concept was needed, and the last attempt on 2026-12-18 reported no credits.

## Not verified
- Real devices, VoiceOver/TalkBack, players aged 40+ (age fit not validated).
- Native review of all 75 translations. Least confident: lo, rm, or, kn, eu, ta, my, am, te, pa, hy, ka, ky, gu, ml. Shared badge lines say "puzzle" where this game says "board" (ru, hy, gu, ka). The daily label's date order is month-day in every language (German shows "Dez. 18").
- Rendering of Indic, Khmer, Lao, Burmese and Arabic scripts on iOS/Android (macOS fonts only).
- Notification nudges (`test_nudge_rules`): not built; there is no audited local-notification plugin.

## Next suggested idea
Per-language date formats (a whole-label key per locale), grammatical-case-safe badge lines, and a check of competitors' reviews for board-size requests before considering a custom size.

## Store (1.0.2, iOS build 3 / Android code 3, built from main 93f2c3ba after PR #462 merged with 36/36 checks green)
- **Builds:** the signed IPA shows `com.streamentry.minesweeptable` 1.0.2 (3). The AAB manifest has no INTERNET or AD_ID permission (same permission strings as the shipped catalog games).
- **Store art:** six new screenshots were captured from this build with `tools/brand/store_shots.py` on the new ink backdrop and reviewed one by one: no forced guess; the loss reason; the blooming field; hold to flag; the Journey menu; the Japanese play screen ("Menus and hints in 76 languages"). The Play feature graphic is the regenerated ink version. The icon is unchanged.
- **iOS:** build 3 was uploaded with altool (UPLOAD SUCCEEDED). It was **not submitted**: 1.0.1 (build 2) is still WAITING_FOR_REVIEW, and the runbook says not to swap or withdraw a build in review without the owner. Next step: when 1.0.1 is approved, open 1.0.2, push the 49-locale text and six screenshots, and submit build 3.
- **Play:** the first release was still in review. The API commit for 1.0.2 (code 3) was accepted this time. It sends the AAB, en-US listing, feature graphic and six screenshots, then `i18n_store.py play` pushes 85 locales with 0 failures. Publishing overview shows **Changes in review** with Production 1.0.2 (managed publishing off). The declarations answered for 1.0.1 still hold: no data, no ads, no accounts, IARC 3+. Not approved and not live.
