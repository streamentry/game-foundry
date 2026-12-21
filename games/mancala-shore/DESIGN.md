# Mancala Shore — design system

> **Telemetry:** Configured native releases send minimal first-party usage statistics (such as app opens, sessions and active days) to count monthly active installs (a proxy for MAU). Collection is on by default with a Settings off switch; builds without telemetry configuration, Web exports and forks send nothing. No user content is sent. See [Game Foundry telemetry policy](../../docs/TELEMETRY.md).

Build with [the new-title brief](../../docs/briefs/new-title-build-brief.md). Store name **Mancala Shore**; bundle `com.streamentry.mancalashore`.

## Why this game exists
Desk screen 2026-12-03: U.S. "mancala" results are thin (leader 37,001 ratings; 54,605 ratings across the top ten). Hypothesis: a tactile, calm, readable Kalah with a fair computer opponent and a "where will it land" preview. Small field; demand unproven.

## Fantasy & context
A driftwood board on a sea wall at golden hour; sea-glass stones; tide sounds kept tiny. Adult, tactile, unhurried.

## Rules (Kalah, implement exactly)
- Board: 14 ints. Indices 0–5 = your pits (left→right along the bottom), 6 = your store (right), 7–12 = opponent pits (right→left along the top), 13 = opponent store (left). Start: 4 stones per pit (setting "Stones per pit": 4 classic or 3 quick), stores empty.
- A move picks one of the mover's non-empty pits, lifts all its stones and sows one per pit counter-clockwise (increasing index, wrapping at 14), **skipping the opponent's store**.
- Last stone in the mover's own store → the mover moves again.
- Last stone in an **empty pit on the mover's own side** and the directly opposite pit (`12 - i`) holds stones → both that stone and the opposite stones go to the mover's store. If the opposite pit is empty, nothing is captured.
- The game ends when, after a move, either side's six pits are all empty. Each player then adds the stones remaining on their own side to their own store. Most stones wins; equal is a draw.
- `rules.gd` API (minimum): `start(stones:int) -> Array`, `legal(board, side) -> Array`, `sow(board, side, pit) -> Dictionary` (`board`, `extra_turn`, `captured`, `last`, `path` of visited indices — never mutate the input), `game_over(board) -> bool`, `finish(board) -> Array`, `landing(board, side, pit) -> int`.

## Opponents (`ai.gd`)
Alpha-beta minimax where an extra turn keeps the same side to move; evaluation = store difference (+ small term for stones on own side). Three neighbours: **Ines** (gentle: depth 1, then random among moves within 1 stone of the best, seeded), **Tomas** (steady: depth 5), **Odile** (sharp: depth 9). Budget: stop deepening at 40,000 nodes or 250 ms; return the last completed depth's best move.

## Two players on one phone
Menu → Next game: opponent → **Two players · one phone** (opponent index 3, `main.gd` `TWO`). No computer moves: Player 1 owns the bottom row (pits 0–5, store 6) and Player 2 the top row (pits 7–12, store 13), and whoever is to move taps. Captions, narration and the undo line name "Player 1" or "Player 2"; the header reads "Two players". Results do not touch the neighbour records; the result card offers Play again only. Undo takes back one move and gives the turn back to the side that made it.

## First 30 seconds
Opens on the board vs Ines, your move. Coach: (1) "Tap one of your pits along the bottom." (2) "Stones drop one by one to the right. Land in your store to go again." (3) "Land in an empty pit on your side to capture the stones across." "Show where the last stone lands" is on by default for the first game: first tap previews (landing pit ringed, path dotted), second tap sows; a setting turns this into one-tap sowing.

## Core loop & pacing
Tap pit → (preview) → sow animation stone-by-stone (90 ms per stone, 0 in headless/reduced motion) → captures/extra turn announced in words → opponent plays back the same way. Undo takes back your move and the reply; the undo history (up to 40 moves) is saved, so it survives closing the app. Hint rings Odile's best move, dots its path with FOAM dashes and hollow circles (the landing preview uses SUN and filled dots), and says why in one line: an extra turn, a capture of N, or where the last stone lands.

