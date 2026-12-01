# Brief: add a Hint button to one Godot game

You are adding hints to **one** game in `games/<slug>/` (Godot 4.7.2, GDScript). The
reference implementation is **Star Atlas** — read these three files first and copy
their shape:

- `games/star-atlas/scripts/hints.gd` (pure hint logic)
- `games/star-atlas/scripts/main.gd` (search for `hint`: the button, `_hint()`, `_set_entry()`, the solve note in `_refresh()`)
- `games/star-atlas/tests/test_hints.gd` (the test you must write for your game)

Shared bookkeeping lives in `tools/store_catalog/templates/hint_log.gd`; read its header.

## What a hint does (same in every game)

1. **First press ("nudge")** changes nothing on the board.
   - If the player has a mark that is wrong, point at it: pulse that cell, focus it,
     and say so in the status line ("This star does not belong here."). Kind `"mistake"`.
   - Otherwise highlight the row / region / word / area where the next step is and
     say where to look ("Look at region C: 2 squares can still hold its star.
     Tap Hint again to see it."). Kind `"reveal"` (HintLog turns the first press into a nudge).
2. **Second press on the same board ("reveal")** fills in exactly **one** step
   through the game's normal move code, so Undo, saving, sound, haptics and the
   solve celebration all still work. Focus that cell and show `reveal_text`.
3. Hints are free and unlimited. When the board is solved, the solve message gets
   `HintLog.solved_note(key)` appended ("Solved with 2 hints."). No penalty, no
   "cheat" wording. The Hint button is disabled once the board is solved.

"One step" means one cell, one letter, one bridge, one path segment, one tile move,
one ship square — the smallest unit the player places. Never reveal the whole answer.

**Pick the step a person could deduce next**, not simply the first empty cell: e.g.
the region/row/word with the fewest remaining possibilities, the clue with the
fewest options left, the cell adjacent to what is already solved. Explain it in the
nudge text in plain words.

**Mistake** = a placed mark that disagrees with the level's unique solution. Notes,
dots or "empty" marks are mistakes only if they contradict the solution (a dot on a
solution star). If the game accepts more than one correct answer (e.g. any valid
word), a mark is a mistake only when no accepted answer contains it, and reveals
take the reference answer for a square the player has not filled correctly.

## Files to add or change (only inside `games/<slug>/`)

1. Copy `tools/store_catalog/templates/hint_log.gd` → `games/<slug>/scripts/hint_log.gd` (unchanged).
2. Copy `tools/store_catalog/templates/test_hint_log.gd` → `games/<slug>/tests/test_hint_log.gd` (unchanged).
3. New `games/<slug>/scripts/hints.gd`: `extends RefCounted`, a **pure static**
   `next_hint(...) -> Dictionary` taking the level data, the current board, and the
   solution (use the game's existing solution/answer data or its solver). Return:
   ```
   {"kind": "mistake", "cells": [i], "area": [i], "text": "..."}
   {"kind": "reveal", "cells": [i], "value": v, "area": [cells to highlight], "text": "...", "reveal_text": "..."}
   {"kind": "none", "cells": [], "area": [], "text": "..."}       # already solved
   ```
   `cells`/`area` hold whatever index the game uses for its cells/tiles/words. Add
   extra keys if your game needs them (e.g. `"edge"`, `"move"`).
4. `games/<slug>/scripts/main.gd`:
   - `const Hints = preload("res://scripts/hints.gd")` and `const HintLog = preload("res://scripts/hint_log.gd")`.
   - A button with text exactly **`Hint`**, made with the game's own button helper so it
     matches the style, `custom_minimum_size.y >= 44`, and
     `accessibility_description` explaining the two presses. Put it in the existing
     action row (Undo / Restart / Check …). If that row would get too wide for a 390-pt
     phone, add a new row under it.
   - `_hint()`: compute the hint, call `HintLog.step(str(level_index), str(board_state), hint)`,
     then act on `"mistake"` / `"nudge"` / `"reveal"` / `"none"` exactly as Star Atlas does.
     Use `motion.pulse(cell, 0.08)` for highlights and `Feedback.play("tap", self)` on
     nudges and mistakes (never `"error"`; a hint is not a failure). Status text uses
     the game's accent or normal ink colour, not the error colour.
   - The reveal must go through the same function a tap uses (refactor a small
     `_set_entry`-style helper out of the tap handler if needed), so it is undoable.
   - Append `HintLog.solved_note(key)` to the solve message; disable the button when solved.
5. New `games/<slug>/tests/test_hints.gd`, modelled on Star Atlas's, covering:
   - **every level** (all 60): starting from the level's start state, applying only
     reveal hints reaches the solved state; each reveal changes exactly one step to
     the solution value; the number of reveals is not more than the number of steps
     the player must make; every hint has non-empty `text` and `reveal_text`;
   - a wrong mark is reported as `"mistake"` pointing at that cell, and the board is unchanged;
   - the real scene (`res://scenes/main.tscn`): one `Hint` button ≥ 44 pt; first press
     leaves the board unchanged and sets the status text; second press changes exactly
     one step; the game's undo restores it; repeated presses finish the board; the
     solve message contains "Solved with"; the button is disabled when solved.
   Clean up any `user://` files the test writes (`HintLog.clear_all()` and the progress file).

## Rules

- Touch only files in `games/<slug>/`. Do not edit `tools/`, other games, or shared
  scripts (`motion.gd`, `feedback.gd`, `safe_area.gd`, `hint_log.gd`).
- **Do not run any git commands.**
- Match each file's existing indentation (tabs **or** 4 spaces). Mixing them breaks GDScript.
- Text is 16 px or larger. Plain, warm English; no "cheat", "penalty", "fail".
- Never remove or weaken an existing check, test, or the in-game uniqueness/solver check.
- Do not leave Godot processes running.
- Godot: `/Volumes/SSD/godot-4.7.2/Godot.app/Contents/MacOS/Godot`. From `games/<slug>/` run
  `$G --headless --import` once, then every test:
  `for t in tests/test_*.gd; do $G --headless --script res://$t; echo "$t rc=$?"; done`
  All must exit 0 with no `SCRIPT ERROR` / `Parse Error` lines — **including the shared
  `test_contrast.gd`, `test_ui_sweep.gd`, `test_text_size.gd` and `test_feedback.gd`**.
  If `test_ui_sweep.gd` reports something "past the right edge" or horizontal
  scrolling in your game, fixing that layout is in scope: shrink fixed cell/tile
  sizes so the board fits the visible width (compute from the available width),
  turn on autowrap for long labels, or wrap a long button row onto two rows. Do not
  edit the shared test files or `display.gd` / `feedback.gd`.

## Report back (short)

1. The hint rule you chose (what counts as the "next step", what counts as a mistake).
2. Files changed.
3. The test output summary line per test file (all rc=0), and anything you could not do.
