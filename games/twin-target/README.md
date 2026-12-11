# Twin Target: Number Puzzle

Godot 4.7.2 research playtest. One four-card hand, two different arithmetic goals. Use each card exactly once per goal, with positive integer intermediate results. Tap card, operator, card; combine until one remains. Reset for the second goal. Any legal solution works. Undo, two-step hint (stepping stone, then step), reset, Reduce motion, practice journey line, optional larger numbers, daily (UTC) and practice, local completion flags and copyable challenge. The current arithmetic move sequence is session-only. Daily rotates through 24 hands, then repeats. No ads, account, tracking, timers or native exports. English UI, arithmetic language-independent.

Open project.godot and press F5. Tests from repo root:
```
python3 games/twin-target/tests/check_content.py
godot --headless --path games/twin-target --editor --import --quit
godot --headless --path games/twin-target --script res://tests/test_rules.gd
godot --headless --path games/twin-target --script res://tests/test_scene.gd
# and every other tests/test_*.gd (hint, routes, progress, rings, grader, undo stress, text size, contrast, safe area)
```
If later exporting, explicitly include content/hands.json. Native layout/safe area, font, clipboard, accessibility, age fit, demand, difficulty and retention not validated. SVG is placeholder brand art. See [research](../../docs/research/twin-target-opportunity-2026-12-03.md), [design](DESIGN.md), [store draft](STORE.md).
