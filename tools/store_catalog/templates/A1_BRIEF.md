# Brief: one coherent style (QA A1) for one Godot game

Goal: every colour the game draws is a token written in its `DESIGN.md`, and no code is left
over from other games. Read first: `games/<slug>/DESIGN.md` (§ Color tokens), `scripts/main.gd`
and the other game scripts.

## Steps

1. **Delete dead branches.** Some `main.gd` files were cut from a shared multi-game template:
   they have `const MODE := "<this game>"` and many `if MODE == "<other game>":` branches that can
   never run. Delete every branch (and helper functions, constants and variables) used only by
   another game's mode, keeping this game's behaviour exactly as it is — same screens, same
   strings, same order, same colours. Where a branch tests this game's own mode, keep its body
   and drop the condition only if that is plainly safe; otherwise leave it. Also delete rows from
   `i18n/strings.csv` whose key no longer appears in any script (keep the shared rows from
   `tools/store_catalog/templates/shared_strings.csv`). Games without `MODE` skip this step.
2. **Document the real colours.** Run `python3 tools/store_catalog/a1_scan.py <slug>` from the
   repository root (inside `tools/store_catalog/`: `cd tools/store_catalog && python3 a1_scan.py <slug>`).
   For each colour it lists that the game really uses, either replace it with the existing token
   it duplicates (same role, a near-identical hex — only if the look stays the same) or add it to
   DESIGN.md § Color tokens with its role, as the other rows are written. Do not change what
   players see. It must end with `a1 <slug>: 0 off-token`.
3. Add one line to DESIGN.md under § Color tokens: "Solve burst: the shared motion helper's
   colours (#F3C76B, #F28C6B, #FBF6EA) unless the game passes its own palette." — only if the
   game does not pass its own palette to the burst (check calls to the motion helper's burst).

## Rules

- Touch only `games/<slug>/`. Never edit shared helpers or shared tests.
- **Do not run any git commands at all.** No simulator, browser or screenshot tools.
- Match each file's indentation. Never weaken a check.
- Godot: `/Volumes/SSD/godot-4.7.2/Godot.app/Contents/MacOS/Godot`. From `games/<slug>/`:
  `$G --headless --import`, then every `tests/test_*.gd` — all exit 0 with no `SCRIPT ERROR` /
  `Parse Error`; run the whole suite twice, one game at a time (never two runs of the same game
  at once — they share one save folder).
- Also run `cd tools/store_catalog && python3 z4_scan.py <slug>` — still `0 missing`.
- Scratch files only in `/Volumes/SANDISK-Data/game-foundry/.claude/worktrees/store-catalog/.scratch/<slug>/`
  (delete when done), never `/tmp`.

## Report back (short, per game)

Lines removed from main.gd (before → after); colours documented or replaced; the `a1` and `z4`
lines; every test's rc; anything you could not do.
