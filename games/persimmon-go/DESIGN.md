# Persimmon Go — design brief

Store name **Persimmon Go: 9x9 Board Game**; bundle and package `com.streamentry.persimmongo`; version 1.0.0, build 1. Idea IR-024. **Demand not validated. Age fit not validated.**

Skills loaded: `gamedev:puzzle` (solver first, one answer, undo by replay), `gamedev:game-ai` (decision layer only), `gamedev:game-ui-ux` (focus inside sheets, safe area, events not polling).

## Brief
- **Player and job.** An adult of 40 or older who is curious about Go, or played long ago, and wants to learn it and enjoy whole short games alone, offline, without being crushed.
- **Search phrase.** "go board game" (US, en-US); second "go game offline". Search volume: unknown.
- **Recurring complaints** (App Store reviews of 1 to 3 stars read through Apple's public review feed on 2026-12-26; counts are how many low reviews were in the pages read, not a rate):

| App | Read / low | What the low reviews we read say |
|---|---|---|
| BadukPop (7,259 ratings, 4.81) | 200 / 37 | no explanation of a wrong answer; cannot step back to see why stones were lost; subscription; needs internet on a plane |
| SmartGo (2,034, 4.79) | 82 / 17 | lowest computer level nearly impossible for a newcomer; how to start a game is unclear; problems have no explanation |
| Tsumego Pro (1,787, 4.5) | 200 / 60 | "wrong" without a reason; easy level is hard |
| GoQuest (574, 4.66) | 75 / 21 | paired with far stronger players; intrusive ads |
| Little Go (122, 3.34) | 67 / 35 | far too hard at every setting; how to pass is hidden |
| ™ Go (531, 4.46) | 14 / 10 | computer plays at random; territory counted wrongly |

- **Our intended advantage (hypothesis, untested).** (1) A first opponent a beginner can beat, and a head start of 2 to 4 stones. (2) A wrong answer is *answered on the board*: the other side plays the reply that defeats it, and one sentence says what happened. (3) Before a stone is placed the board shows how many breaths it will have and what it takes. (4) Passing, ending and counting are explained by doing them.
- **Stop condition.** Fewer than 50 first downloads 60 days after going live: do not expand; fold into a board-game suite.
- **Standalone or suite.** No game of ours has these rules. Closest siblings: Reversi Table and Millpond. **Risk, stated plainly:** Apple rejected some of our games under 4.3(a) on 2026-12-16; many board games from one account may look alike to it. The layout, first launch and look below are therefore not those of the siblings.

## Design thesis
A square slice of persimmon lacquer on ash paper, with nothing else on the table but two bowls. Go boards in apps are nearly all yellow wood. Ours is the colour of a ripe persimmon, and black and shell-white stones both glow on it.

**Unconventional choice: stones breathe.** A liberty is called a *breath*. A group's breaths are drawn as small open dots, only when they matter: for the stone you are about to place, and for any group down to its last one.

**Recognisable with name and colour hidden:** the board runs edge to edge; under it a tray with a bowl in each corner, lids turned up holding the captured stones (as at a real table), and the sentence between them. No plaques, no header row of names.

## Rules as built (`scripts/rules.gd`)
- 9x9, 81 points, black first. You play black in game 1; you keep black while the head start is on. Without it colours alternate from game to game.
- A move puts one stone on an empty point. Then every group of the other colour with no breath is taken. A move that leaves its own group with no breath, after taking, is not allowed.
- **No repeats:** a move may not recreate any earlier board position of the game (positional superko). A pass is never a repeat.
- **Pass** any time. Two passes in a row open the **count**.
- **Count.** Area counting: your stones on the board plus empty points only you surround. White gets 6.5 points for going second (0.5 with a head start). Points reached by both sides count for nobody. Before counting, stones that cannot be saved are proposed as taken; you tap a group to change that. "Count" ends the game; "Play on" goes back to the board with the same side to move.
- **Head start** 0, 2, 3 or 4 black stones on the 3-3 corner points before white moves first.

### Code contract
Point `p = row*9 + col` (0..80), row 0 at the top. Log codes: `PASS=81`, `PLAY_ON=82`. Cells 0 empty, 1 black, 2 white; `side` 0 black, 1 white.
```
const N=9, CELLS=81, PASS=81, PLAY_ON=82, EMPTY=0
new_game(head:int=0) -> Dictionary
  # {"head","log":[],"board":Array[81 ints],"turn":0|1,"caps":[by_black,by_white],"passes":int,"counting":bool,"seen":{position_key:true}}
from_position(black:Array, white:Array, turn:int=0) -> Dictionary   # for problems; head 0, empty log
why_not(st, p) -> String     # "" legal | "taken" | "breath" | "repeat" | "counting" | "range"
play(st, code) -> Dictionary # new state; the SAME state object unchanged if not legal. Never mutates st.
replay(head, log:Variant) -> Dictionary   # {} if anything is not legal; accepts JSON floats
group(board, p) -> {"stones":Array, "breaths":Array}   # sorted points; empty arrays on an empty point
preview(st, p) -> {"why":String, "takes":Array, "breaths":Array}   # breaths of the stone's group after the move
neighbours(p) -> Array       # precomputed table
legal_moves(st) -> Array     # points only
last_point(st) -> int        # last played point or -1 (skips passes)
count(board, dead:Array, head:int) -> {"black":int,"white":float,"owner":Array[81] of 0|1|2, "winner":0|1, "margin":float}
komi(head) -> float
```

## The computer (`scripts/ai.gd`)
Sees only the board. Seeded by game number and log, so undo and replay give the same answer.
```
const LEVELS=["gentle","steady","sharp"]; const SHARP_PLAYOUTS:int
class Search: var cancel:=false
choose(st, level, rng, search, playouts:=SHARP_PLAYOUTS) -> int      # point or PASS; always legal
estimate_dead(st, seed:int, playouts:=120) -> Array                  # stones that cannot be saved, whole groups only
hint(st, search) -> {"p":int,"kind":"take"|"save"|"press"|"look"|"pass"}
```
- **Nell (gentle)** a real beginner: likes the middle and contact, takes a group in its last breath only about 6 times in 10 when she sees it, misses her own danger about half the time, never fills her own eye. Lost to steady in 99 of 100 games; a very simple fixed player written for the test beat her in 18 of 30. Against people: not measured.
- **Otis (steady)** weighs every point: takes, saves, presses, does not play into capture, shape and territory. No search beyond one reply.
- **Ines (sharp)** Monte Carlo tree search with a fixed 440 playouts, on a thread; first guesses come from Otis. One move took 1.3 to 1.8 s on the build machine (Apple M4). A clock of 5 seconds exists only for very slow phones; when it cuts in, the answer can differ. **Not timed on a phone.** With 40 playouts she beat steady in 29 of 30 games.
- Settled ground is an empty area of at most 10 points whose surrounding groups all have two eyes. Anything larger is open ground and will be invaded. Otis and Ines find the point that makes or takes the second eye in all our test shapes; Nell often does not.
- She or he passes when nothing useful is left, and answers a pass with a pass when the board is settled; otherwise plays on.
- Hint kinds are facts checked on the board: take (captures now), save (own group from one breath to three or more), press (leaves a group one breath), pass (nothing left to gain), look (looked ahead, nothing better found).
We never call Ines strong. She is not; on a phone she is a club beginner at best.

## Small positions: 60 (`scripts/problems.gd`)
You are black and move first. Six chapters of ten, any order, nothing locked. **Exactly one first move works in every position**, proven by solver; checked again by a separate brute force in the tests.
| # | Chapter | Promise |
|---|---|---|
| 0 | First steps | Take the marked white stones with one move |
| 1 | Two moves | Take the marked stones by your 2nd move, whatever white does (not possible in 1) |
| 2 | Save | Your marked stones: one move after which white cannot take them within its next 2 moves |
| 3 | Three moves | Take by your 3rd move (not possible in 2) |
| 4 | Two eyes | A closed corner or side: one move makes your marked stones safe for good |
| 5 | One eye | A closed corner or side: one move after which white's marked stones cannot be saved |
- In 4 and 5 all play stays inside the marked region of at most 7 empty points; the walls are safe. Positions whose answer depends on a repeated position are not used.
- **A wrong move is answered** by the reply that defeats it, shown on the board, and one sentence: "White steps out here and has three breaths." Undo takes it back. Nothing is counted against you.
- **All 60 were proven again** by `tools/verify_problems.py`, a full-board search in C that shares no code with the generator or the game. There is no net among them: the solver that answers the player is too slow for nets.
- Made by `tools/make_problems.py`, own seeded generator; chapters 2 and 3 were picked from its output for variety. None from a book, site or app. No two alike under the 8 symmetries.

## First 30 seconds
First launch opens on First steps 1: one white stone with one breath left, the breath drawn. "White has one breath left. Take it." Two taps and the stone is taken: the first move of the game is a capture. After three first steps a button offers "Play Nell"; with a game in progress it says "Keep playing" and goes back to it. No splash, no carousel.

## Placing a stone
Tap once: a see-through stone with its breaths drawn and any stones it would take fading. Tap it again to place; tap elsewhere to move it. (Points are 41 pt apart on the narrowest phone, so a slip must cost nothing.) "One tap places" is a switch in the Menu. A refused point says why: taken, no breath, repeat, wait.

Undo against the computer goes back to before your last move and its reply; it is over once a game is counted, so a game is recorded once. The proposal of stones that cannot be saved, and every change you make to it, is saved at once.

## Layout
Small header (name or position number, "?", Menu). Board full width, no side margin. Tray: your bowl left, theirs right, the sentence between, at least two lines reserved. Actions: Undo, Hint, Pass. During the count: Undo, Play on, Count. During a position: Undo, Hint, Next. On tall phones the spare height goes round the title, round the tray and under the buttons. With Larger text in long languages the board gives way, to 36 pt a point at the least. Nothing scrolls at 375x600, 375x667, 414x896; on wide or square windows the board is centred at the largest square.

## Visual system
- **Type.** Literata 700 for name, headings, numbers; Commissioner 500/700 for the rest. SIL OFL. No other game here pairs them. 16 px floor, 18 px running text.
- **Tokens** (in `palette.gd`; contrast is tested in `tests/test_looks.gd`):

| Token | Day | Dusk | Use |
|---|---|---|---|
| ground | #F1ECE4 | #1D1621 | page |
| panel | #E2DACE | #2B2230 | tray, sheets |
| ink | #241A1E | #F6EEE6 | text |
| soft | #5C4B4B | #C9B9B6 | second text |
| leaf | #2C5A3C | #9CCB9F | primary button, solved tick |
| on_leaf | #F6FBF3 | #12200F | text on leaf |
| guide | #B7A79A | #5A4B5E | hairlines |
| lacquer | #CE6230 | #B9552A | board |
| lacquer_edge | #7E2F12 | #4C1B0B | board edge |
| line | #3F1608 | #2E0F05 | board lines |
| black | #1A1517 | #120E10 | black stone |
| black_mark | #EADFD6 | #EADFD6 | marks on black |
| shell | #FBF5EA | #F4EDE0 | white stone |
| shell_mark | #5A3A2A | #5A3A2A | marks on white |
| breath | #FFF7E8 | #FFF3DD | breath dots on lacquer |
| on_breath | #3A1507 | #3A1507 | rim of a breath dot |
| shade | black 58% | black 70% | behind sheets |

- Marks never rely on colour: last move = small square on the stone; one breath left = open dot on that breath plus a notch ring on the group; hint = dashed ring; proposed taken = stone shrinks with a cross; counted points = small square of the owner's stone. Problem targets = a triangle.
- White stones have a growth line like shell; black stones a soft highlight. Two shapes, not only two colours.

## Motion and sound
Stone settles (scale 1.12 to 1, 0.16 s) with a dry click; taken stones lift and slide to the lid of the bowl (0.35 s). **Signature: the count.** Points fill one by one from the corners in the owner's colour while both numbers rise (about 2 s, skippable by a tap). Reduce motion: everything appears at once.

## Copy voice
A patient neighbour at the board. Short, concrete, never "wrong". "White has one breath left. Take it." "That point has no breath." Sentence case. No Japanese terms on the play screen; "?" lists them once (liberty, atari, ko, komi) for people who will read about Go elsewhere.

## Text on the play screen
Name or number, one sentence of at most 14 words, three button words, two capture counts. Everything else is behind "?".

## Nudges
Rules and 40 lines in `scripts/nudges.gd`; no native bridge, so nothing is asked or sent and the switch stays hidden. The lines have not been read by a person.

## Icon direction
A ripe persimmon seen from straight above, its skin cut with the lines of a small Go board, the green calyx at the top corner, one black stone and one shell stone resting on it. No text.

## Screenshot story
1 a capture about to happen ("Learn Go one breath at a time") 2 breaths before you place 3 a wrong answer answered 4 the count 5 three neighbours to play 6 sixty small positions 7 dusk with larger text 8 offline, no ads, no account.

## Data
No account, ads, purchases or online play. The game is saved on the device. Builds with configuration send the shared anonymous usage statistics (switch in the Menu).

## Not doing
13x13 and 19x19, online play, accounts, ranks, timers, streaks, game records from other people, a strength claim, health claims.
