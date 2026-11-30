# Daily Fill-In

Original Godot 4.7.2 offline engineering playtest. No ads, account, network or store release.

## Play
Place four supplied five-letter words into one across and three down slots. 24 original interlocking grids. The given letter and crossings must agree; each word is used once. Select a slot, then a word. Undo, clear, restart and daily selection; local save.

## Run
```bash
godot --headless --path games/daily-fill-in --editor --import --quit
godot --headless --path games/daily-fill-in --script res://tests/test_rules.gd
godot --headless --path games/daily-fill-in --script res://tests/test_scene.gd
godot --path games/daily-fill-in
```

## Scope and validation
Small starter pack; no difficulty calibration, production dictionary or endless generator. Daily selection cycles the fixtures. Exact fixture uniqueness checked independently during construction.

See [10K MAU research](../../docs/research/ten-niche-games-10k-mau-2026-12-01.md). Device, age-40+ playtests, accessibility, distribution and retention are unverified; no production or release approval.
