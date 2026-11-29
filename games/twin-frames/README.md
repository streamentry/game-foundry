# Twin Frames: two exposures, one coordinate

**Merge-grid variant GF-102**, Godot 4.7.2 prototype. Slug `twin-frames`, working title (not trademark-cleared).

## Game

Two 4x4 frames, A above B, hold light tiers 1 to 8. A swipe slides both frames the same way; equal tiles in one frame bump rather than merge. Tap a square where A and B hold the same tier to expose it: the stronger frame climbs one tier there, the weaker frame loses that tile and its lowest orthogonal neighbour. Exposing costs no move. The game ends when no swipe changes a frame and no pair matches.

Controls: swipe (40 px minimum), the Up/Left/Down/Right buttons, arrow keys or WASD, and tap for expose. Undo is unlimited. Restart asks for confirmation. Reduce motion and the How to play panel are under the How to play button.

## Run and test

```bash
G=/Volumes/SSD/godot-4.7.2/Godot.app/Contents/MacOS/Godot
$G --headless --path games/twin-frames --editor --import --quit
$G --headless --path games/twin-frames --script res://tests/test_rules.gd
$G --headless --path games/twin-frames --script res://tests/test_progress.gd
$G --headless --path games/twin-frames --script res://tests/test_scene.gd
$G --headless --path games/twin-frames --script res://tests/test_safe_area.gd
$G --headless --path games/twin-frames --script res://tests/test_sim.gd
```

Regenerate the icon with `python3 games/twin-frames/tools/make_icon.py` (Pillow).

## Status

- Last run: `test_rules` 71 checks, 0 failures; `test_progress` 33 checks, 0 failures; `test_scene` 15 checks, 0 failures; `test_safe_area` 7 checks, 0 failures; `test_sim` 34,599 checks, 0 failures.
- Simulation (200 seeded games, expose-first policy): median 30.0 moves, mean 38.6, range 27 to 61. The spec parks a variant whose median is under 30, so this sits exactly on the line.
- Not verified: on-device rendering, touch feel, and screenshots. The headless runs cannot draw the UI.

## Research status

Prototype. **Age fit not validated** (no adults aged 40+ have played it). **Demand unknown.** No search, retention or virality data exists. The five-player falsification test in the spec has not been run.

## Strongest criticism

The rule is easy to state, but its strategic depth is unproven. The sim's median of 30 moves is at the park threshold, and the corner-avoidance claim is a hypothesis: the expose-first policy may win on matches alone, and a human who watches for pairs may not need any frame-level planning. The tile names and glyphs are original, but a two-grid merge is a familiar genre, so differentiation rests on one rule that players must actually notice.
