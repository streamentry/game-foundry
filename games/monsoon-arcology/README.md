# Monsoon Arcology (GF-110)

**Working title, trademark clearance not run.** Prototype of spec section 3.10 in `docs/ideas/merge-grid-variants-2026-11-29.md`. Slug `monsoon-arcology`. The public name is not cleared, and the store name in `export_presets.cfg` is provisional.

## What it is

A turn-based sliding merge on a 4 by 4 board. Plants grow from Seed to Living City (tier 11), Water slides beside them, and the climate rewrites the rules every 15 changing moves: Temperate, Heatwave, Monsoon and Solar Bloom. Reaching an Arcology (tier 10) sets the win flag. Play can continue afterwards. Nothing moves unless the player moves: no timer, no account, no ads, no network.

## Run

```bash
G=/Volumes/SSD/godot-4.7.2/Godot.app/Contents/MacOS/Godot
$G --headless --path games/monsoon-arcology --editor --import --quit
$G --headless --path games/monsoon-arcology --script res://tests/test_rules.gd
$G --headless --path games/monsoon-arcology --script res://tests/test_progress.gd
$G --headless --path games/monsoon-arcology --script res://tests/test_scene.gd
$G --headless --path games/monsoon-arcology --script res://tests/test_safe_area.gd
$G --headless --path games/monsoon-arcology --script res://tests/test_sim.gd
```

Open `project.godot` in Godot 4.7.2 and press F5 to play. Regenerate the icon with `python3 tools/make_icon.py`.

Last run (headless, Godot 4.7.2): rules 76 checks, progress 21, scene 22, safe area 7, sim 3 (200 games). All 0 failures.

## Simulation (random policy, 200 seeded games)

Random legal-or-no-op swipes, capped at 2000 changing moves per game.

- Median changing moves: 64 (min 37, max 128). The stop rule in the spec parks a variant below a median of 30, so this passes that gate.
- Game over: 200 of 200. An Arcology was reached in 0 games.
- Best tier: tier 4: 14, tier 5: 41, tier 6: 46, tier 7: 91, tier 8: 7, tier 9: 1.
- All four seasons were reached.

The sim uses random play, not a skilled policy. The Arcology is out of reach for random play, which is a design question for humans, not a verified difficulty.

## Research status

- Prototype. Age fit not validated. Demand unknown. Search demand, retention, virality: all `unknown`.
- No adult 40+ playtest has been run. The shared falsification test in the spec (5 players, 3 of 5 must explain the rule) is still open.

## Strongest criticism

Each season punishes one habit, but the rules are still a fixed cycle that a player can memorise after one loop. The forecast turns that cycle into a checklist rather than a surprise. The claim "a fixed pattern fails within 15 moves" is a hypothesis; nothing in this build tests it with real players. The art and the name are placeholders that look more like a generic growth game than a distinctive world.

## Files

- `scripts/rules.gd`: pure rules (slide, merge, wilt, crush, spawn, validation). No Node access.
- `scripts/climate.gd`: pure season schedule, forecast, spawn odds.
- `scripts/progress.gd`: `user://monsoon-arcology_v1.json`, atomic write, strict validation.
- `scripts/main.gd`, `scenes/main.tscn`: UI. `scripts/tile_view.gd`, `scripts/season_icon.gd`: drawn tiles and season emblems.
- `scripts/safe_area.gd`: vendored unchanged from `games/sliding-tiles`.
- `tests/`: headless suites. `tests/board_text.gd` holds text-board helpers.
- `DESIGN.md`: product and visual specification.
