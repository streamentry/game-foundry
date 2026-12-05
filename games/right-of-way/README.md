# Right of Way (GF-108)

A turn-based sliding merge prototype in Godot 4.7.2. Every vehicle has one axis: H moves left and right, V moves up and down, and Free moves both ways. A vehicle off its axis is a wall for that swipe. Original rules, names and art. Working title only, not cleared for store use.

**Research status:** prototype, age fit not validated, demand unknown. No search demand, retention or adult 40+ playtest data exists yet. The falsification test in `docs/ideas/merge-grid-variants-2026-11-29.md` section 0 has not been run. The QA checklist is in `docs/game-qa-master-checklist.md`; the ship gate is not met.

## Run

Open `games/right-of-way/project.godot` in Godot 4.7.2 and press F5, or:

```bash
G=/Volumes/SSD/godot-4.7.2/Godot.app/Contents/MacOS/Godot
$G --path games/right-of-way
```

Input: swipe on the board (40 px minimum), the four arrow buttons, arrow keys or WASD. Undo, Restart (asks first), How to play, Reduce motion and Text size (100%, 125%, 150%) are on the main screen. Text size and Reduce motion are saved in `user://settings.json`.

## Test

```bash
G=/Volumes/SSD/godot-4.7.2/Godot.app/Contents/MacOS/Godot
$G --headless --path games/right-of-way --editor --import --quit
for t in test_rules test_progress test_scene test_safe_area test_glyphs test_touch test_access test_qa_hooks test_sim test_greedy_sim test_hint test_garage test_undo_stress test_contrast_7; do
  $G --headless --path games/right-of-way --script res://tests/$t.gd || echo "FAILED $t"
done
```

Each script prints `<Name>: N checks, M failures` and exits 0 or 1.

| Test | Covers |
| --- | --- |
| `test_rules.gd` | Pure rules: slides, axes, merges, roundabout, overrides, undo state, validation |
| `test_progress.gd` | Save round trip, atomic write, tampered and corrupt saves; display settings defaults and validation |
| `test_scene.gd` | Scene builds, keys, mouse swipe on the board, short tap, refused-move cue, undo, restart, persistence |
| `test_safe_area.gd` | Safe-area inset math on real device geometry |
| `test_glyphs.gd` | Every displayed character is in Godot's fallback font; prints the glyph set |
| `test_touch.gd` | Real touch events: board swipes move tiles and are consumed before the page; drags from outside do not move; a tap costs no move |
| `test_access.gd` | Every visible button and board cell is named with its axis; names follow moves and the blocked cue; reduce motion; pops return to rest |
| `test_qa_hooks.gd` | Autoplay is inert without `QA_AUTOPLAY`; with `QA_AUTOPLAY=3` it makes three swipes and writes the marker; a stuck run restarts from the next seed; `qa_reset` is deterministic and never writes the save; text scale floor and scaling |
| `test_sim.gd` | 200 seeded random games; invariants on every step |
| `test_greedy_sim.gd` | The same seeds under a one-ply optimistic greedy policy and a seeded random policy |
| `test_hint.gd` | `Rules.hint` is pure, deterministic and legal on 200 seeds; hint-only play outlasts seeded random; the Hint button changes nothing but the status line and arrow outline |
| `test_garage.gd` | Garage text, first-arrival note and gold ring (once per tier, also with Reduce motion), and the unreadable-save notes at launch |
| `test_undo_stress.gd` | 1,000 seeded actions through the scene; every undo restores the exact state JSON |
| `test_contrast_7.gd` | Every text pair at 7:1 or better, cues at 3:1; How to play states the spawn odds that rules.gd uses |

Headless runs cannot exercise touch scrolling: there is no touchscreen, so the ScrollContainer does not touch-scroll. `test_touch.gd` checks that board drags are consumed in `_input` before the page could see them, and that drags from outside do reach the page. A device run is still needed to confirm the page does not scroll.

## Layout audit and screenshots

```bash
G=/Volumes/SSD/godot-4.7.2/Godot.app/Contents/MacOS/Godot
$G --path games/right-of-way --script res://tools/qa_capture.gd -- --out=$PWD/games/right-of-way/docs/screenshots
```

Run it windowed (no `--headless`). It renders 320x568, 375x812, 414x896, 768x1024 and 1024x1366 in portrait and landscape at 100% and 150% text (20 shots), audits fonts (16 px floor), targets (48 px), overflow and overlap, and checks that the 100% portrait content fits the safe area. Last run: `QA_LAYOUT_DONE shots=20 issues=0`, with two `QA_INFO` lines at 150% portrait (content scrolls: 837 canvas px needed, 793 to 803 available). `tools/qa_capture.gd` is the shared copy, unchanged.

