# Cutting Room (GF-105)

Turn-based merge puzzle prototype. Story beats sit on a 4x4 film timeline (rows = Acts I-IV, columns = Beats 1-4). Swipe to slide beats; two neighbouring beats merge only when the recipe book pairs them, or when they are two identical base beats, which make a Montage (+5). Two Montages cut to black and both leave the board (+5). When no swipe changes the board, the run is wrapped into a poster: genre, title and a star rating.

Spec: `docs/ideas/merge-grid-variants-2026-11-29.md` section 3.5. Shared contract: section 2.

## Run and test

```bash
G=/Volumes/SSD/godot-4.7.2/Godot.app/Contents/MacOS/Godot
$G --headless --path games/cutting-room --editor --import --quit
for t in test_rules test_poster test_progress test_scene test_touch test_access \
         test_glyphs test_labels test_autoplay test_safe_area test_sim test_greedy_sim \
         test_hint test_feel test_shelf test_undo_fuzz; do
  $G --headless --path games/cutting-room --script res://tests/$t.gd
done
```

| Test | Checks |
| --- | --- |
| `test_rules.gd` | Recipes, slides, Montage and cut to black, spawns, undo, game over |
| `test_poster.gd` | Genre, star formula, titles, film-title denylist, plain share text |
| `test_progress.gd` | Save round trip, corrupt and tampered files, text size validation |
| `test_scene.gd` | Scene builds, arrows, keys, swipes, undo, restart, poster, text size, reduce motion |
| `test_touch.gd` | Touch swipes through `Input.parse_input_event`: board moves, page never scrolls from a board swipe |
| `test_access.gd` | Every visible button and board cell has a screen-reader name; names follow the board |
| `test_glyphs.gd` | Every displayed codepoint exists in Godot's fallback font (prints the glyph set) |
| `test_labels.gd` | Every tile has hand-chosen display lines at both text sizes; every line fits its cell at 100%, 125% and 150% with the real font |
| `test_autoplay.gd` | QA autoplay is inert without `QA_AUTOPLAY`; `QA_AUTOPLAY=4` makes exactly four moves |
| `test_safe_area.gd` | Safe-area inset math and the root scroll wiring |
| `test_sim.gd` | 200 seeded random-policy games; every state valid |
| `test_greedy_sim.gd` | 200 seeded one-ply greedy games and the random policy, with medians |
| `test_hint.gd` | Next cut: hand-built boards, ranking, and 500 seeded boards where the hint really merges (or no swipe does) |
| `test_feel.gd` | Pop strength per tier rises strictly and stays at most 1.12 |
| `test_shelf.gd` | Film shelf order, empty state, sizes, names; an unreadable save shows the notice once and keeps a .bad copy |
| `test_undo_fuzz.gd` | 1,000 seeded sequences of moves, undos, replays and save round trips; state hash after every undo |

Icon: `python3 games/cutting-room/tools/make_icon.py` (writes `icon.png`).

Layout capture (windowed, not headless; writes the 20 PNGs in `docs/screenshots/`):

```bash
$G --path games/cutting-room --script res://tools/qa_capture.gd -- --out=$PWD/games/cutting-room/docs/screenshots
```

Contact sheets: `python3 tools/qa_contact_sheet.py games/cutting-room/docs/screenshots <out.png> t100` (and `t150`).

iOS Simulator smoke check: `tools/godot_ios_sim_check.sh cutting-room`. The debug build reads `QA_AUTOPLAY` and writes `user://qa_autoplay_done.txt`.

### Measured medians (200 seeded games, current rules)

| Policy | Median moves (min-max) | Median score | Games reaching tier 3 / 4 / 5 | Stars 1..5 |
| --- | --- | --- | --- | --- |
| Random | 23 (16-39) | 105 | 139 / 15 / 0 | 103 / 80 / 11 / 6 / 0 |
| Greedy (optimistic) | 32 (19-69) | 375 | 192 / 104 / 9 | 20 / 58 / 44 / 48 / 30 |

The greedy policy values recipe pairs and empty cells only; it does not look for Montage pairs.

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

- The layout is checked in the windowed capture at 320, 375, 414, 768 and 1024 px wide, portrait and landscape, at 100%, 125% and 150% text. No real phone has been checked.
- Tile names break only where the hand-chosen splits in `scripts/tile_labels.gd` say so (hyphens inside a word, spaces between words). Each line is its own label with autowrap off, and `tests/test_labels.gd` measures every line with the real font at each text size.
- At 125% and 150% the board cells are taller and the page scrolls. The cells keep four columns, at least 48 px wide.
- Export signing identifiers are blank (no provisioning profile was copied from another game).
