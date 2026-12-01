# Brief: level-design round for one Godot game (QA L5 teach first, G6 depth, L7 runway)

You are redesigning the board list of **one** game in `games/<slug>/` (Godot 4.7.2,
GDScript) and its generator `tools/levelgen/<slug>.py`. The prompt gives the new
board count **N** (between 100 and 200). Read first:

- `games/<slug>/DESIGN.md` (§ Level plan, § Content runway) and `scripts/` (level
  factory or level data, rules, hints) and every file in `tests/`.
- `tools/levelgen/<slug>.py` — the generator is the source of truth for boards.
- Example of the breather rule you must keep: `games/star-atlas/tests/test_breathers.gd`.

## What the new board list must do

1. **N boards, all verified.** Every board passes the game's existing checks (unique
   solution / promised property, the game's rules validator, hints solve it alone).
   No two boards are the same under the game's symmetries (same check as
   `tests/test_level_symmetry.gd`). Word games: no word on more than 3 boards, no
   offensive words, everyday vocabulary only (extend the curated pool with common,
   inoffensive words if you run short — never relax the cap).
2. **Ideas, one at a time (L5).** List the game's *ideas*: its rules and everything a
   board can add — clue types, special cells, board sizes, density steps, longer
   words, no-given boards, a corner start, etc. Board 1 uses the smallest possible set
   (the core rule on the smallest board). After that, **each board introduces at most
   one idea the player has not met before**, and a newly introduced idea appears on an
   easy board first (introduce), is used again on the next boards (test), and is then
   mixed with earlier ideas (combine). If two rules can never appear apart (e.g. rows
   and columns of a Latin square), treat them as one idea.
   For logic puzzles, prefer ideas that are **solving techniques a board requires** (the
   board has no unique solution for a deduction solver without that technique — see
   `tools/levelgen/takuzu-lab.py`), not patterns that merely appear: visible patterns are
   often on every board, which makes "one new idea at a time" impossible.
3. **Ideas keep arriving (G6).** Across all N boards, a new idea is introduced at least
   every **12 boards** (so roughly N/10 ideas in total). Ideas can be small: a new size,
   a new clue value, a denser layout, a twist the existing rules allow. Do not invent
   rules the game does not implement unless they are tiny and fully tested.
   Between breathers the difficulty should **rise gently** — do not simply take the hardest
   available candidate for every non-breather board.
   **Spread introductions evenly** (about every 9–10 boards, last one at ≥ N − 12). Do not
   introduce several ideas in the first boards: ideas present on nearly every board belong
   in the core of board 1, not on the idea list.
   **Vary the opening:** consecutive boards should look different (different shape, layout
   or picture) even when they use the same ideas; ideas may arrive sooner than every 9–10
   boards early on if that is what makes the first boards varied.
4. **Breathers stay (L6).** Keep the breather rule from the previous round: boards at
   9, 18, 27, … up to N (±1) are easier than the mean of the 4 boards before (same band)
   and the board after. Board 1 is among the 3 easiest. Update `test_breathers.gd` so
   its windows run to N.
5. **Runway (L7).** With N boards and the game's per-board minute estimates, the total
   should reach about 600 minutes. Recompute and state it in DESIGN.md.

**If the schedule cannot be met:** first merge near-universal ideas into the core and treat
"used again on the next boards" as a preference, not a check; then, if still infeasible,
use the largest N ≥ 90 your board pool supports (add a larger board size for runway) and
report it. Do not stop and ask unless no N ≥ 90 works.

## Make it testable

- New `scripts/level_plan.gd` (`extends RefCounted`): `static func ideas_in(level: Dictionary) -> Array`
  returns the idea tags a board uses, computed **from the board data** (not a lookup
  table by index), and `const IDEA_NAMES := {tag: "plain description"}`.
- New `tests/test_level_plan.gd`: walks boards 1..N in order and asserts
  (a) board 1 has the fewest tags of all boards, (b) every board adds at most one tag
  not seen on an earlier board, (c) the gap between consecutive boards that add a new
  tag is ≤ 12 until the last idea, and the last new idea appears at or after board
  N − 12 (ideas keep arriving to the end), (d) every tag has a name in `IDEA_NAMES`.
  Print the idea schedule (board → new tag).
- Update every existing test that assumes 60 boards (`COUNT == 60`, loops, pinned
  indices) to the new count and order; say which ones you changed and why. Raise a
  test's watchdog timer if the larger board count needs it, but keep each test under
  about 4 minutes.
- The generator writes the level file with `--write` (or your existing `--reorder`
  path) deterministically; keep its own verification and add the plan checks there too.

- If you add a larger board size, add a check to `tests/test_level_plan.gd` (or a new
  test) that loads the **largest** board in the real scene at 375×667 and asserts every
  tappable cell is at least 44×44 and nothing extends past the visible width
  (`get_viewport().get_visible_rect().size.x`). The shared `test_ui_sweep.gd` only checks board 1.

## Also update

- `DESIGN.md`: § Level plan (idea schedule table: board → idea introduced, breathers),
  § Content runway (N boards × estimates = hours), anything that says 60.
- Player-facing text in `scripts/` that says 60 (e.g. "PUZZLE 1 OF 60" is computed from
  COUNT — check).
- `docs/store/en-US.json`: change the board count in the Apple and Google Play copy
  from 60 to N (only the count and directly dependent words such as "sixty"; keep the
  rest). Do **not** touch `docs/store/i18n/` — the manager updates translations.

## Rules

- Touch only `games/<slug>/` and `tools/levelgen/<slug>.py`. Never edit shared helpers
  (`daily.gd`, `milestones.gd`, `display.gd`, `feedback.gd`, `motion.gd`,
  `safe_area.gd`, `hint_log.gd`) or shared tests (`test_contrast`, `test_ui_sweep`,
  `test_text_size`, `test_feedback`, `test_safe_area`, `test_daily_milestones`,
  `test_hint_log`). `test_daily_milestones.gd` uses a literal 60 on purpose (it unit-tests the
  badge helper with fixed totals) — leave it exactly as it is.
- **Do not run any git commands.** Use only file and shell tools — no simulator, browser or
  screenshot tools.
- Long generator runs: run in the foreground with a timeout, or write to a file with an exit
  marker and poll the file. Never wait with `pgrep -f <pattern>` (it matches your own wait loop).
- Match each file's indentation. Never weaken a check; never remove the in-game
  uniqueness/solver check.
- Godot: `/Volumes/SSD/godot-4.7.2/Godot.app/Contents/MacOS/Godot`. From `games/<slug>/`:
  `$G --headless --import`, then every `tests/test_*.gd`; all must exit 0 with no
  `SCRIPT ERROR` / `Parse Error`.
- Scratch files only in `/Volumes/SANDISK-Data/game-foundry/.claude/worktrees/store-catalog/.scratch/<slug>/`
  (delete when done), never `/tmp`.

## Report back (short)

N, the idea list with the board where each is introduced, breather positions, the
runway, files changed, tests changed (and why), every test's rc, and anything you
could not do.
