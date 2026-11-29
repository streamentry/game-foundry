# Brief: expand one game to 60 verified levels

The founder's rule: every game needs at least 50 levels; players currently run out after a few rounds. Target **60 levels** (margin above 50). You work on exactly one game, `games/<slug>/`, in the worktree `/Volumes/SANDISK-Data/game-foundry/.claude/worktrees/store-catalog`.

## Hard rules
- Touch only `games/<slug>/` and `tools/levelgen/<slug>.py`. Do not edit other games, shared tools, store files or docs.
- **No git commands at all.** No spawning subagents.
- Keep every existing level exactly as is, as levels 1..N, in the same order, and append new ones after them. Exception: the games are unreleased, so if two existing levels are the same under rotation/reflection, replace the later copy with a new unique level.
- Keep the factory's public API (`COUNT`, `make(index)`, `reference_solution(index)` or whatever the game already exposes) and the existing data format. Callers must not change except where they assumed the old count.
- Levels stay inline as GDScript constants in the factory script (or a new `scripts/level_data.gd` preloaded by it). Do **not** load JSON or other data files at runtime: Godot exports may drop them.
- All puzzles must be original and generated or written by you. Never copy published puzzle packs.

## Quality bar (for adults 40+; accessibility matters)
- **Correct:** every level is valid under `rules.gd` (or the game's rules script). For logic puzzles that promise a single answer (Akari, Kakuro, Futoshiki, Hitori, Nurikabe, Star Battle, Takuzu, Kropki, Renzoku, Shikaku, Skyscrapers, Numberlink, Hidato, Nonogram, bridges, loops, thermometers, tents, Kuromasu, Ripple, Number pyramid…), prove **exactly one solution** with an exhaustive solver in your generator. For games without a uniqueness notion (word search, sliding tiles, shape splitting, odd-one-out, physics shot…), prove each level is solvable and distinct.
- **Ramp:** levels get gradually harder: small and gentle first, larger or denser later. Only use board sizes the existing UI already renders well, or adapt the UI so cells stay **at least 44 px** on a 414-px-wide portrait screen (so about 8 columns max). Check `main.gd` before raising sizes.
- **Words:** word games use only common, everyday, inoffensive English words that a general adult audience knows. Hand-curate the word list inside the generator; never pull obscure words from `/usr/share/dict`.
- **Names:** each level keeps a short, original, distinct name in the game's existing tone (look at the current names).
- **No duplicates:** no two levels identical (including rotations/reflections where cheap to check).
- **Keep in-game verification:** if the tests already count solutions with the game's own solver, keep that check for every level. If it becomes too slow on bigger boards, make the solver smarter (backtracking with pruning); never delete the check.
- **Readable text:** all on-board text (clues, numbers, letters) stays at **16 px or larger**. If a bigger board would force smaller text, use a smaller board.
- **No leftovers:** do not leave background processes running when you finish. You may update the level-count wording in the game's own README.md and DESIGN.md, and correct any other DESIGN.md line your change makes wrong (board sizes, font sizes, counts).

## Method
1. Read `games/<slug>/scripts/*factory*.gd`, the rules script, `progress.gd`, `main.gd`, and every test in `games/<slug>/tests/`. Understand the exact data format and how `reference_solution` is checked.
2. Write `tools/levelgen/<slug>.py` (Python 3, stdlib only, fixed random seed, deterministic). It generates the new levels, runs the solver/validator on each, and prints the GDScript constant text. Run it and paste/write its output into the factory (or `scripts/level_data.gd`). Set `COUNT` to 60.
3. If the game already has a procedural or daily mode, keep it working; the 60 fixed levels are the main progression.
4. Update tests that hard-code the old count. Add `games/<slug>/tests/test_levels.gd` (same style as the existing tests: `extends SceneTree`, `expect()`, print `checks=… failures=…`, `quit(1)` on failure) that asserts: `COUNT >= 50`; for every level, `make(i)` works and the reference solution is accepted as solved by the game's rules; names are unique; no two levels have identical data.
5. Run, from the worktree root:
   ```
   GODOT=/Volumes/SSD/godot-4.7.2/Godot.app/Contents/MacOS/Godot
   $GODOT --headless --path games/<slug> --editor --import --quit
   for t in games/<slug>/tests/test_*.gd; do $GODOT --headless --path games/<slug> --script res://tests/$(basename $t); echo "rc=$?"; done
   ```
   Every test must exit 0 with no `SCRIPT ERROR` or `ERROR:` lines. Fix until green.

## Report back (short)
- Old count → new count; board sizes used across the ramp.
- How uniqueness/solvability was proven (solver type, number of solutions found per level).
- Test results (each test file, rc).
- Anything you could not do, or any UI change you made.
