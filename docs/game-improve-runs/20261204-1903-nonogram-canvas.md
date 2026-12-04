# Game improve run 20261204-1903: Nonogram Canvas

- **Game:** `games/nonogram-canvas` (never improved before; first alphabetically among never-improved Godot games).
- **Proposal:** `games/nonogram-canvas/docs/improvements/ideas-20261204-1903.md` (status: proposal, not player-validated).
- **Branch:** `feat/game-improve-nonogram-canvas-20261204-1903`. No open game-improve PR or lock at start.

## The five ideas

| # | Idea | Result | Rows |
|---|---|---|---|
| 1 | Clues that confirm themselves (done clue + current line ring) | **Shipped.** StyleBoxFlat has one border colour, so a done clue's whole border is `success` (3 px on the board side, 1 px elsewhere) instead of a single coloured edge. | X1, A2, G1, F6 evidence |
| 2 | Tap mode: Cycle · Fill · Cross | **Shipped.** Default stays Cycle; old settings files load as Cycle. | U3, X2, F2 evidence; U7 |
| 3 | Clean picture reveal | **Shipped.** Lead changed copy from "It is called X." to "You drew: X." The phrase "Picture revealed!" stays because `test_daily_flow` asserts it. | A6, H5 evidence |
| 4 | My pictures gallery | **Shipped.** Lead tinted empty thumbnail squares `surface_alt` so pictures read as small canvases. | P2 evidence strengthened, A6, L9 |
| 5 | First-board coach | **Shipped.** Agent added: saves with `unlocked>1` never see it. | H1/H2/H3 support (playtest still needed) |

Lead fix to test isolation: `test_ui_sweep` (3,000 random taps) can press the new tap-mode button and leave Fill mode saved, which made `test_chapters` fail in a later run. `test_chapters`, `test_scene`, `test_undo_fuzz`, `test_clue_state`, `test_daily_flow` and `test_daily_resume` now delete `user://settings.json` on setup (they already deleted the progress file). No assertion was changed.

## Files changed (all in `games/nonogram-canvas/` unless noted)

- New: `scripts/tap_mode.gd`, `scripts/gallery.gd`, `scripts/coach.gd`, `tests/test_clue_state.gd`, `tests/test_tap_mode.gd`, `tests/test_reveal.gd`, `tests/test_gallery.gd`, `tests/test_coach.gd` (with `.uid` files), `docs/improvements/ideas-20261204-1903.md`.
- Changed: `scripts/main.gd` (524 → 767 lines), `i18n/strings.csv` (new English keys), `DESIGN.md`, six tests (settings reset on setup only).
- Repo: `docs/research/decision-log.md`, this log.
- Save compatibility: progress file untouched (version 1). New optional keys/files: `"tap_mode"` in `settings.json`, `user://coach.json`.

## Tests (run by the lead, outside the sandbox, from `games/nonogram-canvas/`)

```
G=/Volumes/SSD/godot-4.7.2/Godot.app/Contents/MacOS/Godot; $G --headless --import
for t in tests/test_*.gd; do timeout 180 $G --headless --script res://$t > /Volumes/SSD/game-foundry-builds/$(basename $t).log 2>&1; echo "$t rc=$?"; grep -E "SCRIPT ERROR|Parse Error|FAIL" ...; done
```

Import rc=0. 27/27 test files rc=0 with no SCRIPT ERROR / Parse Error / FAIL lines, on three consecutive full runs after the isolation fix (first run before it: `test_chapters` rc=1, see above). New: clue_state 41, tap_mode 34, reveal 59, gallery 26, coach 45 checks, 0 failures.

Captures (desktop renderer, 414×896 and 375×667, reviewed by the lead, not committed): first launch with coach, mid-board with a done row clue and a current-line ring, solved clean picture, My pictures sheet.

No shared template touched. Store copy unchanged (level count stays 130), so `check_i18n.py` not needed. No image generation was needed this run (no new icon or store art).

## Not verified

- Real iOS/Android devices, notch safe area, VoiceOver/TalkBack: **not run**.
- Adults 40+ playtest: **not run** (age fit not validated). Whether the coach shortens time to first move, or anyone uses tap modes or the gallery, is unknown.
- Store: see the PR / final report for release state this run.
- `main.gd` is 767 lines, close to the 800 guideline; next run should move the gallery sheet builder into `gallery.gd`.

## Next suggested idea

Move the gallery sheet out of `main.gd`; then add a per-chapter "framed picture" moment on the tenth solve (chapter collage in the gallery), and test 7×7 boards with a zoomed precise-input mode (U3).
