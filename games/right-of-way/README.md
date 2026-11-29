# Right of Way (GF-108)

A turn-based sliding merge prototype in Godot 4.7.2. Every vehicle has one axis: H moves left and right, V moves up and down, and Free moves both ways. A vehicle off its axis is a wall for that swipe. Original rules, names and art. Working title only, not cleared for store use.

**Research status:** prototype, age fit not validated, demand unknown. No search demand, retention or adult 40+ playtest data exists yet. The falsification test in `docs/ideas/merge-grid-variants-2026-11-29.md` section 0 has not been run.

## Run

Open `games/right-of-way/project.godot` in Godot 4.7.2 and press F5, or:

```bash
G=/Volumes/SSD/godot-4.7.2/Godot.app/Contents/MacOS/Godot
$G --path games/right-of-way
```

Input: swipe on the board (40 px minimum), the four arrow buttons, arrow keys or WASD. Undo, Restart (asks first), How to play and Reduce motion are on the main screen.

## Test

```bash
G=/Volumes/SSD/godot-4.7.2/Godot.app/Contents/MacOS/Godot
$G --headless --path games/right-of-way --editor --import --quit
$G --headless --path games/right-of-way --script res://tests/test_rules.gd
$G --headless --path games/right-of-way --script res://tests/test_progress.gd
$G --headless --path games/right-of-way --script res://tests/test_scene.gd
$G --headless --path games/right-of-way --script res://tests/test_safe_area.gd
$G --headless --path games/right-of-way --script res://tests/test_sim.gd
```

Each script prints `<Name>: N checks, M failures` and exits 0 or 1. `test_sim.gd` plays 200 seeded random games and prints the median run length.

Regenerate the icon set with `python3 games/right-of-way/tools/make_icon.py` (needs Pillow).

## Layout

- `scripts/rules.gd`: pure rules, static functions, immutable `apply_move`.
- `scripts/progress.gd`: `user://right-of-way_v1.json`, atomic save, strict validation, best score.
- `scripts/main.gd` and `scripts/cell_view.gd`: UI built in code, input routing and cues.
- `scripts/palette.gd`: the night-street palette.
- `scripts/safe_area.gd`: vendored unchanged from `games/sliding-tiles`.

## Strongest criticism

The axis rule adds friction, not a new decision. In the seeded random simulation, about 97 percent of changing swipes (10,341 of roughly 10,620 across 200 games) left at least one tile stuck. Players may read that as a bug rather than a puzzle, and the blocked cue may become noise once it is common. Random play is not skilled play, so the median of 51 moves says little about human runs. The genre is also well worn, so the only differentiator is this one rule, which needs the five-player test to confirm it is readable.

## What is not verified

- Touch behaviour on a real phone, including swipes that start on the board inside the root scroll.
- Visual review on a physical device. Desktop windowed renders were checked; they are not device evidence.
- Accessibility with the 40+ audience, VoiceOver, and text scaling.
- Export. The iOS and Android presets copy the reference settings. The provisioning profile UUID was cleared because it belonged to another app. No export was run.
