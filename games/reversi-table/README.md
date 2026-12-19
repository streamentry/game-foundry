# Reversi Table

Reversi for a phone: an 8 x 8 walnut-and-felt table, bone and ink discs that flip with a soft click, and three computer neighbours (Iris, Marek and Odile) or a second person on the same phone. Offline, no ads, no account.

Engineering build. Not submitted to any store; age fit not validated.

## Rules (the documented variant)

- Four-disc start, passes allowed. Discs sit on d4, e4, d5 and e5 of an 8 x 8 board; Ink moves first and plays from the bottom.
- A legal move places one of your discs so that a run of the other side's discs lies between it and one of your discs in a straight line. Every such run is flipped.
- If the side to move has no legal move, it passes and the other side moves again. The game never skips a move silently: a "No move — passes" banner appears and the status line says who passed. A player with a legal move cannot pass.
- The game ends when neither side can move. More discs wins; equal counts are a draw.

## Play

Tap a dotted cell to place a disc. Trapped discs flip outward from the placed disc, one ring at a time. A computer reply comes after a short pause, and its flips replay the same way. Undo takes back your move and the reply, back to your last turn. Hint shows a good move as a ring with the flips drawn as arrows; the one-sentence reason is under "Why?" in the help sheet.

The round "?" button in the header opens the help sheet from any play screen: the rules in three steps, a key for every mark on the board, and "Why?" for the last hint. Closing it returns focus to where it was.

Two players on one phone: choose "Two players · one phone" in the Menu (it applies to the next game). Ink and Bone take turns tapping the same board and the computer does not move. No records are kept in this mode.

The Menu has the neighbour choice, the legal-move and hint-arrow settings, sound, haptics, larger text, high contrast, Reduce motion, the two-player mode, How to play, and "Share anonymous usage statistics" (on by default; switch it off there).

Save and resume: a game in progress is written to `user://playtest_v1.json`. A corrupt or old save starts a fresh game.

## Run and test

From the repository root:

```bash
tools/run_game_tests.sh games/reversi-table
```

Godot 4.7.2 is at `/Volumes/SSD/godot-4.7.2/Godot.app/Contents/MacOS/Godot`. To open the project directly:

```bash
G=/Volumes/SSD/godot-4.7.2/Godot.app/Contents/MacOS/Godot
$G --path games/reversi-table
```

Icon art: `python3 art/make_icon.py` (Python 3 with Pillow) writes `icon.png`, `icon_bg.png` and `icon_fg.png` in the game root.

## Layout

- `scripts/`: pure rules and computer opponents, the board view, sheets, help sheet, save and palette.
- `scripts/kit/`: vendored feel layer (do not edit here).
- `scripts/telemetry/`: vendored usage-statistics layer, tied to the Menu switch.
- `tests/`: contrast, text size, safe area and UI sweep gates.
- `art/make_icon.py`: launcher art generator.
- `docs/store/en-US.json`: draft store copy, status "draft — owner review pending".
- `DESIGN.md`: the design and rules specification.

## Status

Engineering build. Not submitted to any store; age fit not validated. Device testing has not been done on real iOS or Android hardware.
