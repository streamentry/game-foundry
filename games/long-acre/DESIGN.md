# Long Acre — design brief

Store name **Long Acre: Dots and Boxes**; bundle `com.streamentry.longacre`. Idea IR-028, rank 8 in `docs/portfolio/top-250.csv`. **Demand not validated. Age fit unknown.** Built under the owner's launch-factory task; that task waives the pre-build field test only, never a release gate.

Skills loaded: `gamedev:puzzle` (state as data, solver, undo by replay), `gamedev:game-ui-ux` (focus, safe area, scaling).

## Brief
- **Player and job.** An adult who remembers Dots and Boxes from paper and wants a quiet game against a fair computer, or with someone beside them, without ads.
- **Search phrase.** "dots and boxes offline" (US, en-US). Search volume: unknown.
- **Recurring complaint.** The leading app's low reviews call the computer's best move cheating: "it doesn't take its second turn, leaving me forced to give him the last shot" (2024-06-04), "refusing to take all available moves" (2021-12-30), "It would stop filling in the boxes when it was THEIR TURN" (2021-04-13). Others say it draws "two lines at the same time" (2025-06-09). That move is the double-cross, a legal sacrifice. Ads are the other steady complaint. Sample: 46 reviews of 1–3 stars among the 200 most recent, 2020-01 to 2026-11, read 2026-12-23.
- **Our measurable advantage.** (1) Every line the computer draws since your turn stays marked and numbered until your turn ends, so nothing is hidden. (2) When the computer leaves fields on purpose, the game says so, marks them and explains why. (3) Undo back to your first hedge, until the game ends. (4) The sharp opponent is checked against an exhaustive solver in the last 12 lines.
- **Stop condition.** If a player test shows fewer than 8 of 10 people can say why the computer left two fields, or organic installs stay under 3 a day on days 15–30, stop investing.

