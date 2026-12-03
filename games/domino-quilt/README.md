# Domino Quilt: Domino Puzzle

Godot 4.7.2 research playtest of traditional Dominosa. Find hidden dominoes by tapping two orthogonally adjacent numbers; every unordered pair from 0 to the maximum number must be used exactly once. Matching tags and color show placed pairs; tap a placed cell to lift it. Remaining pair inventory, undo/reset, solution-backed hint, local per-board progress and larger text are included. Daily and practice progress are independent. Copy challenge sends an unsolved text board playable on paper or in a chat, without install.

24 generated fixtures (12 compact 4x3 and 12 expanded 5x4); JS exhaustive enumeration verified exactly one solution per board before commit. Independent Python checker and Godot rules/scene tests included. Difficulty is uncalibrated; daily repeats after 24 days. English UI, no ads, backend, timers or analytics. No store submission, native export, trademark clearance, real-device visual or age-fit verification. Placeholder SVG only.

Open project.godot and F5. Run:
```sh
python3 games/domino-quilt/tests/check_content.py
GODOT=godot bash tools/run_game_tests.sh games/domino-quilt
```
Future export presets must explicitly include content/puzzles.json.
See [design](DESIGN.md), [store draft](STORE.md), [research decision](../../docs/research/domino-quilt-opportunity-2026-12-03.md).
