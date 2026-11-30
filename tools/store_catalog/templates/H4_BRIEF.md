# Brief: an "aha" in the first three boards (QA checklist H4)

QA check H4: "Level 2 or 3 asks the player to use the rule in a way level 1 did not show."
In each game, `scripts/level_plan.gd` tags every board with the ideas it needs, and
`tests/test_level_plan.gd` prints the idea schedule (board: new idea). Board 1 uses only the
core rule. In the games in your task, the first new idea arrives too late (board 4–16), so a
new player sees two or more boards of the same thing before anything new.

Goal: in every game in your task, **board 2 or board 3 introduces the first new idea** — the
gentlest idea in the schedule (the one that is easiest to notice and closest to the core
rule), not the hardest. Everything else keeps working.

Work in the worktree `/Volumes/SANDISK-Data/game-foundry/.claude/worktrees/store-catalog`.

## Hard rules
- Touch only `games/<slug>/` and `tools/levelgen/<slug>.py` for your games.
- **No git commands at all.** No subagents. Leave no background processes.
- Change the level order through the generator's idea schedule and rerun the generator to
  rewrite the factory. Never hand-edit level data.
- Keep: board count, board 1 (core rule only, and the lowest effort or among the lowest as the
  tests require), the idea-gap rules in `test_level_plan.gd` (each board adds at most one new
  idea, gaps ≤ 12 boards, last idea within 12 boards of the end), breathers
  (`test_breathers.gd`), and the **ramp check** in `test_breathers.gd` (no board more than
  `max(1.25 × next, next + 1)` where `next` is the hardest of the following five boards).
  Uniqueness, symmetry, hints, chapters and every other test must still pass.
- Board names and content move together with their boards.
- If `test_level_plan.gd` asserts the old schedule numbers, update those expectations to the
  new schedule (the rules above stay asserted). Add an assertion that the first new idea is on
  board 2 or 3.
- Update `DESIGN.md` § Level plan (the schedule table or text) to match.

## Method per game
1. Read `tests/test_level_plan.gd`, `tests/test_breathers.gd`, `scripts/level_plan.gd`,
   `tools/levelgen/<slug>.py` and `DESIGN.md` § Level plan.
2. Pick the gentlest idea and schedule its first board at 2 (or 3). Shift the rest of the
   schedule only as needed to keep gaps ≤ 12. Rerun the generator.
3. Run every test from the worktree root:
   ```
   GODOT=/Volumes/SSD/godot-4.7.2/Godot.app/Contents/MacOS/Godot
   $GODOT --headless --path games/<slug> --editor --import --quit
   for t in games/<slug>/tests/test_*.gd; do $GODOT --headless --path games/<slug> --script res://tests/$(basename $t) >/tmp/h4_<slug>.log 2>&1; echo "$(basename $t) rc=$? $(grep -c 'SCRIPT ERROR\|^ERROR:' /tmp/h4_<slug>.log)"; done
   ```
   Every test rc=0 with 0 error lines.

## Report back (short, per game)
- Old first-idea board → new; which idea, and why it is the gentlest.
- Ramp line (`ramp spikes=… worst_ratio=…`) and each test's rc.
- Anything you could not do.
