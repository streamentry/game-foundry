# Chess Puzzles Table — design system

> **Telemetry:** Configured native releases send minimal first-party usage statistics (such as app opens, sessions and active days) to count monthly active installs (a proxy for MAU). Collection is on by default with a Settings off switch; builds without telemetry configuration, Web exports and forks send nothing. No user content is sent. See [Game Foundry telemetry policy](../../docs/TELEMETRY.md).

Skills loaded for 1.1.0 (2026-12-27): `gamedev:puzzle`; the approach of `gamedev:game-ui-ux` as recorded in the first build. Skills loaded for the first build: `gamedev:puzzle`, `gamedev:game-ui-ux`, `gamedev:godot-ui-control`, `gamedev:game-feel`, `gamedev:godot-gdscript-headless-testing`.

## Why this game exists
Calm, offline, ad-free, untimed chess puzzles for adults 40+ who know how the pieces move: 100 problems (mate in one, mate in two, forks that win material, king and pawn endings), each with exactly one right first move. Hypothesis to test with players, not proven demand. Age fit not validated.

## Fantasy & context
A slate-grey study table at dusk, a cream and slate board, one ember-orange accent where your attention belongs.

## First 30 seconds
Opens on puzzle 1 (mate in one). Coach line advances on the real action: "Tap a piece of yours." (on picking a piece) then "Tap a dotted square to move." (on the first move). First real move: two taps. Signature moment: the mated king tips over and the move diamond ticks. No splash, streaks, timers, currency or ads.

## Core loop
Pick a piece (legal squares appear as dots, captures as rings), tap a square. Right first move in a two-move puzzle: the computer replies on its own, then you finish. A wrong move is played on the board so you see why, a one-sentence reason appears ("Check, but the king escapes."), and Retry or Undo restores the position. "Show me" plays out what the other side now does (see below). Hint lights the piece; a second Hint lights the square; "?" → "Why?" gives the one-sentence idea. Undo works everywhere, including after solving.

Puzzle kinds (the 60 mates and forks composed for this game by a position search in `dev/gen.gd`, then proved by `tests/test_rules.gd` with the solver in `scripts/rules.gd`; none comes from a book or database):
- mate1: the only move that mates.
- mate2: the only first move after which mate in one is unavoidable (and no mate in one exists).
- fork: the only first move that wins at least 3 points of material by force within three plies (search with a capture tail), beating every other move by 2+; the finish is any move that keeps the win.
- promote (30): king and pawn against king. One first move keeps the win; then you play on until the pawn is home. Any move that keeps the win is right.
- hold (10): you have the lone king. One first move keeps the draw; hold it for 3 to 8 moves, or until the pawn falls or nobody can move.
About a third of the puzzles are played as Black (the board turns to your side).

## Progress
Ten themed groups of ten in a list sheet ("Puzzles"): each puzzle shows its number, a tick if solved, a heavy outline if current. Everything is saved: current puzzle, moves made, undo history (by replay), solved set, Reduce motion. Resumes exactly.

## Visual system
| Token | Hex | Use |
| --- | --- | --- |
| SLATE | #27323D | page |
| SLATE_DEEP / SLATE_MID | #1A222B / #3A4856 | grain, badges |
| ON_SLATE | #F1EADB | text on slate |
| LIGHT / DARK square | #ECE4D2 / #758A9E | board |
| EMBER / EMBER_EDGE | #E8663C / #8F3A1C | accent: pick, hint, key button, ticks |
| GOLD | #F2C14E | last move, won piece |
| DANGER | #C23B2E | check triangle |
| INK | #1B232C | text on cream, outlines, black pieces |
| SHEET | #F4EDDC | sheets |

Type: **Literata** (variable, weight 700: title, numbers) + **Manrope** (variable, 500/800: UI), both OFL in `fonts/`. Variable weights are pinned with `Look.font`. No other catalog title uses this pairing.

Pieces are original vector shapes drawn in code (`piece_art.gd`): white = cream fill with dark outline, black = near-black fill with light outline, so sides differ by fill, not hue alone. Marks never rely on colour alone: dot = move, ring = capture, thick frame = picked piece, double frame = hint, two linked bars = kings face to face, triangle = check, tipped king = mate, diamonds = steps to go (moves, or ranks for a pawn on its way home; ticked when done), pawn with arrow = bring it home, equals sign = hold a draw, tick = solved.

## Layout
Header (title, board label "Puzzle 12 · Mate in two", round "?" 48 px, Menu), a drawn strip (who moves, goal icon, diamonds), the board (squares 44–68 px, full width of the screen, centred), one status line (≤10 words), Undo / Hint / Puzzles / Retry-or-Next docked at the bottom for thumb reach. Squares are real buttons with spoken names ("e4, white knight, you can capture here").

