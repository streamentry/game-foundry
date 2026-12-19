# TriPeaks Table

Offline Godot 4.7.2 / GDScript TriPeaks solitaire with numbered deals, unlimited undo and hints that explain themselves. No account, ads, payments or gambling; first-party usage telemetry only (app opens, sessions, active days; switch in Settings).

## Rules
- 52 cards: 28 on three overlapping peaks (rows of 3, 6, 9 and 10), 23 in the stock and 1 pile card turned up to start (24 off the table).
- Only the bottom row of 10 starts face up. A card turns face up when both cards on top of it are gone.
- Tap an open card that is exactly one rank above or below the pile card. The Ace and King are neighbours (A-K wraps; the wrap does not continue, so K-A-2 is not a run through the Ace). Suit does not matter.
- A played card becomes the new pile card. Nothing fits? Tap the stock to turn the next pile card (that costs a move and ends your run).
- Clear all 28 cards to win. You are stuck when the stock is empty and no open card fits.
- A "run" counts tableau cards played in a row since the last stock turn; ten pips under the peaks fill as it grows. There is no score beyond cards left and moves.
- Deals are numbered (1, 2, ...). A deal number always gives the same layout. No claim is made that every number is solvable: `tests/test_rules.gd` runs the built-in solver on a sample (most deals are clearable; a few are not).

## Hint and "Why?"
Hint runs a bounded depth-first search. If it finds a line that clears the table it lights the first card (or the stock) of that line; otherwise it lights the open card that turns the most cards face up. The "?" sheet's "Why?" explains the last hint in one sentence.

## Copy voice
Short, plain and adult. The status line holds at most 10 words. No exclamation marks and no praise for routine moves.

## QA modes
`tools/qa_shot.gd` modes: `launch, mid, stuck, win, help`.

## Tests
`bash tools/run_game_tests.sh games/tripeaks-table`
