# Box Forecast design
A quiet tabletop ritual with a small mathematical revelation: a legal move may be a bad move. Dark pine #183f40, ivory #fff2d8, brass #b47b3e. The numbered tiles occupy a 3×3 grid, selected marks and closed dashes do not rely on color. 52–64 logical-pixel buttons; scrollable vertical layout; no timer or streak. Open into play with all future totals visible. A brass BOX CLOSED plaque settles in over 0.35 s on a perfect zero; Reduce motion makes it appear at rest. No sound yet. Default Godot font is a placeholder; no bundled font rights asserted. Screenshot plan: full forecast, selected sum, perfect zero, shareable puzzle. Capture actual builds only. Production QA requires physical device and larger text checks, original art, independent contrast and touch tests.

## Loop

Read the forecast, select tiles that add to the bracketed roll, close them, and watch the ledger record the group. Repeat for each roll. A perfect zero shows the BOX CLOSED plaque and the puzzle is recorded; Next puzzle moves on.

## Level plan

Computed once from `content/puzzles.json`: legal openings are tile subsets 1–9 summing to the first roll; safe openings are those that still reach a perfect zero.

| # | Name | Rolls | Perfect routes | Openings for roll 1 (legal / safe) |
|---|---|---|---|---|
| 1 | Lantern Row | 12 12 9 5 7 | 18 | 12 / 9 |
| 2 | Porch Light | 10 7 7 8 4 9 | 12 | 9 / 6 |
| 3 | Brass Hinge | 12 3 6 7 8 9 | 14 | 12 / 9 |
| 4 | Pine Ledge | 12 11 8 11 3 | 12 | 12 / 6 |
| 5 | Low Tide Table | 9 10 7 11 8 | 31 | 8 / 7 |
| 6 | Felt Corner | 10 12 8 11 4 | 9 | 9 / 6 |
| 7 | Quiet Harbor | 12 8 12 8 5 | 16 | 12 / 5 |
| 8 | Oak Drawer | 3 12 8 5 8 9 | 8 | 2 / 1 |
| 9 | Tea Before Nine | 10 10 7 10 8 | 18 | 9 / 5 |
| 10 | Window Seat | 6 9 12 7 9 2 | 12 | 4 / 2 |
| 11 | Copper Kettle | 8 12 3 9 7 6 | 14 | 6 / 5 |
| 12 | Late Ferry | 6 7 12 10 4 6 | 2 | 4 / 2 |
| 13 | Linen Cloth | 12 10 12 3 8 | 8 | 12 / 5 |
| 14 | Garden Gate | 6 8 6 6 9 3 7 | 6 | 4 / 3 |
| 15 | Map Room | 8 9 4 7 8 9 | 28 | 6 / 5 |
| 16 | Candle Shelf | 9 7 9 9 6 5 | 24 | 8 / 6 |
| 17 | Slow River | 11 7 12 9 6 | 25 | 10 / 9 |
| 18 | Reading Lamp | 11 11 8 6 9 | 30 | 10 / 9 |
| 19 | Cedar Chest | 5 8 11 9 8 4 | 12 | 3 / 2 |
| 20 | Night Market | 5 12 12 7 9 | 18 | 3 / 2 |
| 21 | Ivory Keys | 10 9 10 9 7 | 28 | 9 / 7 |
| 22 | Stone Bridge | 9 8 5 6 9 8 | 20 | 8 / 5 |
| 23 | Last Train | 9 9 2 10 8 7 | 12 | 8 / 5 |
| 24 | Closing Bell | 11 6 2 7 10 9 | 3 | 10 / 1 |

Difficulty is read as fewer perfect routes and a smaller safe share of openings. The catalogue order is unchanged because the daily rotation depends on it. A breather and teaching order is a known gap (L5/L6) to fix with player timings, not by reshuffling ids now.

## Help and feel

Hint is two steps: the first press counts safe closings for the roll, the second selects one safe group. Any tile tap, close, undo or restart resets the hint. The ledger lists each closed group, and the forecast brackets the current roll and ticks past rolls. Practice boards resume after leaving mid-board; daily boards do not. The plaque uses a 0.35 s ease-out; Reduce motion (saved) shows it at rest. No sound yet.

## Tokens and contrast

Checked by `tests/test_contrast.gd` (WCAG ratio, minimum 4.5:1 for text):

- Ivory #fff2d8 on pine #183f40: 10.39:1
- Pine #183f40 on hover #e8ca95: 7.30:1
- Ivory #fff2d8 on closed tile and disabled #476561: 5.74:1
- Pine #183f40 on plaque #d9a566: 5.22:1
- Brass lid border #b47b3e on pine: 3.20:1, decorative only; no text sits on it.

## Events (not instrumented)

Intended event list, not collected or sent: first launch, puzzle start, close, undo, hint stage 1, hint stage 2, restart, perfect zero, daily open, copy challenge. Nothing is collected, stored off-device or sent over the network.