### Competitors (US App Store, read 2026-12-23)
| App | Ratings | Notes |
|---|---|---|
| [Dots and Boxes - Classic Games](https://apps.apple.com/us/app/id625311640) (OutOfTheBit, 7.40, 2026-08-10) | 14,355 at 4.60 | Leader. Free with ads, online play, three levels. Complaints above. |
| [Four Dots](https://apps.apple.com/us/app/id6745121422) (1.1.0, 2026-12-18) | 4 at 5.0 | Puzzles, daily streak, ranked play with a clock and coins. 183 MB. |
| [Dots Classic](https://apps.apple.com/us/app/id511759532) (3.5, 2026-09-07) | 5 at 5.0 | Plain paper version. |
| [Boxly](https://apps.apple.com/us/app/id6796388935) (1.0, 2026-08-13) | 0 | **Closest threat.** No ads, offline, says hard is perfect and that it marks sacrifices, has a coach and a daily puzzle. 4 languages. |
| [Dots & Boxes: Simple Games](https://apps.apple.com/us/app/id6841149245) (1.0.0, 2026-12-01) | 0 | No ads, up to 3 bots, boards to 10×10. |

Against Boxly the marked sacrifice is **not** unique. What remains is numbered computer lines, the Lanes view, undo to the start, larger text and high contrast, spoken board state, and more languages. Boxly was read from its store page, not played, so this comparison is a hypothesis.

### Overlap with our own games
No sibling is about claiming edges. Reversi Table flips discs, Four in a Row Table drops discs, Domino Quilt and Shikaku Garden are solo logic. RunLumi's web_games has a browser Dots and Boxes; it is another channel and shares no code or art.

### Rejected before this
- Rank 2, Mexican Train Dominoes: two rivals released this month already offer the planned difference (checkable deals, bots that see only their tiles, undo, hub layout: id6838871617; large tiles, no timer, hints, undo: id6840962981), and it sits close to Dominoes Table.
- Rank 7, Daily Cryptograms: leaders with 243,119, 58,464 and 11,467 ratings already ship the proposed difference; content is English-only and needs quote rights.
- Ranks 1 and 3–6 are existing-game modes or suite candidates, not new products.

## Design thesis
A map of strip fields seen from above. You do not draw lines, you plant hedges; a closed square is a field and it is sown with your crop. The hidden structure of the game, the long corridors nobody wants to open, is literally called a **lane**, so strategy has a plain word.

**Unconventional choice:** the *Lanes* button lays the real strategy over the board. Each open corridor shows the fewest fields it gives away, counted by playing it out. We have not seen it in the rivals above.

**Recognisable with name and colour hidden:** posts and planted hedges, furrowed and flowered fields, and numbered hedges for the computer's turn.

## Rules
- Square board of n × n fields, n = 4, 5, 6 or 7. Posts at the corners.
- Players take turns planting one hedge between two neighbouring posts.
- Closing the fourth side of a field sows it for you and you plant again. One hedge can close two fields.
- You never have to close a field you could close.
- When every hedge is planted, more fields wins. Even boards can tie.
- You and the other side take turns starting.

State is the move list. Everything else is replayed from it, so undo is exact and a save cannot disagree with the board.

## Opponents
| Name | Play |
|---|---|
| Wren (gentle) | One move in three is unplanned. Otherwise takes what is open and avoids giving fields. |
| Bram (steady) | Takes everything, avoids giving fields while it can, then opens the shortest lane. Never leaves fields on purpose. |
| Maud (sharp) | Counts lanes. Leaves two (or four in a ring) to keep control. Exact in the last 12 hedges. |

The level never changes by itself. The computer sees the same board you do.

## First 30 seconds
Opens on a 5 × 5 field against Wren, you to plant. Three coach lines, each cleared by the real action: "Tap between two posts to plant a hedge.", "Close a fourth side to sow the field.", "Closed one? Plant again." First move is one tap.

**Signature moment:** a lane falling field by field, each one sown in turn.

## Look back
When a game is over, Undo, Hint and Lanes give way to one hedge back, one hedge on and **Play from here** (Play again at the end). *Look back* on the result sheet opens the finished field at your costliest hedge.

**What the game may say about a hedge.** "Hedge 23 gave away 4. A safe hedge was open." is said only when all of this is true, read from the move list: the hedge was yours (either side's with two players), it closed nothing, nothing could be closed just before it, at least one safe hedge was open, and no other such hedge gave more. It is a fact about that moment, not a verdict on the game: near the end, giving fields away can be right, and then a safe hedge is rarely left. When no hedge qualifies the game says nothing about one and opens at the last step.

**Play from here** starts a practice game. It is marked Practice, never changes the record and says so. The finished game was counted once, when it ended. Looking back never changes the saved game.

## Keeping a game
New game, another opponent, another size and Two players ask first when a hedge has been planted: "Start a new game? The game on the field is not finished." *Keep playing* is the main answer. Play again after a finished game never asks. Android's Back closes the open sheet, then returns from looking back, before it leaves the game. The row for looking back appears only with the result, so a tap meant for Lanes as the last hedge lands cannot start a new game.

## Layout
On a short window (an iPhone app on an iPad gets 375 x 600) spacing, plaques and the balance bar tighten so a 7 x 7 field and all buttons fit without scrolling, in every language at the normal text size.

Header (name, board line, "?", Menu). Two crop plaques with name and count, and a balance bar with a notch at the winning number. The board. One status line of at most 10 words. Undo, Hint, Lanes.
Hedge targets are diamonds that meet edge to edge, so the whole board is live and no tap falls between targets. At 375 pt wide a 7 × 7 board gives diamonds 45 pt from tip to tip, about the area of a 32 pt square; Undo covers a slip. The canvas is 375 wide, so one unit is at least one point on every supported iPhone.

## Visual system
Type: **Arvo** Bold (map lettering: name, counts, headings) with **Manrope** (everything else). No other game uses this pair. Arvo has basic Latin letters only. In a language that needs others (Polish, Czech, Turkish, Vietnamese, Greek, Cyrillic and more) headings are set in Manrope, so no word mixes two faces; the game's name and the numbers stay in Arvo.

| Token | Day | Dusk | Use |
|---|---|---|---|
| ground | #F1ECDA | #1A221C | page |
| panel | #E3DBC2 | #28332A | plaques, keys |
| ink | #22301F | #F0EAD8 | text, posts |
| soft | #48573F | #BFC8B4 | secondary text |
| hedge | #2C5B34 | #86C07A | planted hedges, main key |
| guide | #BDB393 | #4B594B | places still open |
| wheat | #E3B04B | #C9962F | your fields, diagonal furrows |
| flax | #86AED2 | #5B8DB8 | other side's fields, flower dots |
| rust | #B23F1B | #F39468 | computer's last lines, hint |

Colour is never alone: wheat has furrows, flax has dots; computer hedges carry numbers; a hint is dashed; fields left on purpose carry a ring.
Follows the system light or dark setting; Menu can fix Day or Dusk.

## Motion and sound
A hedge grows from its middle in 160 ms. A field fades in over 180 ms. The computer plants one hedge at a time, 420 ms apart. Reduce motion removes all of it. Sounds are the shared CC0 kit; no music.

## Copy voice
A neighbour leaning on a gate: short, dry, kind. No exclamation marks, no praise for routine moves, nothing about age or brains.

## Return nudges
Two kinds, both from real state, each with 20 hand-checked lines in `scripts/nudges.gd`: *open gate* (an unfinished game, naming who is ahead) and *close call* (a game lost by one or two fields). One a day, three a week, quiet hours, pause after two ignored. The clever part is that the line is about the exact field position you left. Permission is asked only after a finished game. **The native notification bridge is not in the build yet, so the switch stays hidden and nothing is sent.**

## Review request
`review_bridge.gd` counts finished games over three separate days. Asked only when the result sheet is closed. Asked through the store's own sheet (`addons/foundry_review`). Not asked when the player goes on to Look back, because they are still busy with the game. Never seen on a device yet.

## Performance budgets
Computer's choice under 250 ms at any point on this Mac headless (a phone is about 3–4 times slower). Tap response under 100 ms. First usable board under 3 s on a phone.

## What the explanations may say
The text follows a check of the board, never the move type alone. "You have to open one" appears only when no safe hedge is left. A sacrifice while safe hedges remain gets different words. The marks and reason come from the move list, so they survive a restart, an undo and a language change.

## Screen readers
Each open hedge is a named button. The status line carries a description of field owners, the computer's last hedges and any fields left open. Not yet tried with VoiceOver or TalkBack.

## Data
`user://long_acre_v1.json`, atomic write. Menu copies a readable JSON backup to the clipboard and restores it: game, record, look, language, sound, vibration, text size and contrast.

## Not doing
No timer, ads, purchases, account, online play, streaks, coins or daily pressure. No health claims.
