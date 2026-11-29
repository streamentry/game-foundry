# Spark & Ore (GF-106)

Turn-based elemental sliding-merge prototype. Tiles react instead of only adding up.
Standalone Godot 4.7.2 project, GDScript, GL Compatibility, portrait 414x896.

## Run and test

```sh
G=/Volumes/SSD/godot-4.7.2/Godot.app/Contents/MacOS/Godot
$G --path games/spark-and-ore            # play in the editor/runner
$G --headless --path games/spark-and-ore --editor --import --quit
$G --headless --path games/spark-and-ore --script res://tests/test_rules.gd
$G --headless --path games/spark-and-ore --script res://tests/test_progress.gd
$G --headless --path games/spark-and-ore --script res://tests/test_scene.gd
$G --headless --path games/spark-and-ore --script res://tests/test_safe_area.gd
$G --headless --path games/spark-and-ore --script res://tests/test_sim.gd
python3 games/spark-and-ore/tools/make_icon.py   # redraw icon.png
```

## Layout

- `scripts/rules.gd`: pure rules (`new_game`, `apply_move`, `resolve`, `spawn`, `validated`). No Node access.
- `scripts/reactions.gd`: element table, reaction pairs, forge ladder, values, glyphs, rule text.
- `scripts/progress.gd`: `user://spark-and-ore_v1.json`, atomic temp-and-rename, validated load, best score.
- `scripts/main.gd` + `scenes/main.tscn`: UI built in code. `scripts/safe_area.gd` is vendored unchanged from `games/sliding-tiles`.

## Research status

- Prototype. **Age fit not validated** (no adults 40+ have played it yet).
- Search demand: **unknown**, not measured. Retention and sharing: **unknown**.
- Trademark clearance of "Spark & Ore": **not run**.
- Simulation only (200 seeded random-policy games, `test_sim.gd`): median run about 39 moves, which is above the 30-move stop rule. This says nothing about human play.

## Strongest criticism

The new rule is a reaction table on top of a familiar slide-and-merge loop. A player can win by memorising the table and avoiding the Lodestone. The Lodestone's pull and the fixed-wall treatment of pulled metal are the most complex part and the least explained. Playtest is the only test that matters here.

## Ambiguities resolved (see DESIGN.md for the full list)

Board size 4x4. Lodestone pulls along the swipe axis only. Pulled Iron/Steel act as walls and never react during that slide.
