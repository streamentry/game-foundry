# TriPeaks Table

Offline Godot 4.7.2 / GDScript TriPeaks solitaire with winnable deals, a daily deal, unlimited undo and hints that explain themselves. No account, ads, payments or gambling; first-party usage telemetry only (app opens, sessions, active days; switch in Settings).

## Rules
- 52 cards: 28 on three overlapping peaks (rows of 3, 6, 9 and 10), 23 in the stock and 1 pile card turned up to start (24 off the table).
- Only the bottom row of 10 starts face up. A card turns face up when both cards on top of it are gone.
- Tap an open card that is exactly one rank above or below the pile card. The Ace and King are neighbours (A-K wraps; the wrap does not continue, so K-A-2 is not a run through the Ace). Suit does not matter.
- A played card becomes the new pile card. Nothing fits? Tap the stock to turn the next pile card (that costs a move and ends your run).
- Clear all 28 cards to win. You are stuck when the stock is empty and no open card fits.
- A "run" counts tableau cards played in a row since the last stock turn; ten pips under the peaks fill as it grows. There is no score beyond cards left and moves.
- Deals are numbered. A deal number always gives the same layout. **Every deal the game offers can be won:** of deals 1 to 6,500, 181 have no winning line and are left out (`scripts/unwinnable.gd`, proven by `tools/build_deals.py`, which searches every line to its end). Deals 1 to 5,000 are the numbered ones (4,868 of them can be won); the rest feed the daily deal.
- The daily deal is the same for everyone on a calendar date. It sets the numbered deal aside and brings it back. No streaks.

## Go back, Hint and "Why?"
`scripts/solver.gd` answers won, lost or unsure for any position, and remembers every dead end of the deal. `scripts/advisor.gd` runs it in slices, one per frame.
- **Hint** lights the first move of a way to win. When none is left it says so.
- **Go back N moves** appears when the table is stuck, or when a hint finds no way to win. It returns to the last position in the undo history that could still be won and lights the winning move.
- The "?" sheet's "Why?" explains the last hint in one or two sentences.

## Languages
English is the source (`i18n/ui/en.json`); 38 translations are machine drafts, native review pending. After changing a text: `python3 tools/i18n_build.py`, then `tools/make_cjk_fonts.py` for the two Chinese fonts.

## Copy voice
Short, plain and adult. The status line holds at most 10 words. No exclamation marks and no praise for routine moves.

## QA modes
`tools/qa_shot.gd` modes: `launch, mid, stuck, back, lost, win, help, menu, daily, language`.

## Tests
`bash tools/run_game_tests.sh games/tripeaks-table`
