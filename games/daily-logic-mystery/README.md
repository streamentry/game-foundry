# Daily Logic Mystery

Original Godot 4.7.2 offline engineering playtest. No ads, account, network or store release.

## Play
Twelve original mini-cases. Assign each of three people one distinct item from each category. Read the clues, tap choices, undo, and solve only when all clues agree. Daily case cycles by UTC date. Current case and selections save locally.

## Run
```bash
godot --headless --path games/daily-logic-mystery --editor --import --quit
godot --headless --path games/daily-logic-mystery --script res://tests/test_rules.gd
godot --headless --path games/daily-logic-mystery --script res://tests/test_scene.gd
godot --path games/daily-logic-mystery
```

## Scope and validation
All 36 possible assignments enumerated per case. Small association puzzles, not a full detective narrative; difficulty and storytelling untested.

See [10K MAU research](../../docs/research/ten-niche-games-10k-mau-2026-12-01.md). Device, age-40+ playtests, accessibility, distribution and retention are unverified; no production or release approval.
