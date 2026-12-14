# Game improve run 20261214-1203 — backgammon-table

Branch `feat/game-improve-backgammon-table-20261214-1203`. Proposal file: `games/backgammon-table/docs/improvements/ideas-20261214-1203.md` (not player-validated).

## Ideas
| # | Idea | Status |
|---|---|---|
| 1 | Pip count on demand (menu sheet, game-end sheet) | shipped |
| 2 | Last computer move trail (ringed dot origin, gold diamond landing, help-key entry, not saved) | shipped |
| 3 | Undo and resume stress tests (G4, G7) | shipped (tests only; no bug found) |
| 4 | Hint audit test (G8): 1,042 positions, 10 distinct plain reasons | shipped (tests only; no bug found) |
| 5 | DESIGN.md event list, pip section, level ladder (E2, G6) | shipped |

## Files
`scripts/rules.gd` (pip_summary), `scripts/sheets.gd` (pip lines, help key row), `scripts/main.gd` (last_cpu_steps, cpu_trail_shown), `scripts/board.gd`, `scripts/pieces.gd` (ring_dot, trail icon), `tests/test_rules.gd`, `tests/test_help_sheet.gd`, new `tests/test_last_move.gd`, `tests/test_undo_resume.gd`, `tests/test_hint_audit.gd`, `DESIGN.md`.

## Tests (run from games/backgammon-table, Godot 4.7.2, outside the agent sandbox because user:// must be writable)
`$G --headless --import`, then every `tests/test_*.gd`: contrast, fit, help_sheet (21 checks), hint_audit, last_move, rules, safe_area, scene, text_budget, text_size, ui_sweep, undo_resume all rc=0 with no SCRIPT ERROR / Parse Error / FAIL lines. After adding the help key row, help_sheet, text_size, ui_sweep and fit were re-run: 0 failures. `check_i18n.py`: not run (store copy unchanged).

## Checklist rows moved
G4 (undo 1,000x state compare), G7 (resume, old/corrupt saves), G8 (hint audit), E2 (event list), G6 (opponent ladder documented). X1/A2: the trail uses shapes, not colour alone.

## Not verified
Device or simulator run, real players (age fit unvalidated), store review, visual capture of the trail marks (no `qa_shot` capture taken), contrast of marks beyond the existing contrast test. No new art was generated.

## Store state
Discovery stage is `draft`; icon is a placeholder per the README. No store binary built, uploaded or submitted this run; store listing creation not done.

## Next idea
Replace the placeholder icon through the brand pipeline, then tap-once combined moves.
