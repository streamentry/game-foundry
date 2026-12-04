# Game improve run: kuromasu-windows (20261204-1103)

**Game:** Kuromasu Windows (`games/kuromasu-windows`), the first never-improved Godot game in alphabetical order. No game-improve PR was open at the start (domino-quilt #291 was already merged).
**Status:** proposal-stage evidence only. Not validated with players, devices or store review. Proposal: `games/kuromasu-windows/docs/improvements/ideas-20261204-1103.md`.

## Five ideas

1. **Undo the solving move completely** (G4, F2): shipped. Undo history now snapshots `{entries, unlocked}`. Undoing the completing square restores the board and the unlocked count, so Next is disabled again. Badges already earned stay, by design. This closes the "Known gap (G4)" in `DESIGN.md`. `test_undo_fuzz` adds 55 completing-tap undos to the 1,000 random taps.
2. **Finished clues read as finished** (A2, X1, H5, G1): shipped. Pure `Rules.clue_done` and `Rules.done_clues`. A clue counts as done when all four sight lines are closed and its count is right. A done clue gets a 3 px dark inner ring with a light halo, and ", done" is added to its spoken name. It pulses once and plays the soft place cue when it first closes. Review fix: the first version drew the dark ring against the dark ground, where it could not be seen in the 414×896 capture. A halo of the clue colour now sits outside the ring, and the second capture shows the frame clearly.
3. **Night skyline** (A6, P2, P3): shipped. `scripts/skyline.gd` draws 11 towers, one per chapter, with 10 windows each. Solved boards are lit rose with a dark mullion cross (a shape cue). The current board has a gold frame. The skyline is hidden on Today's board and is 88 px tall. Review fix: windows were 25×6 px slits; the layout is now two windows per floor on five floors, so windows are near-square (about 10 px).
4. **Deduction trace** (G3, G8, L4): shipped as evidence. `scripts/deduce.gd` applies four local forced rules and never reads the solution. Every decided square matches the solution on all 110 boards. These rules alone finish 75/110 boards: 4×4 20/20, 5×5 23/30, 6×6 24/35, 7×7 8/25. The median share decided is 1.00 and the minimum is 0.00.
5. **Calm, correct copy** (D4, U8, X1): shipped. The wrong cell description ("fixed endpoints", from another game) and the developer-voiced info line are replaced. Clue cells now speak "sees N so far". `test_scene` asserts that the old strings are gone.

Dropped: none.

## Files changed

`games/kuromasu-windows/`: `scripts/main.gd`, `scripts/rules.gd`, new `scripts/deduce.gd` and `scripts/skyline.gd` (plus `.uid` files), `i18n/strings.csv`, `DESIGN.md` (G4 gap closed, completed-clue state, deduction trace, night skyline), tests: new `test_clue_done`, `test_deduce` and `test_skyline`, updated `test_undo_fuzz` and `test_scene`, `docs/improvements/ideas-20261204-1103.md`. Also this log and one decision-log line. No shared helper was edited, so the other games were not re-run.

## Tests (Godot 4.7.2 headless, from `games/kuromasu-windows/`)

```bash
G=/Volumes/SSD/godot-4.7.2/Godot.app/Contents/MacOS/Godot
$G --headless --import
for t in tests/test_*.gd; do timeout 180 $G --headless --script res://$t; done
```

Import rc=0. All 25 test files exit rc=0 with no SCRIPT ERROR, Parse Error or FAIL lines. Results include: clue_done 6953/0, deduce 330/0, hints 344/0, levels 883/0, rules 555/0, scene 19/0, skyline 19/0, ui sweep 28/0 (3,000 taps), undo fuzz 609/0 (1,000 moves plus 55 completing undos), pseudo locale 105/0, text size 3/0 (40 controls), contrast 3/0. Logs are in `/Volumes/SSD/game-foundry-builds/kuromasu-final/`. The baseline before the changes was 22/22 rc=0.

Visual check: a windowed Godot capture at 414×896, mid-board on board 39 (`/Volumes/SSD/game-foundry-builds/kuromasu-final/shot-414.png`). It shows the skyline and the ringed finished clues. 375×667 was not captured.

`check_i18n.py` was not run because the store copy did not change.

## Checklist rows moved

G4 (closed known gap, `test_undo_fuzz`), G3 (`test_deduce` soundness, 75/110 forced-only), A2/X1 (ring shape cue, spoken "done"), A6/P2/P3 (skyline, capture), D4/U8 (copy, `test_scene`).

## Not verified

- **Not run:** real iOS or Android devices, simulator, VoiceOver/TalkBack, 375×667 capture, player playtests (age fit not validated), store review.
- **Store:** see the PR and the final report. The repo record (`store/release-status.csv`, 2026-11-29) shows iOS 1.0.0 (4) WAITING_FOR_REVIEW and Android 1.0.0 (3) production completed. This session has no App Store Connect or Play API credentials, so live state was not re-read and no build was uploaded.

## Next suggested idea

Lead the hint's fallback with a connectivity step ("this square must stay white or the white area splits"), since 35 boards need more than the four local rules. Then capture 375×667.
