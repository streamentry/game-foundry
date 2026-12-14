# Game improve run: chess-puzzles-table (2026-12-15 00:03)

First improvement run for this game (never improved before). Ideas: `games/chess-puzzles-table/docs/improvements/ideas-20261215-0003.md` (proposal, not player-validated).

| # | Idea | Result |
| --- | --- | --- |
| 1 | Today's puzzle (date-picked, forgiving day count) | Shipped: "Today · goal" row in Puzzles sheet, `daily.gd` |
| 2 | Milestones (10/25/50/all) and group medals | Shipped: `milestones.gd`, drawn medal with "N of 10 solved" text |
| 3 | Proof tests: undo stress, hints for all 60, no mirror/colour duplicates | Shipped: 3 new test files |
| 4 | "Why it works" after a solve | Shipped: solved status adds the one-sentence idea; budget test allows 24 words only when solved |
| 5 | Level plan and local-event list in DESIGN.md | Shipped (docs) |

Files: scripts/main.gd, sheets.gd, daily.gd, milestones.gd, safe_file.gd (template copies); tests/test_daily_milestones, test_undo_stress, test_hints_all, test_no_duplicates (new), test_scene, test_text_budget (adjusted for the solved line, not weakened for play); DESIGN.md.

## Tests (headless, Godot 4.7.2, from games/chess-puzzles-table)
Import rc=0. All 12 test files rc=0 with no SCRIPT ERROR/Parse Error/FAIL: contrast, daily_milestones, help_sheet, hints_all, no_duplicates, rules, safe_area, scene, text_budget, text_size, ui_sweep, undo_stress. Not run: python check_i18n (store copy unchanged).

## Checklist rows moved
G4 (undo stress 1,000 rounds), G8 (hint + Why for all 60), L3 (mirror/colour-swap duplicates), L5/L6 level plan (docs, solver effort not measured), P2/P3/P4, E2 (docs).

## NOT verified
Device/simulator, captures at 375x667 / 414x896 of the longer solved line (the UI sweep passed), players aged 40+, store review, screenshots, icon/store art regeneration. No image generation was done this run. No store binary built or uploaded; the game is not live (Play app not created, weekly new-app limit reached 2026-12-13).

Next idea: measured difficulty ordering inside each group from solver effort; per-puzzle names (L9).
