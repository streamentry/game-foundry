# Game improve run 20261213-0626: Word Search Shores

Game: `games/word-search-shores` (never improved before; first alphabetically among the three never-improved games). Ideas: [ideas-20261213-0626.md](../../games/word-search-shores/docs/improvements/ideas-20261213-0626.md) (proposal, not player-validated). Skills: `gamedev:puzzle`, `gamedev:game-ui-ux`, `gamedev:godot-ui-control`, `gamedev:game-feel`, `gamedev:godot-gdscript-headless-testing` (named for reference). The play-first rule in `AGENTS.md` (founder, 2026-12-13) drove ideas 1 and 2.

## Ideas

| # | Idea | Result | Checklist rows |
|---|---|---|---|
| 1 | "?" help sheet: three drawn steps, a key for every board mark, "Why?" for the last hint (`Hints.why()`), focus returns on close | Shipped | U7, G8, H2, X1; AGENTS `test_help_sheet` gate |
| 2 | Text budget: kicker, tagline, rule paragraph and footer removed; header is the name plus "?"; board label "Shore n · name" | Shipped | U5, U8, H1; AGENTS text budget |
| 3 | First-board coach (three steps that advance on real taps, saved as `coach_done`) replacing the static help line | Shipped. The lead changed step 3 from "Found! Two more to go." to "Found! Keep going.", because a hint could already have revealed a word | H1, H2, H3 |
| 4 | "Shore cleared" seal on a solved board (320 ms back-ease rotate/scale, at rest with Reduce motion, taps pass through) | Shipped. The lead made the disc opaque because letters showed through at 92% | A6, H5, X1, F3, F4 |
| 5 | Store capture modes (`qa_mode`: mid, hint, help, solved, daily), five framed screenshots, new icon, refreshed listing in 77 locales | Shipped | A4, C4 evidence |

Also fixed during review (pre-existing): a solved board no longer shows "Found X. Choose another word." under "All three original words discovered."

**Text budget** (instruction words on the play screen, help sheet closed): board 1 went from 49 to 5, and board 5 from 42 to 0. The chapter/badge meta line (14 words) identifies the board and is counted separately. The play screen has one "?" button of 48 × 48.

**Icon:** v2 was generated with Codex image_gen (prompt key `word-search-shores` in `tools/brand/icon_prompts.json`; log in `store/assets/word-search-shores/concepts/LOG.md`) and accepted by the lead. It replaces v1, whose highlighted capsule spelled "SEAW", which is not a word. Brand kit: `tools/brand/brands.json` (Source Serif 4 + Atkinson Hyperlegible, a pairing no other title uses).

## Files

`games/word-search-shores/`: `scripts/main.gd`, `scripts/hints.gd`, new `scripts/help_sheet.gd`, `scripts/coach.gd`, `scripts/shore_stamp.gd`, `i18n/strings.csv`, `DESIGN.md`, `export_presets.cfg` (1.0.2, build 9), `icon.png`, `icon_bg.png`, `docs/store/en-US.json`, `docs/store/STORE.md`, `docs/store/i18n/*.json` (76), new tests `test_help_sheet`, `test_text_budget`, `test_coach`, `test_shore_stamp`, `test_qa_mode`; `test_hints` extended. Repo: `tools/brand/brands.json`, `tools/brand/shots.json`, `tools/brand/icon_prompts.json`, `store/assets/word-search-shores/`. Shared helpers were not edited.

## Tests (2026-12-13, Godot 4.7.2 headless, from `games/word-search-shores/`)

`$G --headless --import`, then every `tests/test_*.gd`: **30 files, all rc=0, no SCRIPT ERROR / Parse Error / FAIL lines.** New: help sheet 22 checks, text budget 5, coach 34, shore stamp 16, QA mode 11. Also: hints 565, pseudo locale 117 (104 keys), UI sweep 3000 taps, undo fuzz, levels 2522. `python3 tools/store_catalog/check_i18n.py`: checked 3572 files, 0 problems.

Captures reviewed by the lead at 430 × 932 (mid, hint, help, solved, daily). Two defects were found and fixed: the header was clipped by the capture scroll, and the stamp disc let letters show through.

## Not verified

Physical iOS/Android devices, the simulator, 375 × 667 and 320 px captures of the help sheet and stamp, VoiceOver/TalkBack, landscape, and players aged 40+ (age fit not validated). The 76 translations are machine drafts with native review pending; the game UI and puzzles stay English. No store review.

## Next suggested idea

Undo after the completing move still leaves the next board unlocked and the badge counted (known gap in DESIGN.md). Decide and test the rule: keep the credit and say so, or relock with a save-safe migration. Also capture the help sheet at 375 × 667 with Larger text on.

## Store (2026-12-13)

See the "Store" section appended after the release steps.
