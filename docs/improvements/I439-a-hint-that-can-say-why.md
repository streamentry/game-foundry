# I439: A hint that can say why

Run 4, batch 1.

## Player problem

A hint that only turns a tile teaches the player to wait for hints. The "?" sheet needs an honest one-line reason for the last hint, pointing at the squares the deduction used, without inventing a new hint or leaving the player with a dead "Why?".

## What changed

- `HintReason.KindOf(puzzle, rotations, tile)` returns `Edge`, `Neighbour` or `Join`; `HintReason.Points(...)` returns the tiles that reason actually used. Both are pure Core code, independent of Unity.
- The sheet draws the current board small, wet tiles in water, and rings exactly those squares, then shows the matching line: "Any other turn spills water off the edge." / "…leaves a neighbour dry." / "It joins the water already running."
- No hint, or no honest reason: the "Why?" row is not built at all. A dead question is worse than none.

## Evidence

- `HintPointsTests` walks every catalog board and variant (45 boards) and every anchored tile: 272 edge reasons, 268 neighbour reasons, 36 corner cases, 33 anchored checks. It also runs a four-end probe board that produces `Join`, so the third kind is exercised even though no catalog board's starting rotations need it.
- `Join` can still appear in real play: `KindOf` reads the player's current rotations, which may no longer be forced after a wrong turn, so the key stays.
- The English lines are short and the reason is localized in every catalog (I440).
- Tour captures `01d-help-why` at both sizes show the mini-board and rings for a real hint.

## What this does not prove

That a player reads the reason and learns from it. That needs people, not assertions. The mini-board also has no separate spoken description yet: the reason line is spoken, the squares are only drawn. That gap is listed for the next help iteration.
