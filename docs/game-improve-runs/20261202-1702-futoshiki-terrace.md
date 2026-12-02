# Game improve run — futoshiki-terrace (2026-12-02 17:02)

Game: **Futoshiki Terrace** (`games/futoshiki-terrace/`), first improve run for this title (never improved; alphabetically first after the earlier runs). Proposal: `games/futoshiki-terrace/docs/improvements/ideas-20261202-1702.md`.

## Ideas
| # | Idea | Result |
|---|---|---|
| 1 | Deduction trace for all 100 boards (`scripts/deduce.gd`) | **Shipped** |
| 2 | Hints name the real forced deduction (no "2 or 3" guesses) | **Shipped** |
| 3 | Undo after the solving move re-locks the next board | **Shipped** (closes the documented G4 gap) |
| 4 | The terrace wall closes around the board on solve | **Shipped** |
| 5 | Chapter start / Latest board jumps | **Shipped** |

Lead review fixes: the Haiku deduction engine solved 98/100 boards with singles only; boards 64 and 98 stalled and its one-level contradiction pass made no progress. The lead added a **trial** technique (picture one number, follow only forced steps, rule it out when a square or line runs out of numbers; never a second guess), after which all 100 solve. Hint trial wording tightened; new hint and button strings registered in `i18n/strings.csv` (CRLF from the CSV writer normalised back to LF). DESIGN typography table corrected to the 16 px sizes the code already uses.

Save compatibility: the save format is unchanged (undo history is in memory only). Daily boards still never change journey unlocks.

## Files changed
`games/futoshiki-terrace/scripts/{main,hints}.gd`, new `scripts/deduce.gd`; `tests/{test_hints,test_undo_fuzz}.gd`, new `tests/{test_deduction,test_terrace_wall,test_journey_jumps}.gd`; `i18n/strings.csv`; `DESIGN.md`; `docs/improvements/ideas-20261202-1702.md`; this log; one line in `docs/research/decision-log.md`.

## Tests (run from `games/futoshiki-terrace/`)
`G=/Volumes/SSD/godot-4.7.2/Godot.app/Contents/MacOS/Godot; $G --headless --import` (rc=0), then every `tests/test_*.gd` with `timeout 180 $G --headless --script res://$t`: all 25 files rc=0, no SCRIPT ERROR / Parse Error / FAIL lines. Selected summaries: test_deduction 1709 checks, 0 failures (100/100 boards by deduction; trial steps=3 on boards 64, 98) · test_hints 615 checks, 0 failures · test_undo_fuzz 1000 moves, 50 completing, 0 failures · test_terrace_wall 21 checks, 0 failures · test_journey_jumps 29 checks, 0 failures · test_ui_sweep 3000 taps, 0 failures. No shared template and no store copy touched, so the catalog-wide loop and `check_i18n.py` were not needed.

## Checklist rows moved (evidence)
- **G3** — every board has a deduction path, checked step by step against the reference answer (`test_deduction.gd`).
- **G8 / U8** — hints name a forced step in plain words; Hint alone solves every board within 16 reveals (`test_hints.gd`).
- **G4** — undo restores entries and unlocked count, including completing moves (`test_undo_fuzz.gd`); DESIGN known gap removed.
- **A6 / H5 / F3 / F4** — terrace wall reward, reduced-motion instant, exact rest values (`test_terrace_wall.gd`).
- **P2 / U6** — one-tap return to the chapter start or newest board (`test_journey_jumps.gd`).

## Not verified
Screen captures of the wall and the new button row (not run; covered only by contrast/text-size/UI-sweep/pseudo-locale tests); real iOS/Android devices (not run); players 40+ (not run; age fit not validated); whether players read the longer hint text (not run); store review (not run). No binaries built or uploaded; no store listing touched.

## Next suggested idea
Capture review at 375×667 and 414×896 of the solved wall and the wrapped jump row; then a screen-reader pass (X3) over the chevron descriptions.
