# Mancala Shore

A calm sowing game on a driftwood board, for adults 40 and over. You play Kalah-style
sowing (a classic mancala variant) against one of three computer neighbours: **Ines**
(gentle), **Tomas** (steady) or **Odile** (sharp). Store name "Mancala Shore"; bundle
`com.streamentry.mancalashore`. Design spec: [DESIGN.md](DESIGN.md).

Status: Engineering build. Not submitted to any store; age fit not validated.

## Rules (the variant implemented)

- Board: six pits and a store per side. Your pits run along the bottom left to right,
  your store is on the right; the opponent's run along the top, store on the left.
- Start with 4 stones per pit (classic) or 3 (quick); both stores are empty.
- Tap a pit with stones to lift them. Sow one stone per pit counter-clockwise, skipping
  the opponent's store.
- Last stone in your own store: you move again.
- Last stone alone in an empty pit on your side: that stone and the stones opposite it
  go to your store. If the opposite pit is empty, nothing is captured.
- When either side's six pits are empty, the other side's remaining stones go to its
  owner. Most stones in the store wins; equal stores are a draw.

## Play options

- Landing preview (on for your first game, then off unless you change it): the first tap
  rings where the last stone lands and dots its path; the second tap sows. Turn it off in
  the Menu for one-tap sowing.
- Undo takes back your move and the reply. Up to 40 moves of undo are saved with the game.
- Hint rings Odile's best move for the current position, dots its path and says why in one line.
- Records per neighbour: wins, losses, draws, and the biggest win.
- Menu: Reduce motion, Sound, Vibration, Larger text, High contrast, pit count and
  opponent (applied from the next game), how to play, and replay tips.

## Computer neighbours (scripts/ai.gd)

Alpha-beta search where an extra turn keeps the same side to move. Evaluation is the
store difference plus a small term for stones on each side.

- Ines: depth 1, then a seeded pick among moves within one stone of the best.
- Tomas: depth 5.
- Odile: depth 9.

Deepening stops at 40,000 nodes or 250 ms, and the last completed depth's move is used.
Tests disable the clock so seeded games replay exactly.

## Files

- `scripts/rules.gd`: pure Kalah rules (no nodes, no randomness).
- `scripts/ai.gd`: the three neighbours.
- `scripts/board.gd`: the driftwood board view (pits, stores, preview and hint overlays).
- `scripts/main.gd`: game flow, playback, persistence, narration.
- `scripts/sheets.gd`: Menu and result card. `scripts/qa.gd`: QA states.
- `scripts/save_file.gd`: the version 1 save file.
- `scripts/palette.gd`: tokens and copy. `scripts/kit/`: vendored parlor kit (do not edit).
- `art/make_icon.py`: writes `icon.png`, `icon_fg.png` and `icon_bg.png`.

## Save

`user://playtest_v1.json`, version 1, written atomically. A corrupt or malformed save
loads as a fresh game.

## Run and test

From the repository root:

```bash
tools/run_game_tests.sh games/mancala-shore
```

Single test: `Godot --headless --path games/mancala-shore --script res://tests/test_rules.gd`.
Captures: `tools/qa_shot.gd` with modes `launch`, `mid`, `win`, `menu`, `capture`,
`preview`.

Simulation: 300 seeded Ines vs Tomas games alternate who starts; each ends within 300
moves, conserves stones and plays only legal moves.

## Not done

No online play, ads, coins, timers or streaks. No device testing, age-fit testing or store
submission has been done.
