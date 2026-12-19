# Stickwright: Matchstick Puzzle

Research playtest for Godot 4.7.2, not release approval. Move one occupied edge to a dotted empty edge on a 3x3 cell grid. Count all complete square outlines (1x1, 2x2, 3x3), even overlapping. Each original board has one valid move under these exact rules. Tap source and destination; incorrect attempts restore the original board with feedback; hint marks the source, a second hint rings the destination; tried wrong spots are marked ×; Show squares outlines every complete square; a 24-tile shelf shows progress. Replay freely. Daily uses UTC modulo 24 (repeats); practice position, completion and larger text persist locally. Copy challenge uses a spoiler-free ASCII grid; recipients can reply without installing, but chat formatting and native clipboard are unverified. No analytics SDK, backend, ads or timers. UI English. Original icon placeholder. Update 2026-12-19: the game now also sends first-party usage telemetry (app opens, sessions, active days and a few coarse events) to our own server; it is on by default and can be turned off in Settings.

Run:
```sh
python3 games/stickwright/tests/check_content.py
godot --headless --path games/stickwright --editor --import --quit
godot --headless --path games/stickwright --script res://tests/test_rules.gd
godot --headless --path games/stickwright --script res://tests/test_scene.gd
# also: test_comfort.gd, test_safe_area.gd, test_text_size.gd
```
No native export presets; future exports must include content/puzzles.json. Real-device layout/accessibility, editorial taste, demand and referral conversion unverified. [Research](../../docs/research/stickwright-opportunity-2026-12-03.md) · [Design](DESIGN.md) · [Store draft](STORE.md).
