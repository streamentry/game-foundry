# Tangram Atelier

Engineering build. Not submitted to any store; age fit not validated.

A quiet offline tangram. Seven washi pieces (two large triangles, a medium triangle, two small triangles, a square and a parallelogram) make each of 36 figures in three chapters: Shapes, Things and Creatures. Drag a piece onto the cream card, tap it to turn, and it settles in place when it fits.

## Rules implemented

- The seven pieces together form a 4 × 4 square (area 16). A placement is a type, a turn in 45-degree steps (clockwise about the centroid), a flip (parallelogram only) and a centroid position.
- A dropped piece snaps into the first unfilled slot of the same type whose vertex set matches within 0.45 units. Both large triangles and both small triangles are interchangeable. The square and parallelogram use their own symmetry. A parallelogram with the wrong flip does not snap.
- A piece that does not fit stays where it was dropped and can be moved again. Nothing blocks.
- Tap turns a loose piece 45 degrees. Flip appears only when the parallelogram is selected.
- Hint outlines one empty slot and marks the figure as made with help. It never fills a slot.
- Reset pieces returns every piece to the tray. No timer, no score, no currency.
- Every figure is validated by `scripts/rules.gd`: exact piece counts, no overlap, covered area 16 within sampling tolerance, and one connected shape. The test also drops each figure's own solution through the snap path.

## Structure

- `scripts/rules.gd`: geometry, snapping, validation. Pure, no nodes.
- `scripts/figures.gd`: the 36 hidden arrangements. Names are provisional (see below).
- `scripts/main.gd`: flow, save and load with validation, QA hooks.
- `scripts/board.gd`, `scripts/piece_view.gd`: the card, the tray and the pieces.
- `scripts/sheets.gd`: the Menu (Reduce motion, Sound, Vibration, Larger text, High contrast), the chapter list and the QA gallery.
- `scripts/palette.gd`: tokens, coach lines, How to play text, font paths.
- `scripts/kit/`: vendored shared kit. Do not edit here.
- `art/make_icon.py`: writes `icon.png`, `icon_bg.png` and `icon_fg.png` (Pillow).

Save file: `user://playtest_v1.json`, version 1. A corrupt or out-of-range save loads as a fresh game.

## Run and test

```bash
godot --headless --path games/tangram-atelier --editor --import --quit
godot --headless --path games/tangram-atelier --script res://tests/test_rules.gd
godot --headless --path games/tangram-atelier --script res://tests/test_scene.gd
tools/run_game_tests.sh games/tangram-atelier
godot --path games/tangram-atelier
```

QA captures: `tools/qa_shot.gd` with modes `launch`, `mid`, `win`, `menu`, `chapter` and `gallery`.

## Open items

- Figure names: the Shapes chapter names are descriptive and mostly match. Things and Creatures figures were renamed to descriptive shape names (for example "Stepped tower", "Shard cluster") because the seven pieces did not produce recognisable animals or objects. The Creatures chapter therefore contains no recognisable creatures; the chapter name is kept only because DESIGN.md names it.
- Not built as recognisable figures: cat, fish, swan, fox, rabbit, horse, dog, crane, runner, teapot, lamp, bridge, chair, key, kite, hat, cup, rocket, tree, house, steps, candle, cross, boat, rectangle 2 x 8 and tall rectangle.
- No device testing, no real-player testing, no age-fit evidence, no store submission.
