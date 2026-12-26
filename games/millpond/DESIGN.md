# Millpond — design brief

Store name **Millpond: Nine Men's Morris**; bundle and package `com.streamentry.millpond`; version 1.0.0, build 2. Idea IR-027, rank 19 in `docs/portfolio/top-250.csv` ("New concept"). **Demand not validated. Age fit not validated.** Built under the owner's launch-factory task of 2026-12-25.

Skills loaded: `gamedev:game-ui-ux` (anchors, focus kept inside sheets, safe area, no colour-only signals), `gamedev:game-ai` (read for the decision layer; its pathfinding and steering parts do not apply to a board search).

## Brief
- **Player and job.** An adult of 40 or older who knows Mill, Mühle or Nine Men's Morris from a real board and wants to play a whole game alone against the device, or with someone beside them, offline, with no ads, account or network.
- **Search phrase.** "nine mens morris offline" (US, en-US). Search volume: unknown. The queue's own first question for this rank, whether there is enough local search interest, is **not answered** by this build.
- **Recurring complaint (small sample, not measured).** Ads between games, and an opponent whose moves look illegal because the three phases (placing, moving, flying) and the rule "a stone in a mill is safe unless all are in mills" are not explained on the board.
- **Our intended advantage (hypothesis, untested).** The rules are visible on the board. Before every tap the game shows what is legal: the empty points you may place on, which of your stones can move and where, which stones may be taken after a mill and which are safe. Each side has a phase marker (placing with a count, moving, flying). The computer's turn, with any stone it takes, is played step by step, stays marked on the slate and can be shown again.
- **Targets, not results.** 0 taps on the board that do nothing without an explanation (checked in code by `tests/test_scene.gd › _every_tap_answers`; not checked with players). First legal move within 10 seconds of first launch with no onboarding screens (the game opens on the empty slate with every legal point ringed, 1 tap to the first stone, counted from the code; **not timed on a device or with a player**).
- **Stop condition.** If 60 days after going live the listing has fewer than 50 first downloads, do not expand it; fold it into a future board-game suite instead.

### Rivals (read from App Store listings and search results on 2026-12-25 only)
**None of these was installed or played. Every comparison below is a hypothesis.** Ratings counts, downloads and revenue beyond what is written here: unknown.

