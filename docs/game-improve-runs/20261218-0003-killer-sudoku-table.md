# Game improve run 20261218-0003: Killer Sudoku Table

Chosen because it was one of seven Godot games never improved, and first alphabetically. Store state at the start: iOS 1.0.0 live (READY_FOR_SALE), Play app not created (weekly new-app limit on 2026-12-13).

Skills used: `gamedev:puzzle`, `gamedev:game-ui-ux`, `gamedev:godot-ui-control`, `gamedev:game-feel`, `gamedev:godot-gdscript-headless-testing`. Proposal: `games/killer-sudoku-table/docs/improvements/ideas-20261218-0003.md`. Implementation by Haiku agents. Opus reviewed every diff, reran the gates and made the fixes listed below.

## The five ideas
1. **Sixty verified boards (shipped).** The journey grows from 36 to 60 baked boards. Boards 37–60 are exactly the boards the runtime already dealt from seed 9000+n, so old saves stay valid. `dev/bake_extra.gd` appends them without rewriting boards 1–36 (byte-identical). New `tests/test_levels.gd`: 60 boards; each valid, uniquely solvable (solver), finished by logic alone, equal to the runtime deal; no duplicate cage layout under the 8 symmetries; no duplicate solution grid under the symmetries plus digit relabelling. `test_rules` still checks hardness order inside the three tiers (boards 1–36); boards 37+ alternate Medium/Hard, as before.
2. **Cage sums (shipped).** Select a square in a cage of 2+ squares and the status line shows the digit sets that still fit, filtered by digits already in the cage: "17 = 8+9", "15 = 1+5+9, 1+6+8, 2+4+9 +5 more". There is a menu switch (on by default), a help-key line and `tests/test_combos.gd` (brute force over every size and total). The first draft wrote "17 in 2: …"; the translations of that phrase were ambiguous ("17 of 2"), so the line became wordless.
3. **Today's board and milestones (shipped).** One Medium board per local date, generated from the date (polynomial hash, not `String.hash`), solver-checked and kept apart from the journey (`daily_board.gd`). The Boards sheet has a "Today's board" button, the template's gentle streak line, badges and the next goal, and a fourth "More boards" section for 37–60. Badges at 10/25/50 and for all 60 journey boards; boards solved before the update are credited silently. Shared templates `daily.gd`, `daily_board.gd`, `milestones.gd` and `safe_file.gd` were copied unchanged. Tests: `test_daily_board`, `test_daily_milestones` (templates) and the new `test_daily_play`.
4. **76 languages in game and store (shipped, machine drafts).** `scripts/i18n.gd`, `tools/i18n_build.py` and `tools/make_cjk_fonts.py` are adapted from Hearts Table. 121 strings in 76 locales, with a Language row in the menu and bundled Noto Sans SC/TC subsets (OFL). Store listing: `docs/store/i18n/` has the English master plus 75 locales. All translations are "native review pending". `tests/test_locales.gd`: 318,293 checks over 76 locales.
5. **Undo stress and hint audit (shipped).** `test_undo_stress`: 1,000 seeded actions on each of boards 1, 13, 25, 37 and 60, checking the undo cap, double taps and save/resume. `test_hint_audit`: all 60 boards solved by hints alone (4,860 hints), every hint the solution digit, at most 25 words, no "!" or condescending words. DESIGN.md has an events table (E2).

## Fixes made in review
- **Real bug found by the undo stress test:** pencil notes on a board with no placed numbers were dropped on save (`persist()` kept only boards with numbers). Fixed.
- Daily board: the date is fixed when the board opens, so play across midnight cannot save yesterday's numbers as today's board. Leaving the daily board restores the journey board's undo history, which was lost before.
- Milestones count journey boards 1–60 only (the daily is excluded), so "Every Board" matches "Solved X of 60".
- Locale layout: the first full locale run had 535 overflow failures, all at 414×896 or with Larger text (Cyrillic, Greek, Georgian, Mongolian and others). Tool labels now shrink to fit their key, never below 16 px (`tool_button.gd`), and sheet and primary buttons wrap long words. The header Menu button does not wrap (Japanese wrapped it onto two lines, so that change was reverted). Translators had renamed "Menu" to dodge the build's same-as-English check; Menu, Notes and OK are now allowed.
- `qa_mode` accepts `mode@locale` for captures.

## Tests (run from `games/killer-sudoku-table`, Godot 4.7.2 headless, sandbox off because user:// must be writable)
`$G --headless --import`, then each `tests/test_*.gd` with a 1,200 s timeout; logs in `/Volumes/SSD/game-foundry-builds/logs/`:

