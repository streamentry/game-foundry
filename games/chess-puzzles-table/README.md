# Chess Puzzles Table

Offline Godot 4.7.2 (GDScript) chess puzzles for adults 40+: 60 original puzzles (mate in one, mate in two, forks). Bundle `com.streamentry.chesspuzzlestable`. See DESIGN.md.

## Run and test
```
bash tools/run_game_tests.sh games/chess-puzzles-table      # from the repo root
```
Suites: test_rules (move generator perft, solvers, proof of all 60 puzzles, sessions), test_scene, test_help_sheet, test_text_budget, test_contrast, test_text_size, test_safe_area, test_ui_sweep.

## Layout
- `scripts/rules.gd` legal moves, check/mate, mate and material solvers. `scripts/puzzles.gd` the 60 puzzles. `scripts/session.gd` one puzzle in play. `scripts/piece_art.gd`, `board_view.gd`, `strip.gd`, `key_icon.gd` drawing. `scripts/sheets.gd` help, menu, list. `scripts/main.gd` flow and saving. `scripts/kit/` is vendored from `shared/parlor-kit` (sync with `tools/sync_parlor_kit.py`).
- `dev/gen.gd`, `dev/classify.gd`, `dev/perft.gd`: tools that searched for and classified the puzzle positions; not part of the game (excluded from export).

## Rules as built
Standard chess rules for move generation (castling, en passant, promotion included). Promotion in play is always to a queen.
