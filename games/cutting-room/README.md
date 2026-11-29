# Cutting Room (GF-105)

Turn-based merge puzzle prototype. Story beats sit on a 4x4 film timeline (rows = Acts I-IV, columns = Beats 1-4). Swipe to slide beats; two neighbouring beats merge only when the recipe book pairs them, or when they are two identical base beats, which make a Montage (+5). Two Montages cut to black and both leave the board (+5). When no swipe changes the board, the run is wrapped into a poster: genre, title and a star rating.

Spec: `docs/ideas/merge-grid-variants-2026-11-29.md` section 3.5. Shared contract: section 2.

## Run and test

```bash
G=/Volumes/SSD/godot-4.7.2/Godot.app/Contents/MacOS/Godot
$G --headless --path games/cutting-room --editor --import --quit
$G --headless --path games/cutting-room --script res://tests/test_rules.gd
$G --headless --path games/cutting-room --script res://tests/test_poster.gd
$G --headless --path games/cutting-room --script res://tests/test_progress.gd
$G --headless --path games/cutting-room --script res://tests/test_scene.gd
$G --headless --path games/cutting-room --script res://tests/test_safe_area.gd
$G --headless --path games/cutting-room --script res://tests/test_sim.gd
```

Icon: `python3 games/cutting-room/tools/make_icon.py` (writes `icon.png`).

## Controls

Swipe (at least 40 px, dominant axis) on the board, the four arrow buttons, or keyboard arrows / WASD. Undo is unlimited. Restart asks for confirmation. Progress saves to `user://cutting-room_v1.json`.

## Research status

**Prototype. Age fit not validated. Demand unknown. Virality unmeasured.** No store metadata, no trademark clearance (the title is a working name), no playtest with adults 40+.

## Strongest criticism

The new rule is only interesting if players read the recipe book. The random-policy simulation (200 seeded games) ends at a median of **23 moves**, still below the spec's 30-move stop threshold, and ends with mostly 1-2 stars. Either the game is too punishing or the spec's "craft = run score" reading of the star formula is wrong. Both need human playtests before the rules are tuned.

## Montage simulation numbers (200 seeded games, same seeds as before)

The Montage rule was added after the board clogged in simulation. Before it, the greedy median was 29 moves.

| Policy | Version | Median moves (min-max) | Median score | Highest tier (games reaching 3 / 4 / 5) | Stars 1..5 | Merges per game |
| --- | --- | --- | --- | --- | --- | --- |
| Random | before | 20 (14-33) | 90 | 4 (128 / 8 / 0) | 113 / 78 / 5 / 4 / 0 | 6.5 |
| Random | Montage | 23 (16-39) | 105 | 4 (139 / 15 / 0) | 103 / 80 / 11 / 6 / 0 | 9.2 |
| Greedy (optimistic) | before | 29 (19-48) | 250 | 5 (189 / 80 / 6) | 32 / 71 / 39 / 35 / 23 | 15.6 |
| Greedy (optimistic) | Montage | 32 (19-69) | 375 | 5 (192 / 104 / 9) | 20 / 58 / 44 / 48 / 30 | 19.1 |

The greedy heuristic (`tests/test_greedy_sim.gd`) still values recipe pairs only, so it does not favour Montage pairs. Its numbers are a floor for the Montage rule, not a tuned result.

## Interpretation choices (spec ambiguities)

- **craft** in the star formula is the run's score (the spec does not define it).
- **loose threads** are base beats whose recipe partner is not on the final board.
- **Stars** are the clamped rating rounded to the nearest whole star.
- **Genre** = top two genres by tag count; ties follow the order Action, Drama, Romance, Mystery, Thriller.
- **Undo** after a wrap removes the wrap; the poster is recorded when the run ends, so undoing and ending again can save a second poster.

## Known risks, not verified on devices

- The star glyph (U+2605) and the title glyphs are not in Godot's default font. Stars depend on system font fallback (expected on iOS/macOS, unverified on Android). Tile glyphs use Latin-1 marks that the default font has.
- Long names (for example "Cliffhanger") wrap mid-word at 16 px in a four-column board on a 414 pt screen.
- Board swipes sit inside a ScrollContainer; a touch drag may scroll the page instead on a real device.
- Export signing identifiers are blank (no provisioning profile was copied from another game).
