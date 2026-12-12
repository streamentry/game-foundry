# Brief: smooth difficulty ramp (QA checklist L4)

QA check L4: "Levels ordered by measured solver effort; no level is much harder than the next 5;
board size grows in steps." Each game already measures solver effort per board in
`tests/test_breathers.gd` (its own documented score, mirrored in `tools/levelgen/<slug>.py`).
Some boards are spikes: much harder than every one of the five boards after them. A player who
hits a spike and then gets five easier boards feels the game is uneven.

You work on the games listed in your task, one at a time, in the worktree
`/Volumes/SANDISK-Data/game-foundry/.claude/worktrees/store-catalog`.

## The rule (write it as a test)
For every board i (1-based) that has five boards after it, let `next = max(score[i+1..i+5])`.
Board i is a spike when `score[i] > max(1.25 * next, next + 1)`. The `+ 1` allows one unit
on games whose scores are small integers. Use the exact score the game's `test_breathers.gd`
already computes (same function, same units). No spikes are allowed.

Board sizes must never shrink as the journey goes on, except where the game's plan already
places a breather on a smaller board; report the size sequence either way.

## Hard rules
- Touch only `games/<slug>/` and `tools/levelgen/<slug>.py` for your games. Do not edit shared
  tools, templates, store files or other games.
- **No git commands at all.** No spawning subagents. Leave no background processes.
- Every existing check must still pass: idea schedule (`test_level_plan.gd`), breathers
  (`test_breathers.gd`), uniqueness, symmetry, hints, chapters, undo and the rest of `tests/`.
- Keep the board count, every board's content and every board's name. Fix spikes by
  **re-ordering** boards inside the generator's ordering step (or by swapping a spike with a
  later board that brings the same ideas), not by deleting boards. Only if re-ordering cannot
  satisfy all checks may you replace a spike board with a newly generated board of the same
  ideas and size, through the generator's full verification (unique solution, no duplicates,
  word rules). Never hand-edit level data: regenerate it from the generator.
- Levels stay inline as GDScript constants, as now.
- The games are not live yet, so re-ordering does not break any player's save.

## Method
1. Read `games/<slug>/tests/test_breathers.gd`, `tests/test_level_plan.gd`,
   `scripts/level_plan.gd` and `tools/levelgen/<slug>.py` (its ordering, idea schedule
   and breather placement).
2. Add the ramp check to `tests/test_breathers.gd` (same `expect()` style; print
   `ramp spikes=N worst_ratio=R`). Run it and confirm it fails where expected.
3. Change the generator's ordering so no spikes remain while the idea schedule and breathers
   hold. A common fix: within a size band, order boards by score, then move only the boards
   the idea schedule pins; or limit each step so a board is at most 1.25x the maximum of the
   next five. Rerun the generator to rewrite the factory.
4. Run, from the worktree root:
   ```
   GODOT=/Volumes/SSD/godot-4.7.2/Godot.app/Contents/MacOS/Godot
   $GODOT --headless --path games/<slug> --editor --import --quit
   for t in games/<slug>/tests/test_*.gd; do $GODOT --headless --path games/<slug> --script res://tests/$(basename $t) >/tmp/l4_<slug>.log 2>&1; echo "$(basename $t) rc=$? $(grep -c 'SCRIPT ERROR\|^ERROR:' /tmp/l4_<slug>.log)"; done
   ```
   Every test must exit 0 with no `SCRIPT ERROR` or `ERROR:` lines. Fix until green.
5. If `DESIGN.md` § Level plan lists an order that changed, update that text.

## Report back (short, per game)
- Spikes before → after, worst ratio before → after.
- What you changed in the generator (one or two sentences).
- Size sequence summary (e.g. 5x5 ×30, 6x6 ×40, ...), and whether it ever shrinks.
- Each test file and its rc. Anything you could not do.