## Visual system
| Token | Hex | Use | Contrast |
|---|---|---|---|
| `TIDE` | `#1D5C63` | page background + `Look.grain(#000, .06)` | SHELL 6.6:1 |
| `TIDE_DEEP` | `#14454B` | panels, sheets | SHELL 9.2:1 |
| `SHELL` | `#F6EEDC` | primary text | |
| `FOAM` | `#CFE6E2` | secondary text | 5.8:1 on TIDE |
| `DRIFTWOOD` | `#C9A77C` | board body (grain drawn) | BARK 7.2:1 |
| `SAND` | `#E7D3AE` | pit wells, panels on board | BARK 11.0:1 |
| `BARK` | `#2B1E14` | stone counts, text on wood | |
| `SUN` | `#F2C66D` | primary keys (BARK text 10.1:1), preview ring, highlight text on TIDE 4.7:1 (bold ≥18 px only) | |
Stones: sea-glass discs in 5 soft tints with a highlight, drawn up to 12 per pit then a heap; **every pit and store always shows its count as a number** (≥20 px BARK on SAND). Your side is labelled "Your pits"; the opponent's "Ines's pits".

**Type:** Lora (display: title, store counts, results; `Look.font` 600–700) + Manrope (UI 600/500).

**Layout (portrait):** header "Mancala Shore" + Menu; opponent plaque; the board drawn **horizontally across the width** (two rows of six pits ≥48 px, stores at the ends); in portrait the board is a wide panel near the vertical centre; your plaque; action row Undo · Hint · New game; narration line ("You captured 5." "Again — your last stone reached your store.").

## Motion language
Stones hop pit to pit with a tiny drop (`pop` per landing); capture: the stones across slide to the store along a wave arc — **signature moment** "The tide turns" text + `sweep` on captures of 6 or more; extra turn: store glows SUN briefly + "Again"; win: tide sweep across the board, summary card "You won 29 to 19 against Tomas" with **Play again** primary. Reduced motion: instant counts.

## Board marks (2026-12-04)
| Mark | Shape | Colour | Shown | Cleared |
|---|---|---|---|---|
| Landing preview | thick single ring + filled dots | SUN | first tap with preview on | sow, other tap |
| Hint | single ring + dashed path, hollow dots | FOAM | Hint | any tap, undo, new game |
| Computer lifted here | notched ring (four arcs) | FOAM | after the computer's move | your next tap, undo, new game |
| Computer's last stone | hollow diamond in the upper well | BARK | after the computer's move (pits only) | same |
| Capture | sun ring edged in bark | SUN + BARK | after any capture (yours stays through a reply without a capture) | your next tap, undo, new game |
Every mark differs by shape, not only colour. Marks are static drawings, so reduced motion shows them unchanged. Any capture pulses the capturing store; six or more keeps the sweep.

## Accessibility
Pits are Buttons named "Your pit 3, 5 stones" / "Your store, 12 stones". Counts always as numbers. Preview mode makes outcomes visible before committing. No timer.

## Copy voice
Seaside calm: "Odile captured 4." "Your turn." Never "GAME OVER".

## Records
Per neighbour: wins, losses, draws; biggest winning margin. The result card adds a recap line for your game ("Your best capture: 7 · Extra turns: 4", or "No captures or extra turns this time."), saved with the game and rolled back by undo. After a win against Ines or Tomas it offers a secondary "Play Tomas next" / "Play Odile next" key under Play again. The Menu calls the 4/3 setting "stones per pit".

## Events (definitions only; not recorded or sent)

`game_start(opponent, stones)`, `move(side, pit, captured, extra_turn)`, `hint_used`, `undo`, `game_end(winner, my_store, their_store, best_capture, extra_turns)`, `play_next(opponent)`. no third-party analytics SDK is present; these names exist so any future, consented measurement uses one vocabulary.

## QA modes
`mid` (after 4 moves of a seeded game), `win`, `menu`, `capture` (a capture just made, narration visible), `preview` (a previewed pit with its path).

## Icon
Tide-teal field, a curved driftwood board section with two pits of sea-glass stones and one stone mid-air.

## Not doing
No online play, ads, coins, timers, streaks; no other app names. Do not claim any cultural or historical facts in copy beyond "a classic sowing game".

## Open validation
Demand unproven (thin field). Age fit not validated.
