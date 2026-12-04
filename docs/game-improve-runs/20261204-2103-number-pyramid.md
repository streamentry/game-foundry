# Game improve run 20261204-2103 · Number Pyramid

Chosen because it had never been improved (alphabetical first among never-improved Godot games). The 2026-11-29 audit's title task was "Distinguish fixed totals, calculated totals and editable inputs during a solve"; ideas 1 and 2 answer it. Proposal: `games/number-pyramid/docs/improvements/ideas-20261204-2103.md` (not player-validated).

Implementation: Haiku agents (ideas 1 and 5 in parallel on disjoint files, then 2, 3, 4 one at a time because all touch `main.gd`). Opus reviewed every diff, made four fixes, and checked desktop captures at 414×896 and 375×667 (first launch, wrong full foundation, solved). No image generation was needed (no new art).

## Ideas

| # | Idea | Checklist | Result |
|---|---|---|---|
| 1 | Clue check marks: printed upper clues read `= n` / `≠ n` once their stones are filled; mismatch gets a 3 px error border and the status line names the clue and the player's sum | G5, D4, X1, A2, H5 | Shipped. ✓/✗ replaced with =/≠ because the theme font lacks those glyphs |
| 2 | Three kinds of stone by shape: input stones have a 4 px darker ledge, sums are flat `bg` with muted digits and no shadow, clues keep the outline; a key line under the board | A2, X1, A4, U8 | Shipped. Opus changed the ledge colour from pale tan to `ink_muted` so it reads in grayscale |
| 3 | First-board coach (3 steps advanced by select, enter, solve; Skip tips; saved as `coach_done`) | H1, H2, P2 | Shipped. Opus added: hidden for players who already unlocked board 2 (upgrade path); Skip moved onto the coach line so the keypad stays near the fold |
| 4 | "Set in stone" plaque after a solve; Next reads "Next: <name>" and takes focus | A6, H6, H5 | Shipped. Opus changed the plaque `pop` (which played a second "place" sound) to a silent pulse |
| 5 | Deduction trace: hints solve all 200 boards one true stone at a time; a planted wrong digit is flagged first | G3, G8, L2 | Shipped (test only). Histogram of reveals per board {1: 16, 2: 44, 3: 139, 4: 1}, 2,775 checks, 0 failures |

## Files changed

`games/number-pyramid/`: `scripts/rules.gd` (`clue_report`, `first_mismatch_text`, `PLACES`, `DEPENDS`), `scripts/main.gd`, new `scripts/coach.gd`, `i18n/strings.csv`, new tests `test_clue_report.gd`, `test_stone_kinds.gd`, `test_coach.gd`, `test_solve_plaque.gd`, `test_deduction_trace.gd`, `DESIGN.md`, `docs/improvements/ideas-20261204-2103.md`. No shared template touched. Store copy unchanged (still 200 boards, no new claims), so `check_i18n.py` was not needed.

Save compatibility: progress save format unchanged; `user://settings.json` gains `coach_done` and old files (only `reduced_motion`) still load.

## Tests

From `games/number-pyramid/`, Godot 4.7.2:

```
G=/Volumes/SSD/godot-4.7.2/Godot.app/Contents/MacOS/Godot; $G --headless --import
for t in tests/test_*.gd; do timeout 180 $G --headless --script res://$t > /Volumes/SSD/game-foundry-builds/$(basename $t).log 2>&1; echo "$t rc=$?"; grep -E "SCRIPT ERROR|Parse Error|FAIL" ...; done
```

Result after the final edit: all 27 files rc=0, no SCRIPT ERROR / Parse Error / FAIL lines (breathers, chapters, clue_report, coach, contrast, daily_board, daily_flow, daily_milestones, daily_resume, deduction_trace, feedback, hint_log, hints, level_plan, level_symmetry, levels, motion, progress, pseudo_locale, rules, safe_area, scene, solve_plaque, stone_kinds, text_size, ui_sweep, undo_fuzz).

## Checklist rows moved (source evidence only)

- A2 / X1: stone kinds and clue state distinguishable by shape and symbol (`test_stone_kinds`, captures). Unknown → Pass on source; grayscale device check still open.
- G3 / G8: hint trace on all 200 boards (`test_deduction_trace`). Unknown → Pass on source.
- G5 / D4: wrong foundation now names the disagreeing clue in calm words (`test_clue_report` scene check).
- A6 / H6: solve plaque and named one-tap Next (`test_solve_plaque`).
- H1 / H2: coach exists and advances on real actions (`test_coach`); timing with first-time players still Unknown.

## Not verified

Physical iPhone/Android devices, VoiceOver/TalkBack, players aged 40+, store review. Captures were desktop renders only. Store: no build made or uploaded — this session has no App Store Connect or Google Play API credentials (`ASC_KEY_ID`, `ASC_ISSUER_ID`, `ASC_KEY_PATH`, `GOOGLE_PLAY_SA` unset). `export_presets.cfg` is at 1.0.1 (8); ship these changes as 1.0.2 (9) once credentials are available and 1.0.1 has cleared review.

## Next suggested idea

Let the player pencil candidate digits on a bottom stone (notes), so the "fewest possible numbers" reasoning the hints describe can be done on the board.
