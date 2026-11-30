# Game improve run 20261130-1203 — battleship-harbor

**Game:** Battleship Harbor (`games/battleship-harbor/`). Chosen because it had never had a game-improve run and has the most open U2 failure. Kakuro-compass and good-eye were not chosen: both were improved by earlier runs.

**Status of evidence:** code and headless tests only. No device, simulator, adult 40+ playtest, VoiceOver or store check was run.

## Five ideas

| # | Idea | Result | Checklist rows |
|---|---|---|---|
| 1 | Name the placement problem (touching diagonal ships, bent ship, ship longer than 3) | **Shipped** | G2, D4, G1 |
| 2 | Non-spoiling Hint button (one sound deduction, no state change) | **Shipped** | G8 |
| 3 | Restart can be undone | **Shipped** | G4 |
| 4 | Cell captions at 16 px (U2) | **Dropped — not achieved.** "WATER" at 16 px measures 54 px; usable width in a 53 px cell is 45 px, and 56 px cells give 48 px. Widening the grid overflows the 382 px budget. Stays at 14 px. | U2 stays **Fail** |
| 5 | "Harbors found: N of 60" with optional `solved` save key | **Shipped** | P2, P1 |

Idea spec: `games/battleship-harbor/docs/improvements/ideas-20261130-1203.md`.

## Files changed

- `games/battleship-harbor/scripts/rules.gd` — `violation()`, `hint()`, `hint_text_none()`, `status()` now reports violations.
- `games/battleship-harbor/scripts/main.gd` — Undoable Restart; Hint button, highlight and text; violation-driven shake and error colour; harbors-found label; hint cleared on tap, undo, restart, level change.
- `games/battleship-harbor/scripts/progress.gd` — optional `solved` list, `solved_count()`; save version stays 1, old saves load with `solved == []`.
- `games/battleship-harbor/tests/test_rules.gd`, `test_scene.gd`, `test_progress.gd` — new checks (listed below).
- `games/battleship-harbor/DESIGN.md` — states table rows, button list, new section 11.
- `games/battleship-harbor/docs/improvements/ideas-20261130-1203.md` — ideas proposal.
- `docs/research/decision-log.md` — one line.

## Test commands and results

Run from `games/battleship-harbor/` after `godot --headless --import` (exit code 0 for all):

```
G=/Volumes/SSD/godot-4.7.2/Godot.app/Contents/MacOS/Godot
for t in tests/test_*.gd; do $G --headless --script res://$t; echo "$t rc=$?"; done
```

- Baseline before changes: test_levels 361/0, test_motion 11/0, test_progress 41/0, test_rules 366/0, test_safe_area 7/0, test_scene 15/0.
- Final (combined): test_levels rc=0 361 checks 0 failures; test_motion rc=0 11/0; test_progress rc=0 72/0; test_rules rc=0 4940/0; test_safe_area rc=0 7/0; test_scene rc=0 18/0. No SCRIPT ERROR or Parse Error lines.
- The hint soundness check runs against all 60 unique solutions. In an information-only count, applying hints alone (no guessing) finished **35 of 60** boards.

## Checklist rows moved (evidence)

- G4: Restart now undoable (scene test "Undo brings back marks cleared by Restart").
- G8: Hint exists and is sound (4,940 rule checks, 60-board soundness).
- G2/D4: violation messages for touch, bend and length (test_rules: 16 checks).
- P2: harbors-found count (test_progress: 6 new checks).
- U2: **not moved** (Fail stays).

## Not verified

- Device, simulator, touch and layout on 320/414 px (no rendering was run; the chart width was not changed).
- Adults 40+ playtest; whether the hint is too thin to matter; whether message text is read.
- VoiceOver/TalkBack labels for the new Hint button (accessibility_name set to "Hint").
- Store copy and level count are unchanged (60).

## Next suggested idea

Make captions legible by changing the layout, not only the font size: for example, a two-line caption or a wider chart on phones. Measure with `ThemeDB.fallback_font.get_string_size` before changing geometry, as this run did.
