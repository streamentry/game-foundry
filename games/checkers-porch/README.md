# Checkers Porch

American checkers (English draughts) for a phone, played against three neighbours: June (gentle), Walt (steady) and Rosa (sharp). An evening game on a painted porch: a well-used board, a fair opponent who explains forced jumps, no ads, no account.

Engineering build. Not submitted to any store; age fit not validated.

## Rules (the documented variant)

- 8 x 8 board, 32 dark squares. You play Dark from the bottom and move first.
- Men move one diagonal square forward. Kings move one diagonal square in any direction (no flying kings).
- Jumps are required by default: capture an adjacent enemy by landing on the empty square beyond. Men capture forward only; kings capture in all four directions. Casual play (Menu, "Jumps are required" off) makes jumps optional.
- When several captures exist you may choose any of them (no majority rule).
- A multi-jump continues with the same piece and must be completed. A man that reaches the far row is crowned and its move ends there, even if a king could jump on.
- You win when the other side has no piece or no legal move.
- Draw: 80 plies in a row with no capture and no man move, or the same position with the same side to move a third time.

## Play

Tap a dark piece (the ones that can move are ringed), then tap a dotted square. Multi-jumps continue on the next tap, or by themselves when only one way on remains. Undo takes back your move and the reply. Hint shows Rosa's best move as a soft arrow and says why in one sentence. A computer reply comes after a short pause and is chosen within a budget of 25,000 nodes or 250 ms.

The Menu has Reduce motion, Sound, Vibration, Larger text, High contrast, the jumps setting, the next neighbour (applies to the next game), records per neighbour, How to play, and Replay tips.

## Run and test

From the repository root:

```bash
tools/run_game_tests.sh games/checkers-porch
```

Single suites (Godot 4.7.2):

```bash
G=/Volumes/SSD/godot-4.7.2/Godot.app/Contents/MacOS/Godot
$G --headless --path games/checkers-porch --script res://tests/test_rules.gd
$G --headless --path games/checkers-porch --script res://tests/test_scene.gd
```

`test_rules.gd` covers every rule in the list above, the computer's budget, and a 200-game seeded June-versus-Walt simulation (each game must end in a win or draw within 400 plies, with every move legal). The simulation takes a few minutes.

Screenshots for review: `tools/qa_shot.gd` with the modes `launch`, `mid`, `win`, `menu`, `crown`, `jump`, `risk`.

Icon art: `python3 art/make_icon.py` (Pillow) writes `icon.png`, `icon_bg.png` and `icon_fg.png`.

## Layout

- `scripts/rules.gd`: pure rules (moves, captures, win, draw, history). No nodes.
- `scripts/ai.gd`: pure alpha-beta negamax with iterative deepening for the three neighbours.
- `scripts/main.gd`: flow, turn handling, coach, QA hooks. `scripts/board.gd`, `piece.gd`, `marks.gd`: board view. `scripts/sheets.gd`: Menu and result sheets. `scripts/save.gd`: save file and validation. `scripts/palette.gd`: tokens and copy.
- `scripts/kit/`: vendored parlor-kit feel layer (do not edit here).
- Save file: `user://playtest_v1.json`, format `{"version": 1, "state": {...}}`, written atomically. A corrupt or old save starts a fresh game.

## Status

Engineering build. Not submitted to any store; age fit not validated. Device testing has not been done on real iOS or Android hardware.