| Test | Result |
| --- | --- |
| test_combos | 19 checks, 0 failures |
| test_contrast | 3 checks, 0 failures |
| test_daily_board | 10 checks, 0 failures |
| test_daily_milestones | 87 checks, 0 failures |
| test_daily_play | 47 checks, 0 failures |
| test_fit | 28 checks, 0 failures |
| test_help_sheet | 23 checks, 0 failures |
| test_hint_audit | 70 checks, 0 failures |
| test_levels | 9 checks, 0 failures |
| test_locales | 318,293 checks, 0 failures, 76 locales |
| test_rules | 934 checks, 0 failures |
| test_safe_area | 7 checks, 0 failures |
| test_scene | 47 checks, 0 failures |
| test_text_budget | 14 checks, 0 failures |
| test_text_size | 3 checks, 0 failures, 21 controls |
| test_ui_sweep | 28 checks, 0 failures, 3,000 taps |
| test_undo_stress | 95 checks, 0 failures |

Every file rc=0 with no SCRIPT ERROR, Parse Error or FAIL lines. `python3 tools/i18n_build.py`: 75 languages, 0 problems. `python3 tools/store_catalog/check_i18n.py`: 0 problems.

Captures reviewed one by one: mid, journey and win (en, 414×896); mid@ru, menu@ru (414×896); help@ja and win@ru (375×667).

## Checklist rows moved (evidence above)
- L1 (60 verified boards), L2, L3 (symmetry duplicates), L7 runway: test_levels.
- G3, G8, D4, U8: test_hint_audit and test_combos.
- G4, F2, P1: test_undo_stress, and the notes-save bug fixed.
- P2, P3, P4, P5: Today's board, milestones, Boards sheet; no streak loss or guilt copy.
- Z-series: 76 in-game locales with a layout and glyph gate; 76 store locales (machine drafts, so native review is still open).
- E2: events table in DESIGN.md.

## Art and image generation log
- `tools/brand/icon_prompts.json` now has a `killer-sudoku-table@v2` prompt (graph-paper corner, violet dashed cage, highlighter).
- `gen_icons.sh v2`: **failed**. Codex replied "Your workspace is out of credits". No concept image was produced, and the existing `concepts/icon-v1.png` is the current placeholder. Retry v2 when credits return. The icon is unchanged: 1.0.0 is live, and a live app's icon changes only by owner decision.

## Not verified
- Real devices, VoiceOver/TalkBack, players aged 40+ (age fit not validated).
- Native review of any translation. Agents flagged low confidence for am, be, gu, hy, ka, km, lo, my, or, si, te, ml, zu, ur, mn and others. Row/column/box names enter hint sentences without grammatical case (bg, cs, et, fi, it, lt, ru, sv and others).
- Rendering of Indic, Khmer, Lao, Burmese and Arabic scripts on a device: macOS fonts only, and only Chinese is bundled.
- Cage sums usefulness and whether it makes boards too easy: no player evidence.
- Notification nudges (`test_nudge_rules`) are not built: there is no audited local-notification plugin.
- Competitor benchmark of the first 30 seconds: not run this cycle.

## Next suggested idea
A "Why?" for cage sums (which placed digit removed a set), grammatical-case-safe hint sentences (one key per unit type), and native review of de, fr, es, ja and pt_BR.

## Store (1.0.1, iOS build 2 / Android code 2, built from main d5208142 after PR 456 merged with 36/36 checks green)
- **Builds:** the signed IPA shows `com.streamentry.killersudokutable` 1.0.1 (2). The AAB manifest has no INTERNET or AD_ID permission.
- **Store graphics:** the old Play feature graphic's title was cream on a cream background and could barely be read. This brand's backdrop is now the game's deep violet (#2F2680 to #1F1A5C), with cream type and a highlighter-yellow accent (`tools/brand/brands.json`); the feature graphic and lockup were regenerated. Six screenshots were captured from the real build with `tools/brand/store_shots.py` and reviewed one by one: launch, cage sums, hint, journey (60 boards plus Today's board), help and win. The icon is unchanged: the app is live, and Codex image generation was out of credits.
- **iOS:** build 2 was uploaded with altool and version 1.0.1 created. Pushed through the API: en-US text (name, subtitle, Puzzle category), 49 more locales with What's New, and six 6.9" screenshots. Submitted: **WAITING_FOR_REVIEW** (submission 80efc3de, 2026-12-18). 1.0.0 stays live (READY_FOR_SALE). Not approved.
- **Play:** the app was created in Play Console (app ID 4976142301312695605); the create form's two declarations were ticked under the 2026-12-10 owner authorization. AAB code 2 went to production through the API with the en-US listing, icon, feature graphic, 6 screenshots and 86 listing locales, all with 0 failures. Console declarations, answered truthfully for the binary:
  - Privacy policy https://runlumi.app/games/privacy/
  - Ads: no
  - Sign in: no restricted access
  - Advertising ID: no
  - Government: no
  - Financial features: none
  - Health: none
  - Trader: yes, ToS https://cjs.vn/terms/
  - Target audience: 18 and over
  - Data safety: no data collected or shared
  - IARC: category Game, contact hi@mosselora.com, all 14 answers "No". Result: ESRB Everyone, PEGI 3, USK all ages, IARC 3+.
  - Category Puzzle; 178 countries.
  
  The release review shows two warnings only (no deobfuscation file, no native debug symbols). 99 changes were sent: Publishing overview shows **Changes in review** (quick checks first). Not approved and not live.
