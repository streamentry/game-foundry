# Spark & Ore (GF-106)

Turn-based elemental sliding-merge prototype. Tiles react instead of only adding up.
Standalone Godot 4.7.2 project, GDScript, GL Compatibility, portrait 414x896.
Working title, not trademark-cleared. Endless mode (no level list).

## Run and test

```sh
G=/Volumes/SSD/godot-4.7.2/Godot.app/Contents/MacOS/Godot
$G --path games/spark-and-ore                                   # play in the editor/runner
$G --headless --path games/spark-and-ore --editor --import --quit
for t in test_rules test_progress test_scene test_safe_area test_sim test_glyphs test_touch \
         test_settings test_autoplay test_cell_fit test_greedy_sim test_hint test_forge_book test_palette; do
  $G --headless --path games/spark-and-ore --script res://tests/$t.gd || echo "FAILED $t"
done
```

| Test | What it checks | Last run |
| --- | --- | --- |
| `test_rules.gd` | Pure rules: slides, reactions, ladder, spawn, timers, validation, immutability | 114 checks, 0 failures |
| `test_progress.gd` | Save/load round trip, Forge book `found` list, tampered and corrupt files fall back to a fresh game with the recovered flag | 22 checks, 0 failures |
| `test_scene.gd` | Real scene: arrows, keys, swipe, undo (1,000 move/undo round trips), restart confirm, help, reduce motion pop, accessible names, text size | 57 checks, 0 failures (adds hint, high contrast, Forge book, first forge, recovery note) |
| `test_safe_area.gd` | Safe-area inset math for real device geometry, and that the root scroll uses it | 7 checks, 0 failures |
| `test_sim.gd` | 200 seeded random-policy games (seeds 1000-1199): valid states, no stuck games | 0 failures; median run 39.0 moves |
| `test_glyphs.gd` | Every character the game can show exists in `ThemeDB.fallback_font`; one drawn shape per element | 18 checks, 0 failures; 273 strings, all ASCII |
| `test_touch.gd` | Real touch events: a board drag moves the board and never reaches the page's scroll container; a drag from outside does not move the board | 10 checks, 0 failures |
| `test_settings.gd` | Settings validation (old files default to 100% and high contrast off), text size cycle, autoplay request parsing | 28 checks, 0 failures |
| `test_autoplay.gd` | Debug autoplay is inert without `QA_AUTOPLAY`; with it, real touch swipes make exactly N moves (N = 3 and 60, the second crossing a game over) | 11 checks, 0 failures |
| `test_cell_fit.gd` | Every element at 100/125/150% text: each line is a non-wrapping label and fits the cell text width measured with `Font.get_string_size` (widest line 73 of 76 px) | 507 checks, 0 failures |
| `test_greedy_sim.gd` | Greedy and random policies over the same seeds; state validity after every move | 64,229 checks, 0 failures |
| `test_hint.gd` | Hint is deterministic, never changes the state or RNG, always names a changing swipe; hint policy vs random over seeds 1000-1199 | 406 checks, 0 failures; medians 50 vs 39 moves |
| `test_forge_book.gd` | Found-list cleaning, merging, first-found detection, recipe text | 32 checks, 0 failures |
| `test_palette.gd` | WCAG ratio of every text pair: 7:1 in high contrast, 4.5:1 default; default palette unchanged | 113 checks, 0 failures; lowest 7.60:1 |

Every test exits 0 with no `SCRIPT ERROR`, `Parse Error` or `FAIL` line.

### Measured medians (200 seeds, 1000-1199)

- Random (seeded uniform choice among changing swipes, `test_greedy_sim.gd`): median 39.0 moves, mean 41.0, median score 154, median best tier 32 (value).
- Greedy (one-ply look-ahead through the real move function, optimistic because it sees the seeded spawn): median 60.0 moves, mean 65.7, median score 398, median best tier 64 (value). Score: points gained + 10 x empty cells + 6 x adjacent reacting pairs - 1000 on game over. Ties: up, left, right, down.
- `test_sim.gd` uses the unseeded global RNG, so its median moves a little from run to run (39.0 in the last run).

These are simulations only. They say nothing about human play.

## Layout capture (QA)

```sh
$G --path games/spark-and-ore --script res://tools/qa_capture.gd -- --out=$PWD/games/spark-and-ore/docs/screenshots
```

Run windowed (no `--headless`). Last run (2026-12-07): `QA_LAYOUT_DONE shots=20 issues=0`. At 150% text the layout scrolls, which is reported as `QA_INFO` only. Contact sheets:

```sh
python3 tools/qa_contact_sheet.py games/spark-and-ore/docs/screenshots <out>.png t100
```

`tools/qa_capture.gd` is vendored unchanged from `tools/`. `docs/` is ignored by Godot through `docs/.gdignore`.

## iOS Simulator smoke check

```sh
tools/godot_ios_sim_check.sh spark-and-ore 20
```

Builds the debug iOS export for the simulator, launches it with `QA_AUTOPLAY=20`, and waits for `user://qa_autoplay_done.txt` (`moves=N`). Debug builds only; the hook never runs in release builds or without the variable.

## Layout

- `scripts/rules.gd`: pure rules (`new_game`, `apply_move`, `resolve`, `spawn`, `validated`). No Node access.
- `scripts/reactions.gd`: element table, reaction pairs, forge ladder, values, shapes, hand-chosen name splits (`SPLIT`), rule text.
- `scripts/element_glyph.gd`: draws each element's shape with `_draw()`.
- `scripts/hint.gd`: pure hint (scores swipes with `Rules.resolve`, never spawns).
- `scripts/forge_book.gd` + `scripts/forge_book_panel.gd`: found elements (pure) and the Forge book panel, plus shared style helpers.
- `scripts/palette.gd`: default and high-contrast palettes, WCAG contrast helper.
- `scripts/ember_ring.gd`: tile pop and the fading ember frame.
- `scripts/settings.gd`: `user://spark-and-ore_settings.json` (reduce motion, text size), validated on load; autoplay request parser.
- `scripts/progress.gd`: `user://spark-and-ore_v1.json`, atomic temp-and-rename, validated load, best score.
- `scripts/main.gd` + `scenes/main.tscn`: UI built in code, touch and keyboard input, QA hooks (`qa_reset`, `qa_set_text_scale`, `qa_play_moves`) and debug autoplay. `scripts/safe_area.gd` is vendored unchanged from `games/sliding-tiles`.

## Research status

- Prototype. **Age fit not validated** (no adults 40+ have played it yet).
- Search demand: **unknown**, not measured. Retention and sharing: **unknown**.
- Trademark clearance of "Spark & Ore": **not run**.
- Store listing draft: `docs/store/en-US.json` (generated `docs/store/STORE.md`). Not submitted.
- Simulation only (see medians above): median run 39 to 60 moves, above the 30-move stop rule. This says nothing about human play.
- Launch-quality checklist with evidence: `docs/game-qa-master-checklist.md`.

## Strongest criticism

The new rule is a reaction table on top of a familiar slide-and-merge loop. A player can win by memorising the table and avoiding the Lodestone. The Lodestone's pull and the fixed-wall treatment of pulled metal are the most complex part and the least explained. Playtest is the only test that matters here.

## Ambiguities resolved (see DESIGN.md for the full list)

Board size 4x4. Lodestone pulls along the swipe axis only. Pulled Iron/Steel act as walls and never react during that slide.
