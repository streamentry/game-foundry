# Monsoon Arcology (GF-110)

> **Telemetry:** Configured native releases send minimal first-party usage statistics (such as app opens, sessions and active days) to count monthly active installs (a proxy for MAU). Collection is on by default with a Settings off switch; builds without telemetry configuration, Web exports and forks send nothing. No user content is sent. See [Game Foundry telemetry policy](../../docs/TELEMETRY.md).

**Working title, trademark clearance not run.** Prototype of spec section 3.10 in `docs/ideas/merge-grid-variants-2026-11-29.md`. Slug `monsoon-arcology`. The public name is not cleared, and the store name in `export_presets.cfg` is provisional.

## What it is

A turn-based sliding merge on a 4 by 4 board. Plants grow from Seed to Living City (tier 11), Water slides beside them, and the climate rewrites the rules every 15 changing moves: Temperate, Heatwave, Monsoon and Solar Bloom. Reaching an Arcology (tier 10) sets the win flag. Play can continue afterwards. Nothing moves unless the player moves: no timer, no account, no ads, no connection needed to play.

## Run

```bash
G=/Volumes/SSD/godot-4.7.2/Godot.app/Contents/MacOS/Godot
$G --headless --path games/monsoon-arcology --editor --import --quit
for t in test_rules test_progress test_scene test_safe_area test_sim test_touch test_glyphs test_access test_autoplay test_greedy_sim test_hint test_risk test_contrast test_journal; do
  $G --headless --path games/monsoon-arcology --script res://tests/$t.gd || echo "FAILED $t"
done
```

Layout capture (windowed, not headless). It writes 20 PNGs to `docs/screenshots/` and prints `QA_LAYOUT_DONE shots=20 issues=0`:

```bash
$G --path games/monsoon-arcology --script res://tools/qa_capture.gd -- --out=$PWD/games/monsoon-arcology/docs/screenshots
python3 tools/qa_contact_sheet.py games/monsoon-arcology/docs/screenshots /tmp/monsoon-arcology_t100.png t100
python3 tools/qa_contact_sheet.py games/monsoon-arcology/docs/screenshots /tmp/monsoon-arcology_t150.png t150
```

iOS Simulator autoplay (debug build only, `QA_AUTOPLAY=N` makes N changing moves with real touch swipes and writes `user://qa_autoplay_done.txt`):

```bash
tools/godot_ios_sim_check.sh monsoon-arcology
```

Not yet run for this build: a simulator and a real-device run are still pending.

Open `project.godot` in Godot 4.7.2 and press F5 to play. Regenerate the icon with `python3 tools/make_icon.py`. Regenerate the store view with `python3 tools/store_catalog/store_docs.py monsoon-arcology`.

Last run (headless, Godot 4.7.2, 2026-12-04): rules 76 checks, progress 34, scene 28, safe area 7, touch 10, glyphs 85, access 116, autoplay 12, sim 3, greedy sim 102960, hint 1765, risk 21, contrast 50, journal 35. All 0 failures. Layout capture: `QA_LAYOUT_DONE shots=20 issues=0`.

## Simulation (200 seeded games, same seeds in both policies)

Seeds are `game_index * 7919 + 17`. Moves are changing moves, capped at 2000.

- Random policy (`test_sim.gd`, `test_greedy_sim.gd`): median 64 changing moves (min 37, max 128). Game over 200 of 200. An Arcology was reached in 0 games.
- Greedy one-ply policy (`test_greedy_sim.gd`): median 106 changing moves (min 52, max 277). Game over 200 of 200. An Arcology was reached in 0 games.
- Greedy score: points gained + 10 × empty cells − 1000 if game over + 3 × highest tier on the board. Look-ahead is optimistic: it sees the seeded spawn. Ties go up, left, right, down.
- Best tiers (random): tier 4: 14, tier 5: 41, tier 6: 46, tier 7: 91, tier 8: 7, tier 9: 1. All four seasons are reached.

Neither policy is a skilled player. The Arcology is out of reach for both, which is a design question for humans, not a verified difficulty.

## Text size, touch and accessibility

- Text size control: 100, 125 or 150 percent, saved on the device. Tile names stop scaling at 125 percent (see DESIGN.md).
- A drag that starts on the board never scrolls the page. Tests inject real touch events and check the board moves and the page does not.
- Every button and board cell has a screen-reader name that updates after each move.
- No sound, haptics or timers; first-party usage telemetry only (app opens, sessions, active days; switch in Settings).

## Research status

- Prototype. Age fit not validated. Demand unknown. Search demand, retention, virality: all `unknown`.
- No adult 40+ playtest has been run. The shared falsification test in the spec (5 players, 3 of 5 must explain the rule) is still open.

## Strongest criticism

Each season punishes one habit, but the rules are still a fixed cycle that a player can memorise after one loop. The forecast turns that cycle into a checklist rather than a surprise. The claim "a fixed pattern fails within 15 moves" is a hypothesis; nothing in this build tests it with real players. The art and the name are placeholders that look more like a generic growth game than a distinctive world.

## Files

- `scripts/rules.gd`: pure rules (slide, merge, wilt, crush, spawn, validation). No Node access.
- `scripts/climate.gd`: pure season schedule, forecast, spawn odds.
- `scripts/progress.gd`: `user://monsoon-arcology_v1.json`, atomic write, strict validation.
- `scripts/hint.gd`: pure Tip (one move, no spawn, no RNG). `scripts/journal.gd`: pure growth journal. `scripts/bloom.gd`: drawn first-growth bloom.
- `scripts/main.gd`, `scenes/main.tscn`: UI. `scripts/tile_view.gd`, `scripts/season_icon.gd`: drawn tiles and season emblems.
- `scripts/safe_area.gd`: vendored unchanged from `games/sliding-tiles`.
- `scripts/main.gd` also holds the QA hooks `qa_reset`, `qa_set_text_scale`, `qa_play_moves` and the debug autoplay.
- `tests/`: headless suites. `tests/board_text.gd` holds text-board helpers.
- `tools/qa_capture.gd`: layout audit, vendored unchanged from `tools/` at the repo root.
- `docs/`: QA checklist, store draft (`docs/store/`), and 20 layout screenshots. `docs/.gdignore` keeps Godot from importing them.
- `DESIGN.md`: product and visual specification.
