# Hopstitch — design brief

Store name **Hopstitch: Chinese Checkers**; bundle `com.streamentry.hopstitch`. Idea IR-181, rank 10 in `docs/portfolio/top-250.csv`. **Demand not validated; age fit not validated.** Built under the owner's launch-factory task.

Skills loaded: `gamedev:game-ai` (perception kept to the board, termination checks), `gamedev:game-ui-ux` (focus, safe area, scaling).

## Brief
- **Player and job.** An adult who remembers the star board and wants a quiet game against the computer on a phone, without misjudging a long hop.
- **Search phrase.** "chinese checkers offline" (US, en-US). Search volume and demand: unknown.
- **Complaint.** Ads in the largest app, from a small sample of listing reviews. Weak evidence; other complaints unknown.
- **Hypothesis for an advantage, untested.** On a phone the star is small (holes about 28 pt apart at 375 pt) and a long chain is easy to misjudge. So every reachable hole lights up, the whole path is drawn and numbered before the move, a touch goes to the nearest hole that means something, and the others' last moves stay drawn.
- **Measures.** Taps to a first legal move: 3 (button, hole, hole again), or 2 with Tap twice off; counted from the code. Mis-taps prevented: not measured, needs players.
- **Stop condition.** If players do not finish a first game unaided or do not return, park it.

