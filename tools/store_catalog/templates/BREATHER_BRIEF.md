# Brief: breather boards for one Godot game (QA checklist L6)

Goal: in `games/<slug>/`, every 8–10 boards the player meets one clearly **easier
"breather" board**, so difficulty rises in a sawtooth, not a wall. Do it by
**reordering the existing 60 boards** — never by changing a board's content.

## Steps

1. Read `games/<slug>/DESIGN.md` § Level plan and the game's level data
   (`scripts/level_factory.gd` or similar) and its generator in
   `tools/levelgen/<slug>.py` if one exists.
2. Define a deterministic **difficulty score** per board from the data (e.g. board
   size, number of givens/clues, blanks to fill, solver steps or nodes if the
   tests already compute them, word length, moves). Prefer a **solver-effort** score
   (search nodes, deduction steps, rounds of line logic) over a plain count, so a
   breather is really easier, not one blank fewer. Document the formula. Reference:
   `tools/levelgen/star-atlas.py` `difficulty()` / `breather_order()` and
   `games/star-atlas/tests/test_breathers.gd`.
3. Choose a new order (a permutation of the 60 boards) such that:
   - board 1 stays the easiest board (lowest score; keep the current board 1 if it
     is already among the 3 easiest);
   - boards at positions 9, 18, 27, 36, 45, 54 (±1 is fine) are breathers: their
     score is lower than **both** the average of the 4 boards before it and the
     board right after it;
     at a board-size band boundary, compare only boards of the same band;
   - otherwise the order still rises gently (sort the non-breather boards by score
     within each block of size bands, keeping board-size bands in ascending order
     where the game has them);
   - the permutation is fixed and written down (no randomness at runtime).
4. Apply it:
   - If the game has a generator in `tools/levelgen/<slug>.py` that writes the level
     file, add the ordering step there (a pure function `breather_order(levels)`)
     and regenerate with `--write`, so the generator stays the source of truth. The
     generator must still pass its own checks.
   - Otherwise reorder the entries in the level file directly.
   - Board **names** travel with their boards. Do not rename or edit boards.
5. Add `tests/test_breathers.gd`: computes the same difficulty score in GDScript
   from the level data, asserts board 1 is among the 3 easiest, and asserts a
   breather (per the rule above) exists in each window 8–10, 17–19, 26–28, 35–37,
   44–46, 53–55. Print the scores.
6. Update `DESIGN.md` § Level plan: the score formula, the breather positions, and
   replace "no breathers" with the new facts.
7. Run every test in the game (all must exit 0 with no `SCRIPT ERROR` /
   `Parse Error`); level-specific tests (hints solve every level, symmetry,
   daily flow) must keep passing. If a test pins a level index to specific content
   (e.g. "level 4 is 5×5"), update that expectation to the new order and say so.

## Rules

- Touch only `games/<slug>/` and `tools/levelgen/<slug>.py`. Never edit shared
  helpers or shared tests.
- **Do not run any git commands.**
- Match each file's indentation. Never weaken a check.
- Godot: `/Volumes/SSD/godot-4.7.2/Godot.app/Contents/MacOS/Godot`; from `games/<slug>/`
  run `$G --headless --import`, then every `tests/test_*.gd`.
- Scratch files only under `/Volumes/SANDISK-Data/game-foundry/.claude/worktrees/store-catalog/.scratch/<slug>/`
  (delete that subfolder when done), never `/tmp`.

## Report back (short)

The score formula, the new order (old → new board numbers), breather positions with
scores, files changed, each test's rc, and anything you could not do.
