# FreeCell Table

Offline Godot 4.7.2 / GDScript FreeCell solitaire with numbered deals, unlimited undo and hints that explain themselves. No account, ads, payments or gambling; first-party usage telemetry only (app opens, sessions, active days; switch in Settings).

## Rules
- 52 cards in eight columns (7,7,7,7,6,6,6,6), four free cells (one card each) and four foundations.
- Build each foundation from Ace to King in one suit. Build columns down, alternating colours.
- A run of ordered cards moves together if there is room: (free cells + 1) x 2^(empty columns), counting an empty target column as not available.
- "Send safe cards home" moves a card to its foundation on its own when no column could still need it; it can be turned off.
- Deals are numbered (1, 2, ...). A deal number always gives the same layout. Deals are not the Microsoft numbering, and no claim is made that every number is solvable: `tests/test_rules.gd` checks a sample with the built-in solver.

## Daily deal
- Menu > Today's deal opens one deal per calendar day, the same for every player. Each is taken from `scripts/daily_deals.gd`: 760 days from 2026-12-01, each a deal the built-in solver won within 4,000 nodes (`tools/gen_daily.gd`, merged by `tools/merge_daily.py`). Days past the table cycle through it.
- The numbered deal in progress is parked and comes back after the daily deal. A row of seven dots shows this week's cleared days; there is no streak and a missed day costs nothing.

## Copy voice
Short, plain and adult. The status line holds at most 10 words. No exclamation marks and no praise for routine moves.

## QA modes
`tools/qa_shot.gd` modes: `launch, mid, stuck, win, help, daily, dailywin, menu`.

## Tests
`bash tools/run_game_tests.sh games/freecell-table`
