# Ten Pair Table

> **Telemetry:** Configured native releases send minimal first-party usage statistics (such as app opens, sessions and active days) to count monthly active installs (a proxy for MAU). Collection is on by default with a Settings off switch; builds without telemetry configuration, Web exports and forks send nothing. No user content is sent. See [Game Foundry telemetry policy](../../docs/TELEMETRY.md).

Offline Godot 4.7.2 / GDScript number-matching puzzle (store display name "Ten Pair"). Clear the board by pairing digit tiles that are equal or add up to 10, then add rows when you are stuck. Seeded boards, unlimited undo, hints that explain themselves. Offline play. No account, ads or payments.

## Rules as built
- A board is 3 rows of 8 tiles (digits 1 to 9). A board number always gives the same board.
- Pick two tiles. They clear when equal, or when they add to 10, and they see each other: next in reading order (a row, wrapping from the end of a row to the start of the next), down a column, or along a diagonal, with only cleared tiles between. Fully cleared rows drop out.
- Add rows copies every remaining tile, in order, onto the end. Four adds per board, plus one free spare add when no pair is left.
- Clear every tile to finish. No timer, no lives.
- Every dealt board is kept only if a greedy solver clears it with 3 adds or fewer.

## Files
- `scripts/rules.gd` pure rules, generator, solver. `scripts/main.gd` flow and save. `scripts/board.gd` grid. `scripts/tile.gd` drawn tile. `scripts/pips.gd` add pips. `scripts/sheets.gd` help, menu and cleared sheets. `scripts/kit/` vendored Parlor kit (sync with `tools/sync_parlor_kit.py`).
- A saved game is the board number plus the move list; undo and resume are exact replays.

## Copy voice
Short, plain and adult. The status line holds at most 10 words. No exclamation marks and no praise for routine moves.

## QA modes
`tools/qa_shot.gd` modes: `launch, mid, stuck, win, help, menu`.

## Tests
`bash tools/run_game_tests.sh games/ten-pair-table`

## Icon
`icon.png`, `icon_fg.png` and `icon_bg.png` are placeholders drawn for the engineering build. Replace them through the brand pipeline before any store submission.
