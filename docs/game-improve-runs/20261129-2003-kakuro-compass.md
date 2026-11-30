# Game improve run 20261129-2003: Kakuro Compass

- **Game:** `games/kakuro-compass` (first run of this cycle; priority title for player tests).
- **Proposal:** `games/kakuro-compass/docs/improvements/ideas-20261129-2003.md`. All five ideas shipped; none were player-validated.
- **Implementation:** each idea was built by a Haiku agent working sequentially. The lead reviewed every diff and made fixes, listed below.

## Ideas and outcome

| # | Idea | Checklist | Outcome |
| --- | --- | --- | --- |
| 1 | Compass hint: one next deduction, never the answer | G8, G3, H3 | **Shipped (partial G8).** `scripts/hints.gd` checks in this order: a conflict, then a square whose crossing sums allow one digit, then a digit only one square in its run can hold, then the square with the fewest choices. Every forced digit matches the reference answer on all 60 boards. Forced steps alone finish only **17 of 60** boards; the rest also need the "fewest choices" step, so hints do not yet cover a full deduction path for every board. |
| 2 | Show conflicts on the board | A2, X1, D4 | **Shipped.** Conflicting runs get a 3 px error border. Their clue tile shows "!" (e.g. "→16!"), and the status names the run and the reason. Screen-reader names add "conflict". This replaces copy that promised "highlighted runs" when nothing was highlighted. |
| 3 | Six chapters and gentle milestones | P2, P4, L9, L6 | **Shipped.** `scripts/chapters.gd` defines six named chapters of 10 boards each. The heading has two lines. A milestone line appears after boards 10–50 and a closing line after board 60. Lead fix: the milestone stayed on screen only until the next tap, so it now lasts until the board changes. |
| 4 | Larger text setting | X4, U2, U7 | **Shipped.** The toggle is saved as `larger_text`, and older settings files still load. Lead fix: larger clue text reduced from 19 to 18 px, because headless layout measured the 7×7 board at 381 of 382 px. A fit assertion was added. |
| 5 | Undoable restart, undo stress test, level plan, event list | G4, G6, L5, L6, E2 | **Shipped.** Restart can be undone (`scripts/undo_stack.gd`), and undo re-selects the changed square. A seeded 1,000-operation stress test checks entries after every step. `DESIGN.md` §6a–6c has the help and settings spec, a level plan by chapter, and an event list (design intent only, no analytics code). |

Other lead fixes:
- The solved line now has a ✓, as `DESIGN.md` §2 says.
- The bottom help copy no longer mentions "Green candidates" (there are none) or capitalises "LOCAL".

## Files changed

`games/kakuro-compass/`:
- `scripts/main.gd`, `scripts/kakuro_rules.gd`
- new: `scripts/hints.gd`, `scripts/chapters.gd`, `scripts/undo_stack.gd` (with `.uid`)
- `tests/test_rules.gd`, `tests/test_scene.gd`
- new: `tests/test_hints.gd`, `tests/test_chapters.gd`, `tests/test_settings.gd`, `tests/test_undo.gd` (with `.uid`)
- `DESIGN.md`, `docs/improvements/ideas-20261129-2003.md`

Also changed: this log and `docs/research/decision-log.md`. No shared template was touched. Save formats are unchanged: `kakuro_compass_v1.json` stays the same, and `settings.json` gains an optional key.

## Tests (run 2026-11-29 from `games/kakuro-compass/`, Godot 4.7.2 headless)

`$G --headless --import` → rc=0. Then the loop over `tests/test_*.gd` from the task. Every file returned rc=0, and the logs contain no `SCRIPT ERROR`, `Parse Error`, `FAIL` or `ERROR` lines.

| Test | Result |
| --- | --- |
| test_chapters | 83 checks, 0 failures |
| test_hints | 1545 checks, 0 failures (forced-only solvable: 17 of 60) |
| test_levels | 60 levels, 423 checks, 0 failures |
| test_motion | 11 checks, 0 failures |
| test_progress | 21 checks, 0 failures |
| test_rules | 556 checks, 0 failures |
| test_safe_area | 7 checks, 0 failures |
| test_scene | 29 checks, 0 failures |
| test_settings | 15 checks, 0 failures |
| test_undo | 2217 checks, 0 failures |

The baseline before the changes was also all rc=0. `check_i18n.py` was **not run** because store copy was not changed and the level count stays at 60.

## Checklist rows moved (code and test evidence only)

| Row | Change | Evidence |
| --- | --- | --- |
| G4 | Unknown → Pass (code) | `test_undo.gd` (1,000 seeded operations); restart is undoable |
| G8 | Fail → Partial | `test_hints.gd`; correct on 60 boards, but most boards need the "fewest choices" nudge |
| A2 / X1 (conflict state) | Partial → Pass (code) | "!" on the clue and named status, not colour alone; `test_scene.gd`, `test_rules.gd` |
| D4 | Copy improved | Calm, specific conflict sentences |
| X4 | Partial → Partial+ | Larger text and reduce motion exist; no high-contrast option yet |
| P2, P4, L9 | Fail → Pass (code) | `test_chapters.gd`, scene milestone test |
| G6, L5, L6 | Unknown → documented (partial) | `DESIGN.md` §6b level plan; solver-measured only |
| E2 | Unknown → documented | `DESIGN.md` §6c (intent only, no analytics) |

## Not verified

- Not run: on-screen rendering of the new UI (two-line heading, four-button edit row at 320–375 px, larger-text layout), simulator, real iOS/Android devices, VoiceOver/TalkBack, store review, and any playtest with adults 40+.
- Layout fit was checked only through headless minimum sizes, which may use different font metrics than the device fonts.
- `age fit not validated`.

## Next suggested idea

Make hints cover a full deduction path. Add run-combination reasoning: intersect the digit sets of a run's possible combinations, then check pairs across crossing runs. Aim for forced steps alone to finish ≥ 50 of 60 boards, and print a per-board deduction trace (G3). A high-contrast option (X4) is a cheap second choice.
