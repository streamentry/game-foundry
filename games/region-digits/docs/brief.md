# Region Digits: product brief

First written 2027-01-02, before the code; rivals and reviews completed 2027-01-03. Demand not validated. Age fit not validated. Name not cleared for trademarks. Queue: [top-250 rank 24](../../../docs/portfolio/top-250.md).

## User and job

- **User:** adults of 40 and over who already solve logic grids on a phone. Nobody of that age has been observed.
- **Job:** finish a panel without guessing and without a timer, and see why the next step holds when stuck.
- **Search phrase (US):** `suguru puzzle offline`. Volume: unknown.

## Rivals, by listing and recent US reviews only

Read from Apple's public lookup, search and review feeds on 2027-01-03. Nothing was installed or played. Grossing rank: unknown.

| App | Ratings | Last update | Link |
| --- | --- | --- | --- |
| Suguru (A. Uvarau) | 321 at 4.8 | 2026-04-17 | https://apps.apple.com/us/app/suguru/id1441239692 |
| Suguru & Variants by Logic Wiz | 94 at 4.9 | 2026-12-29 | https://apps.apple.com/us/app/id1667284679 |
| Tectonic (Keesing) | 39 at 4.7 | 2023-06-30 | https://apps.apple.com/us/app/tectonic/id1021176109 |
| Tectonic, Logic puzzles (Keesing Digital) | 6 at 4.5 | 2023-07-05 | https://apps.apple.com/app/id1628584293 |
| Puzzle Suguru (F. Navarro Aguilar) | none | 2026-04-12 | https://apps.apple.com/us/app/-/id6760218953 |

At least eight more small Suguru apps appeared in the same search, most from 2026 and with no or few ratings. The field is small but filling up.

**Complaints:** the sample is small: 54 recent reviews over the five apps, 7 of them with 1 to 3 stars. Two of the leader's three say it freezes and has to be restarted; the third says its difficulty levels do not get harder. For Logic Wiz: advertisements that could not be closed, and variants behind a purchase. This is too little to call a recurring complaint.

## Where we aim to be better, each checked by a test in this build

1. No panel ever needs a guess, and the order within a drawer follows measured effort (`tests/test_boards.gd`, `tools/build_boards.py`).
2. A hint shows where to look and the squares that prove it before it gives the digit, with the reason in words.
3. No advertisements, no purchases, everything open from the start.
4. Undo step by step, notes included; saved after every move.

**Where rivals lead or may lead:** the leader lists 6,000 puzzles against our 180 and a daily one; Logic Wiz has variants; larger boards; years of ratings. No claim is made that rivals lack explained hints: their play was not tried.

## Distinctness from our own games

- **Ripple Rooms** (Ripple Effect, live) is the nearest: it also fills rooms of N squares with 1 to N. Its second rule is another one (equal numbers keep a distance along rows and columns), it is a separately known puzzle with its own search name, and it has 4x4 boards with digits to 4. Code, boards, art and screens are not shared.
- **Against a suite:** the default is to join an existing game. Ripple Rooms is the only candidate. Its audience overlaps, but people look for Suguru under its own name, and its 4x4 letters-and-sizes screen would have to be replaced rather than extended. Decision of the building agent: its own listing, to be looked at again 30 days after going live.
- **Spare Buttons** shares the most code outside the kits (about a third of `main.gd` and a quarter of `sheets.gd`, all of it buttons, labels, settings and backup), and no rule, board or picture.
- Killer Sudoku Table and Cage Hearth use sums, Kropki Pairs dots, Still House shading, Shikaku Garden rectangles.
- Apple may still call it too similar (4.3(a)): Kropki Pairs and Cage Hearth are rejected for that.

## Stop condition

30 days after going live, fewer than 30 first downloads on a store: do not expand it. A playtest with ten adults of 40 and over (not run): stop if fewer than seven finish the first 6x6 panel unaided.
