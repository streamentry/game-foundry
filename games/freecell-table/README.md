# FreeCell Table

Offline Godot 4.7.2 / GDScript FreeCell solitaire with numbered deals, unlimited undo and hints that explain themselves. No network, account, ads, payments or gambling.

## Rules
- 52 cards in eight columns (7,7,7,7,6,6,6,6), four free cells (one card each) and four foundations.
- Build each foundation from Ace to King in one suit. Build columns down, alternating colours.
- A run of ordered cards moves together if there is room: (free cells + 1) x 2^(empty columns), counting an empty target column as not available.
- "Send safe cards home" moves a card to its foundation on its own when no column could still need it; it can be turned off.
- Deals are numbered (1, 2, ...). A deal number always gives the same layout. Deals are not the Microsoft numbering, and no claim is made that every number is solvable: `tests/test_rules.gd` checks a sample with the built-in solver.

## Copy voice
Short, plain and adult. The status line holds at most 10 words. No exclamation marks and no praise for routine moves.

## QA modes
`tools/qa_shot.gd` modes: `launch, mid, stuck, win, help`.

## Tests
`bash tools/run_game_tests.sh games/freecell-table`