### Competitors (US App Store, read 2026-12-25 from listings, not installed)
| App | Ratings | Notes |
|---|---|---|
| [Chinese Checkers - Jump Game](https://apps.apple.com/us/app/chinese-checkers-jump-game/id1474918294) | 2,041 at 4.43 | Largest. 1 to 5 computer players. Reviews mention pop-up ads after a 2023 update and odd computer play. |
| [BBChecker](https://apps.apple.com/us/app/id486194134) | 405 at 4.48 | Three games in one, ad-free, coloured multi-hop paths. |
| [Chinese Checkers-A.I. Enhanced](https://apps.apple.com/us/app/id1233603348) | 309 at 4.44 | Says unlimited undo. |
| [Chinese Checkers HD](https://apps.apple.com/us/app/chinese-checkers-hd/id448925465) | 104 at 3.94 | A 2024 review reports several ads before play. |
| [Chinese Checkers: JumpStar](https://apps.apple.com/us/app/chinese-checkers-jumpstar/id6772875372) | 21 at 4.71 | **Closest threat.** No ads, offline, replays of long jumps, 28 languages. |
| [Chinese Checkers Online](https://apps.apple.com/app/id1596651307) | 63 at 4.5 | Offline bots, says no ads. |
| [Leapstone](https://apps.apple.com/ua/app/leapstone-chinese-checkers/id6831230722) | not read | Says no ads. |

"No ads", "offline", "undo" and "drawn path" each exist among them. What we have not seen described together: the numbered path **before** the move, the others' last moves kept on the star, sides told apart by shape, and a short game. We trail on online play and on any player evidence.

### Name
"Hopstitch" on 2026-12-25: no app of that name in the iTunes Search API (US), in the first Google Play results, or in a web search. Nearest: Hopscotch (coding app and others), hopstep, and an embroidery puzzle called Stitch. Not a trademark search.

### Overlap with our own games
Checkers Porch captures on squares; Reversi Table flips; Four in a Row Table drops; Domino Quilt is solo logic with a patchwork look. None is a race on a star.

### Passed over
- Rank 2, Mexican Train Dominoes: same audience and core interaction as Dominoes Table; it belongs there as a mode, and a separate listing risks Apple 4.3.
- Rank 7, Daily Cryptograms: needs original sayings written and checked by a person; its proposed difference, showing every matching letter, is standard in the leading rivals.

## Design thesis
A haberdasher's counter. The star is cut from felt, the pieces are odd buttons from a tin, and a hop is a running stitch. The metaphor carries the feature: the thread **is** the path, stitch by stitch, landing by landing.

**Unconventional choice:** no score panel. Names sit in the empty corners of the star, each beside its own point, and a tape measure under it shows how far everyone has come.

**Recognisable with name and colour hidden:** a full-width star with labels in its corners, buttons of six shapes, stitched paths, a tape measure.

## Rules
In README.md. Two decisions of ours:
- **Blocked point.** The plain rule lets one button that never leaves home stop its visitor for ever. Ours lets the visitor trade places with it, late: from five buttons in, when the point is full, or after sixty rounds in any case. A trade can also put the last button of the side it moves into its own point; that side then wins. We chose a trade over "a full point counts as a win", because that can hand out a win half way through a game.
- **No leaving.** A button in the point across stays in it, so buttons home only ever add up. Computer players always finish in our tests; a person who only shuffles can keep a game going until the others win.

## Opponents
Otto, Vera, Tilly, Hugo and Ines have fixed points and buttons. One level for all.
| Level | Play |
|---|---|
| Gentle | Never uses a chain of more than two hops while a shorter move exists, and picks at random among its four best. |
| Steady | The move that brings its buttons furthest on now; buttons left behind count most. |
| Sharp | Weighs its twelve best moves with the best move each leaves it next turn. |

They see only the star. The level never changes by itself.

## First 30 seconds
Opens on a short game with two others at the gentle level, your turn, a chain of hops already there. Coach lines, each cleared by the act: "Tap a pearl button on the star.", "Tap a lit hole to see the path.", "Tap it again to move.", "Fill the point across from you."

**Signature moment:** the thread running through four or five numbered landings, then the button hopping along it.

## Look back
When a game is over, Undo, Hint and Move give way to one turn back, one turn on and **Play from here** (Play again at the end). *Look back* on the result sheet goes through your own turns only. Your move is a pearl thread; where another hop would have come at least three rows closer, that hop is a gold thread with numbered landings, the same drawing as before a move. It opens on the turn with the largest difference.

**What the game may say.** "Turn 27. Rows closer: your move 1, this hop 8." Both numbers are counted from the move list: rows between start and landing, towards the tip of the point across. The hop was legal at that moment. The game does not call it the better move, because the largest hop is not always that. Nothing is said about the move that ended the game or about moves dealt in a short game.

**Play from here** starts a practice game from that turn. It is marked Practice, never changes the record and says so; Undo stops where it began. Looking back never changes the saved game.

## Keeping a game
New game, other players, another level and another length ask first once you have moved. Android's Back closes the open sheet, then returns from looking back, before it leaves the game. With a keyboard, holding Enter on an arrow stops at the last turn; it never reaches Play.

## Layout
In a window under 660 pt high (an iPhone app on an iPad gets 375 x 600) spacing, title and keys tighten so the star keeps at least 24 pt between holes and nothing scrolls, in every language at normal text size. The status line always reserves two lines, so the star never moves.

Header: Menu, name and table line, "?". The star across the full width. Tape measure. One status line of at most 10 words. Undo, Hint, Move.
Holes are at least 27 pt apart on a 375 pt phone, under the 44 pt target size, so the star does not rely on exact taps: a touch goes to the nearest hole that means something within about 35 pt, a ring follows the finger, and it counts on lifting. A second tap or the Move key (52 pt) confirms. Keyboard and screen-reader targets are 44 pt.

## Visual system
Type: **Nunito** Black (name, headings, numbers), round like the buttons, with **Atkinson Hyperlegible** (everything else), drawn to keep letters apart. No other game pairs them. Nunito carries the text in Cyrillic and Vietnamese, Lato in Greek, bundled Noto Sans in Chinese.

| Token | Day | Dusk | Use |
|---|---|---|---|
| ground | #F6E7E3 | #1A111F | page, calico |
| panel | #EBD5D1 | #2C1F35 | labels |
| ink | #2C1833 | #F7ECE6 | text (13.6:1, 15.8:1 on ground) |
| soft | #66465F | #CFB8CC | secondary text (6.7:1, 9.9:1) |
| key | #6B2F63 | #EDB9C6 | main key, name (7.9:1, 10.8:1) |
| felt | #4A2B57 | #3F274C | star |
| eyelet | #BFA3CB | #B095BC | holes, hem |
| lit | #FFD873 | #FFD873 | reachable holes, your path |
| tape | #F7D98B | #C9A24C | tape measure |

Buttons: pearl #FBF4E6 round with a cross, brass #E9AC3C hexagon with a bar, coral #FF937C scalloped with one hole, sky #8FCBF5 square with an upright bar, fern #80D39C five petals with three holes, violet #CDB0F7 rounded triangle with a ring. Each is at least 3:1 on the felt and each has its own outline and marking; tests check both.
Follows the system light or dark setting; Menu can fix Day or Dusk.

## Motion and sound
A button flies 200 ms a hop with a small lift. Others wait 320 ms between moves. Reduce motion and "Show other players' moves at once" remove the flight. Shared CC0 sounds; no music.

## Copy voice
Someone sorting buttons at a kitchen table: short, dry, observant. No exclamation marks, no praise for routine moves, nothing about age or brains.

## Return nudges
Two kinds from real state, 20 lines each in `scripts/nudges.gd`: *loose thread* (a game you left, naming whoever is furthest on) and *last button* (a game lost with eight or nine of yours home). One a day, three a week, quiet hours, pause after two ignored. The unconventional part: most lines are gossip about the other players at the table, not advice to you. The lines were written by the build agent and need a person's review. **The native notification bridge is not in the build, so the switch stays hidden and nothing is sent.**

## Review request
`review_bridge.gd` counts finished games over three separate days. Asked only when the result sheet is closed. Asked through the store's own sheet (`addons/foundry_review`), and not when the player goes on to Look back. Never seen on a device yet.

## Performance budget
A choice within 250 ms on this Mac, headless. Phones not measured.

## Data
`user://hopstitch_v1.json`, atomic write. Menu copies a readable JSON backup to the clipboard and restores it: game, record, look, language, sound, vibration, text size and contrast.

## Not doing
No timer, ads, purchases, account, online play, streaks, coins or daily pressure. No health claims.
