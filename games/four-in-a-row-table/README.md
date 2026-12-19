# Four in a Row Table

Offline Godot 4.7.2 / GDScript "four in a row" for one player against the computer (Easy, Medium, Hard) or two players on one phone. Seeded games, unlimited undo, hints that explain themselves. No account, ads, payments or gambling; first-party usage telemetry only (app opens, sessions, active days; switch in Settings). Neutral name and original art: no third-party brand or trade dress.

## Rules as built
- 7 columns, 6 rows. A disc dropped in a column falls to the lowest free space. Players alternate.
- Four or more of your discs in a row, across, up and down, or on a diagonal, wins. A full board with no four is a draw.
- Game numbers are seeded: odd games open with Player 1 (you), even games with Player 2 (the computer). A number always gives the same opener and the same Easy replies.
- Player 1 is a solid coral disc, Player 2 a ringed cream disc.

## Computer opponent
`scripts/ai.gd`. Easy: win if it can, block if it must, else a seeded random column. Medium: negamax depth 4. Hard: alpha-beta depth 7. Search runs on 49-bit bitboards; equal scores go to the column nearest the middle; results are memoised per position.

## Files
- `scripts/rules.gd` pure rules, `scripts/ai.gd` computer and hints, `scripts/main.gd` flow and saving, `scripts/board.gd` the board view, `scripts/disc.gd` drawn pieces and icons, `scripts/sheets.gd` help, menu and end sheets, `scripts/kit/` the vendored parlor kit.
- `scripts/i18n.gd` languages and font fallbacks; `i18n/src/*.json` string sources, `tools/build_strings.py` builds `i18n/strings.csv` (run it, then `--import`, after editing a source).
- Save file `user://four_in_a_row_v1.json` (version 1): game number, moves, opponent, tallies, undo marks, and the optional keys `level_wins`, `firsts` and `lang`.

## Copy voice
Short, plain and adult. The status line holds at most 10 words. No exclamation marks and no praise for routine moves.

## QA modes
`tools/qa_shot.gd` modes: `launch, mid, win, board_win, draw, menu, help, helpkey`.

## Tests
`bash tools/run_game_tests.sh games/four-in-a-row-table`

## Icon
`icon.png` is the icon live on the App Store since 1.0.0. Replacing it is the owner's decision (see the 2026-12-17 run log for the suggested fixes).
