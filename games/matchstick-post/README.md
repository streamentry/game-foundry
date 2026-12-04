# Matchstick Post: Math Puzzle

Independent Godot 4.7.2 research playtest. Tap an occupied match, then an empty seven-segment digit slot. Rotation allowed; +/− and = never move. Every valid equation counts. Discover all distinct corrected equations, resetting the original between attempts. Optional large named segment buttons provide an alternative to precision taps. Hint, practice, UTC daily rotation (28 fixtures, then repeats), local completion and text preference, unsolved clipboard challenge. No ads, timers, purchases, account or network.

Open project.godot and press F5. From repo root:

    python3 games/matchstick-post/tests/check_content.py
    godot --headless --path games/matchstick-post --editor --import --quit
    godot --headless --path games/matchstick-post --script res://tests/test_rules.gd
    godot --headless --path games/matchstick-post --script res://tests/test_scene.gd

Include content/puzzles.json if exporting later. SVG is placeholder art. English UI; arithmetic is language-independent. Physical devices, text scale, safe areas, touch accuracy, clipboard, persistence across OS versions, accessibility, difficulty and player age fit remain unverified. No production/release authorization.

[Research](../../docs/research/matchstick-post-opportunity-2026-12-03.md) · [Design](DESIGN.md) · [Store](STORE.md)