Contact sheets for review:

```bash
python3 tools/qa_contact_sheet.py games/right-of-way/docs/screenshots /path/to/right-of-way_t100.png t100
python3 tools/qa_contact_sheet.py games/right-of-way/docs/screenshots /path/to/right-of-way_t150.png t150
```

Above 100% text the tile names are not drawn: a seven-letter name does not fit the 84 px cell at 150%. The tier, the glyph and the full name (in the spoken name) remain.

## iOS Simulator smoke check

```bash
tools/godot_ios_sim_check.sh right-of-way 20
```

Exports a debug iOS build, installs it on the QA simulator, and runs with `QA_AUTOPLAY=20`. The debug-only autoplay makes 20 changing moves through real touch swipes and prints `QA_AUTOPLAY_DONE moves=N` (it also writes `user://qa_autoplay_done.txt`). It is inert in release builds and without the variable. **Not run for this revision.**

## Measured simulations

Measured on this build with the rules unchanged (2026-11-29):

- `test_sim` (200 seeds, uniform random legal swipe from a seeded RNG): median **51** moves, mean 53.1, no game capped. 10,341 changing swipes refused at least one tile.
- `test_greedy_sim` greedy (200 seeds, one-ply optimistic look-ahead, the score described in the file header): median **95** moves, mean 97.7, range 31 to 250, median best tier 6.
- `test_greedy_sim` random (same seeds, seeded uniform choice): median **53** moves, mean 55.1, range 30 to 127.

These medians are simulated play, not human play. No adult 40+ has played this build.

## Status

- Headless tests: all fourteen files exit 0 with no `SCRIPT ERROR`, `Parse Error` or `FAIL` lines.
- Layout: `QA_LAYOUT_DONE shots=20 issues=0`. Portrait content at 100% fits 375x812 and 414x896 without scrolling.
- Glyphs: 63 distinct characters, all ASCII and in the engine fallback font. The axis and override glyphs are drawn with lines and polygons.
- Accessibility: every visible button and board cell is named; a blocked tile keeps its tier in the corner; glyphs sit at least 4 px inside each tile (`test_access.gd`, 83 checks). Not yet checked with VoiceOver.
- Not verified: on-device rendering and touch feel (no touchscreen in headless runs), VoiceOver and TalkBack, the iOS simulator run, notched-device screenshots, and any playtest.

## Strongest criticism

The axis rule adds friction, not a new decision. In the seeded random simulation, about 97 percent of changing swipes (10,341 of roughly 10,620 across 200 games) left at least one tile stuck. Players may read that as a bug rather than a puzzle, and the blocked cue may become noise once it is common. Random play is not skilled play, so the median of 51 moves says little about human runs. The genre is also well worn, so the only differentiator is this one rule, which needs the five-player test to confirm it is readable. Each spawn is a random draw, so outcomes depend partly on luck; the checklist marks D1 as Fail for that reason.

## Layout

- `scripts/rules.gd`: pure rules, static functions, immutable `apply_move`.
- `scripts/progress.gd`: `user://right-of-way_v1.json`, atomic save, strict validation, best score.
- `scripts/settings.gd`: `user://settings.json`, reduced motion and text size, validated on load.
- `scripts/main.gd`: UI built in code, input (keys, board gestures, arrows), text size, QA hooks and debug autoplay.
- `scripts/cell_view.gd`: one board cell: road cell, roundabout ring, tile, axis glyph, labels and the blocked cue.
- `scripts/gesture.gd`: swipe direction from a drag (40 px minimum, dominant axis).
- `scripts/palette.gd`: the night-street palette.
- `scripts/safe_area.gd`: vendored unchanged from `games/sliding-tiles`.
- `tools/qa_capture.gd`: vendored unchanged from the merge-grid tools.
- `docs/game-qa-master-checklist.md`, `docs/store/en-US.json`, `docs/store/STORE.md`: QA status and store draft (not submitted).

Regenerate the icon set with `python3 games/right-of-way/tools/make_icon.py` (needs Pillow). Regenerate store copy with `python3 tools/store_catalog/store_docs.py right-of-way`.

## What is not verified

- Touch behaviour on a real phone, including swipes that start on the board inside the root scroll.
- Visual review on a physical device. Desktop windowed renders were checked; they are not device evidence.
- Accessibility with the 40+ audience, VoiceOver, and text scaling beyond the screenshots.
- Export. The iOS and Android presets copy the reference settings. The provisioning profile UUID was cleared because it belonged to another app. No export was run.