| App | What the listing or search result showed |
|---|---|
| [The Mill - Nine Men's Morris](https://apps.apple.com/app/id1009357006) (OutOfTheBit) | 4.5 from 899 ratings. Free with in-app purchases. |
| [Mills \| Nine Mens Morris](https://apps.apple.com/us/app/mills-online/id1447724110) (DonkeyCat) | A third-party aggregator reports complaints about unskippable ads and a computer that "cheats"; one App Store review complains about accepting online invitations by accident. |
| [Mills - The Board Game](https://apps.apple.com/us/app/id485690959) (LITE Games) | Paid for by ads; removing them is an auto-renewing subscription. |
| [Advanced Mill](https://apps.apple.com/us/app/advanced-mill/id393917657) | Paid, 1.99 USD. One review calls it buggy. |
| [Nine Men's Morris Game](https://apps.apple.com/us/app/id690194008) (CVU Intelligence) | 3.7 from 33 ratings. |

Where we expect to lead (untested): no ads at all, no account, no purchases, nothing online to accept by accident, legal steps marked before the tap, a refused tap that says why, the other side's turn kept on the board. Where we trail: online play (we have none), any ratings, any player evidence, and whatever these apps do well that a listing does not show. Point-by-point play comparison (first 30 seconds, feel, difficulty ramp): **not done**, because nothing was played.

### Standalone or suite
No game of ours has these rules. Checkers Porch (jumps on a draughts board), Reversi Table (flipping discs), Four in a Row Table (dropping discs), Long Acre (closing boxes) and Hopstitch (a race on a star, unmerged) are different games on different boards, so this is not a mode of any of them. **Risk, stated plainly:** Apple may still see many board games from one account as similar; two of our games were rejected under guideline 4.3(a) on 2026-12-16. Review date for this decision: 60 days after going live, with the stop condition above.

## Design thesis
A slab of slate by a mill pond. The three squares are chalk in scratched grooves; the stones are water-worn pebbles, pale limestone against dark basalt; a closed mill shines like a wet line.

**Unconventional choice:** nothing on the board is free decoration. A ring, a halo, a dashed ring, a shield, a wet line, an orange arrow: each is a rule made visible, and each is in the key behind "?".

**Recognisable with name and colour hidden:** a dark slab on a pale or dark page, pebbles with a band or a ring, pips under each name, numbered orange marks for the other side's turn.

**Not like its siblings:** no porch wood (Checkers Porch), no felt and buttons (Hopstitch), no notebook or fields (Long Acre). Type pairing Vollkorn + Manrope is used by no other game here.

## Rules as built
Tested in `tests/test_rules.gd`, which was written before `scripts/rules.gd`.
- 24 points on three squares joined at the middles of their sides; 16 lines of three. Nine stones each.
- **Placing.** Sides take turns putting one stone on any empty point until both hands are empty.
- **Moving.** Then a turn moves one stone one step along a line to an empty neighbour.
- **Flying.** A side with exactly three stones left (and none in the hand) may move a stone to any empty point. This is a switch in the menu, **on by default**; with it off, three stones still slide.
- **Mill.** Three of your stones on one line. Closing one takes one stone of the other side. A stone in a mill cannot be taken while the other side has a stone outside a mill; when all its stones are in mills, any may be taken. A mill that is opened and closed again counts again.
- **Two mills at once take one stone.** Choice recorded: one stone per turn, the more common rule in the versions we read about; some rule sets take two.
- **End.** A side with fewer than three stones (board and hand together) has lost. A side to move that has no legal step has lost. With flying on, three stones are never shut in.
- **Draws.** The same position with the same side to move for the **third** time; or **100 moves in a row** (50 by each side) with no mill closed, counted once both hands are empty. A win is checked before a draw. Both thresholds are our choice of common ones; rule books differ.
- The side that starts alternates from game to game; you start the first.

## The computer
It sees only the board, the hands and whose turn it is. No randomness decides a rule. Where chance is used it is seeded by the game number and the steps so far, so undoing and replaying a turn gets the same answer.
- **Lotte (gentle)** weighs every step one turn ahead and has a casual player's blind spots: in a seeded 1 in 10 of her turns she overlooks her own mill, in 4 in 10 she overlooks yours. She never plays at random.
- **Emil (steady)** looks two turns ahead exactly and picks by seed among steps that are nearly as good.
- **Gerda (sharp)** searches with alpha-beta, one turn deeper each round, best step first, until 50,000 positions are spent, and answers with the last finished round. A clock of 4 seconds exists only for very slow devices; when it cuts in, the answer can differ. Her search runs on its own thread, so the screen never waits for it.
- Measured on the build machine (Apple M4, headless): one sharp answer about 0.4 s, 7 turns deep in a mid-game position. **Not measured on a phone.**
- Strength, from `tests/test_ai.gd`: steady beat gentle in 19 of 20 games; sharp, at a fifth of her budget, beat steady 9 to 2 with 1 draw. Against people: not measured.

## The board shows the rules
| Mark | Meaning |
|---|---|
| Chalk ring on an empty point | You may put a stone here (placing, or the target of the stone you picked up) |
| Halo round one of your stones | It can move |
| Thick ring and dashed chalk lines | The stone you picked up and where it may go |
| Dashed chalk ring round their stone | It may be taken |
| Small shield on their stone | Safe in a mill while another of their stones is free |
| Bright wet line | A closed mill, either side's |
| Orange ring, arrow or cross, numbered when there are two | The other side's last turn, in order |
| Dashed orange mark | The hint |
| Nine pips under a name | Full: on the board. Ring: in the hand. Dash: lost |

Colour is never the only signal: pale stones are wide with a band, dark stones tall with a ring; every mark has its own shape.

A refused tap always says why on the status line: taken point, not your stone, shut-in stone, too far, pick a stone first, safe in a mill, wait for the computer.

## First 30 seconds
The game opens on the empty slate, your turn, all 24 points ringed, one line of status: "Tap a ringed point to place a stone." No splash, no menu, no sign-in. Four coach lines exist; each shows only until you have done the thing once (place, close a mill, move, fly).

## Layout
Header (name, "?" and Menu), two plaques, the slate, one status line, three buttons (Undo, Hint, Replay). The slate takes the width, or the height that is left: `scripts/fit.gd` makes the page smaller in short windows and with Larger text so that nothing scrolls. The status line keeps room for two lines, so the slate never moves when a sentence gets longer. Sheets rise from the bottom, keep keyboard focus inside and give it back.

## Visual system
- **Type.** Vollkorn 700 for the name, headings and numbers; Manrope 500/700 for everything else. Both SIL OFL, both cover Latin, Greek and Cyrillic. 16 px floor, 18 px for running text.
- **Looks.** Morning (pale mist page) and Night (dark water page); Automatic follows the device. The slab keeps its character in both.
- **Tokens** are in `scripts/palette.gd`. Contrast of every mark against what it is drawn on is checked at 3:1 and text at 4.5:1 (7:1 with High contrast) in `tests/test_looks.gd`.
- **Icon and header.** The slate as a photograph, painted over exact board layouts (`art/make_guides.py`), because a picture generator left alone draws lines through the middle where the board has none. See `art/README.md`. No text in the icon.

## Motion and sound
A placed stone drops in, a moved stone slides (0.34 s), a taken stone fades under an orange cross, with a short hold between the steps of a turn. With Reduce motion the steps still come one at a time but nothing slides. Sounds are the shared CC0 set (`assets/sfx/CREDITS.txt`); sound and vibration can be switched off.

## Copy voice
Plain and short, like someone explaining across the board. "Mill! Take a stone with a dashed ring." "Too far. A stone moves one step along a line."

## Hint
Shows the step on the board first; "?" gives the reason. The reason is one of six sentences. Four are tied to a fact the code checks on the board (closes a mill; blocks a mill they could close next turn; makes two on a line with the third point empty; breaks up their two). The other two say only that the computer looked ahead and found no better step, or no better stone to take. The hint follows the search, so now and then it prefers another step to a mill you could close at once. `tests/test_ai.gd › _hints_are_true` checks them.

## Mill problems
48 small positions in the Menu, in four chapters of twelve: Placing, Moving, Flying, Three turns. **Why:** the game is won by making two threats at once, and a board does not teach that.
- **Meaning.** You are pale and move first; flying is always on. "Close a mill within N turns" means: whatever the other side replies, its own mills and takes included, you can close a mill on your Nth turn at the latest, and not sooner. Exactly one first step does it; on later turns every step that keeps the promise is accepted.
- **A wrong step** is answered with the reply that stops you, marked on the slate like any other turn, and the status line says so. Undo takes it back. Nothing is counted or lost.
- **Hint** shows a step that works; its reason under "?" is a fact the solver has checked. A problem solved with a hint is ticked like any other.
- **Any problem can be opened at any time.** A tick marks the solved ones. The game you left waits unchanged, and a restart comes back to the same problem and step.
- **Made by** `tools/make_problems.py` (own seeded generator, none taken from a book, site or app). `scripts/problems.gd` holds the positions and the solver. `tests/test_problems.gd` checks each one with a separate brute force: solvable in N, not in N-1, one first step, no two alike under the 16 symmetries of the board.
- **Order** within a chapter: by the number of tempting first steps (they threaten a mill but can be stopped), then by the number of legal steps. Whether that order feels right to a person: **not tested**.

## Undo, save, tally
- Undo against the computer goes back to just before your last turn, with your take and the reply. With two players it goes back one step. Not after the game has ended.
- Every step is saved. A restart resumes the game in any phase, also with a mill waiting for its take, and also if the app was closed during the computer's turn.
- With no sheet open, Android's Back saves and leaves; with one open it closes that sheet first.
- Finished games are counted per opponent (played, won, drawn) and for two players as a count. A copy of the game and the tally can be put on the clipboard as readable text and brought back, with the solved problems, sound, vibration, text size and contrast.

## Return nudges
**Not in the build.** The trigger rules and two banks of 20 lines exist in `scripts/nudges.gd` and pass `test_scene.gd › _nudge_rules`, but there is no native notification bridge, so nothing is ever asked or sent and the switch stays hidden. The lines were written by the building agent and **have not been read by a person**, which AGENTS.md requires before any may be sent. Idea, for later: the line speaks from the real state of the slate (a game left open, or a loss when the computer was down to four stones or fewer).

## Review request
The shared rule (three finished games on three days, one request per version, 120 days apart) asks Apple's or Google's own review dialog through `addons/foundry_review`, only after the result sheet is closed. Problems do not count towards it. **The dialog itself has not been seen on a device.**

## Screen readers
Every point is a button named by ring and place, what is on it and what you may do, for example "outer ring, top left, empty, you may place here". The status line is a polite live region and its description lists both sides' stones and the other side's last turn in words. **Not tried with VoiceOver or TalkBack.**

## Data
No account, no ads, no purchases, no online play. The game is saved on the device only. Builds that carry the configuration send the shared anonymous usage statistics (app opens, sessions, active days); the switch is in the menu. The server works out a country from the request. The privacy manifest in `export_presets.cfg` declares exactly that: Product Interaction, Coarse Location and Device ID, not linked, no tracking. The Menu links the privacy policy and the support page.

## Not doing
Online play, accounts, ads, purchases, chat, user content, a timer, streaks, variants (Three, Six or Twelve Men's Morris, Lasker), a move list to scroll, an analysis board.
