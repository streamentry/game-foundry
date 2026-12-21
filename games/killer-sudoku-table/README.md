# Killer Sudoku Table

> **Telemetry:** Configured native releases send minimal first-party usage statistics (such as app opens, sessions and active days) to count monthly active installs (a proxy for MAU). Collection is on by default with a Settings off switch; builds without telemetry configuration, Web exports and forks send nothing. No user content is sent. See [Game Foundry telemetry policy](../../docs/TELEMETRY.md).

Offline Godot 4.7.2 / GDScript Killer Sudoku: 9x9 Sudoku where dashed cages must add up to the small number in their corner, no repeats inside a cage. Three difficulties, 60 built-in journey boards then endless generated boards, pencil notes, unlimited undo and redo, an optional check-as-you-go, and hints that explain the next deduction in one sentence. Offline play. No account, ads, payments or timers.

## Rules as built
- Every row, column and 3x3 box holds 1 to 9 once. Every cage holds different digits adding to its total. A single-square cage is a given total (the number itself).
- Tap a square, then a number; the same number again clears it. Notes mode toggles pencil marks; placing a number removes that digit from the notes of its row, column, box and cage.
- Check as I go (menu) slashes a wrong number straight away. Off by default; a full but wrong board slashes the wrong numbers once.
- Hint: first tap lights the next deduction and its squares; second tap fills it. If a wrong number is on the board the hint points at that first.

## Generator and solver
- `scripts/generator.gd` deals a seeded board and repairs the cages with a local search until `scripts/solver.gd` propagation alone completes it; `scripts/logic.gd` then grades it with human techniques (cage sum, naked and hidden singles with cage combinations, required cage digits, the 45 rule, locked cages).
- `data/journey.json` holds the 60 baked boards. Boards 1-36 are Easy, Medium and Hard (12 each, gentler to harder) and come from `dev/bake.gd` (`Godot --headless --path games/killer-sudoku-table --script res://dev/bake.gd`, about a minute). Boards 37-60 alternate Medium and Hard and come from `dev/bake_extra.gd`, which appends exactly the boards the runtime deals from seed 9000 + board number, so saved progress still matches. Benchmark with `dev/bench_generator.gd -- <diff 0..2> <count> <ramp 0..1>`.
- Boards 61 and up are generated at runtime from seed 9000 + board number.

## Copy voice
Short, plain and adult. The status line holds at most 10 words.

## QA modes
`tools/qa_shot.gd` modes: `launch, mid, win, help, menu, journey, wrong, notes, hint, large, contrast`.

## Tests
`bash tools/run_game_tests.sh games/killer-sudoku-table` runs rules/solver/generator/hint soundness (`test_rules`), the journey as shipped (`tests/test_levels.gd`: 60 boards valid, uniquely solved, finished by logic alone, boards 37-60 matching the runtime deal, no duplicates under the square's symmetries), the scene flow (`test_scene`), `test_help_sheet`, `test_text_budget`, `test_contrast`, `test_text_size` (16 px floor), `test_safe_area`, `test_fit` (375x667 and 414x896 on the first and last board, Larger text on and off) and `test_ui_sweep` (3,000 random taps, six sizes, Larger text on and off).

## Icon
`icon.png`, `icon_fg.png` and `icon_bg.png` are placeholders drawn by `dev/make_icons.py` for the engineering build. Replace them through the brand pipeline before any store submission.