## Motion
| Event | Motion | Reduce motion |
| --- | --- | --- |
| Move | piece slides 0.2 s | snap |
| Computer reply | 0.55 s pause, then slide | immediate |
| Show me | one move every 0.5 to 0.85 s, about 8 s at most | same pace, pieces snap |
| Solve | confetti burst, king tips | tip only |

## Audio
Kit sounds (tap, place, error, solve). Sound and Vibration switches in Menu.

## Accessibility
16 px text floor, Larger text, High contrast, Reduce motion, 44 px+ targets, safe-area insets, no timers, undo always, "?" sheet with three drawn steps, a key to every mark and "Why?".

## Level plan (introduce → test → combine)
| Puzzles | Group | Role |
| --- | --- | --- |
| 1–10 | Mate in one: queen and rook | Introduce: one mating move, long-range pieces; |
| 11–20 | Mate in one: bishop, knight, pawn | Test: the same goal with short-range pieces, promotion and Black to move. |
| 21–30 | Mate in two: start with check | Combine: a forcing first move, then the finish. |
| 31–40 | Mate in two: a quiet first move | Aha: the key move is not a check. |
| 41–50 | Forks: the knight | New idea: win material, not mate. |
| 51–60 | Forks: bishop, rook, queen, pawn | Combine: forks by every piece. |
| 61–70 | King and pawn: run for it | New idea: count the race; the pawn moves first. |
| 71–80 | King and pawn: the king goes first | The king clears the road, 5 to 14 moves. |
| 81–90 | King and pawn: face to face | The opposition, with its mark on the board. |
| 91–100 | King and pawn: hold the draw | The same knowledge from the other side. |
Inside each ending group the order is measured: from few to many moves at which the result can be lost, in a full game against the built-in defence. The order of puzzles 1 to 60 is not measured. Solving a puzzle never gates the next; any puzzle can be opened from "Puzzles".

## Endings: known, not guessed (1.1.0)
`tools/kpk_table.py` solves all 393,216 king-and-pawn positions backwards from the promotions and packs them into `assets/endings/kpk.bin` (35 KB). `scripts/endings.gd` reads it. `tests/test_endings.gd` checks a spread of 14,403 entries against the game's own move generator. The defence holds out as long as it can and then leaves you the fewest winning answers; the attack, in a drawn position, leaves you the fewest safe ones and does not go round in circles. In six positions a queen would be stalemate and only a rook wins: the game takes the rook and says so. `tools/pick_endings.py` chose the 40 positions (one right first move, no two alike or mirrored).

**Show me.** After any wrong move the Hint button reads "Show me". It plays the answer on the board only; the puzzle, the undo history and the save do not change, and Retry, Undo or another puzzle stops it. It runs when asked, never by itself, and nothing is counted. In endings the linked bars appear whenever the kings stand face to face with one empty square between them.

## Languages (1.1.0)
39 languages, chosen by the device or in Menu, Language. Every sentence is a whole string (`i18n/ui/en.json` is the master). All translations are machine drafts, native review pending. The board, squares and strip never mirror; pages do in Arabic and Hebrew. Literata and Manrope cover Latin, Greek and Cyrillic; Chinese is bundled (Noto Sans SC and TC, cut to the characters used); other scripts come from the device.

## Daily puzzle and milestones (2026-12-15)
"Puzzles" starts with "Today · <goal>": one of the 100 puzzles picked by calendar date (`scripts/daily.gd`), the same on every device. A solved day is recorded locally; a streak forgives one missed day and is only shown as a quiet line in that sheet, never as a threat. Milestones at 10, 25, 50 and all 100 distinct puzzles appear once on the solved status line (`scripts/milestones.gd`). A group of ten with all solved shows a drawn medal beside a "10 of 10 solved" line. After a solve the status line adds the one-sentence idea ("Why"), so the pattern is learned, not only the answer.

## Local-only events (E2)
no user content is sent anywhere. The device records, in `user://`: puzzle started (current index), move made, hint asked, puzzle solved, daily solved, milestone reached. These exist only to resume play and to draw ticks and medals.

## Known limits
- Promotion always makes a queen, except in an ending where only a rook wins.
- In mates and forks the computer's reply is fixed per puzzle (the strongest defence found by the search). In endings it comes from the exact table. There is no engine for whole games.
- Endings are king and one pawn against king only; endings with more pawns cannot be proved this way in a small file.
- No return nudges and no export of progress.
- Fork puzzles are proven by a shallow material search (3 plies plus captures), not by a full engine; a stronger player could find a longer idea that also works in some puzzles.
- No castling or en passant puzzles (the rules support them).
- Not tested on a real device or with players. Age fit is not validated.
