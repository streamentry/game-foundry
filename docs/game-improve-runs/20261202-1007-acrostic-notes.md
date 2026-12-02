# Game improve run 20261202-1007 — acrostic-notes

**Game:** Acrostic Notes (`games/acrostic-notes/`). Chosen because it had no earlier game-improve run and is first alphabetically among the Godot games without one (kakuro-compass and good-eye were already done).

**Status of evidence:** code and headless tests only. No windowed capture (`tools/qa_shot.gd`), device, simulator, VoiceOver/TalkBack, adult 40+ playtest or store check was run.

## Five ideas

| # | Idea | Result | Checklist rows |
|---|---|---|---|
| 1 | Gentle letter hint (Undo · Clear · Hint · Check) | **Shipped** | G8, E2 |
| 2 | Finishing a clue selects the next open clue | **Shipped** | F6 |
| 3 | Hardware keyboard play (A–Z, Backspace, arrows, Enter) | **Shipped** | F1, input access |
| 4 | Notebook lists all 12 notes as a journey | **Shipped** | P2, P3 support, X1 (state in words) |
| 5 | Whole-word tap targets on the note + key event list | **Shipped** | U5/touch (partial), E2 |

Idea spec: `games/acrostic-notes/docs/improvements/ideas-20261202-1007.md`.

## Review notes (lead)

- Idea 1: `rules.gd hint()` is pure: it keeps the longest correct prefix, drops the wrong tail and appends the next correct letter; a finished answer is returned unchanged. Hints push onto the undo history, are not counted, scored or saved, and the button is disabled on a finished clue or solved note. `type_letter` and `hint_letter` now share `_settle_letter()`; typing behaviour is unchanged (existing scene test still passes). Action-row separation went from 8 to 6 for the fourth button; text-size and 3,000-tap UI sweep pass.
- Idea 2: after a clue completes (and the note is not solved), the sweep plays on the finished clue and `step_clue(1)` selects the next open one.
- Idea 3: `_unhandled_key_input` ignores echo, Ctrl/Cmd/Alt combinations, open sheets and solved notes.
- Idea 4: unrevealed notes show only their word shape (`R.shape()`, letters as `·`). The open, unfinished note offers "Back to this note" (closes the sheet) instead of restarting it.
- Idea 5: slots no longer take input; each word row does and selects the clue of the nearest linked letter (`R.nearest_linked()`). Effective target = word width × 56 pt. A one-letter linked word is still about 22 pt wide, so U5/touch is only partly closed.
- Lead fix found in review: `_late_pop` was bound to a slot node that can be freed (new note) before the 60 ms delay, logging "Cannot convert argument 1 from Object to Object" during the UI sweep. It is now bound by instance id; the error lines are gone.
- Save format unchanged (version 1, same keys), so old saves load.

## Files changed

`games/acrostic-notes/`: `scripts/rules.gd`, `scripts/main.gd`, `scripts/dock.gd`, `tests/test_rules.gd`, `tests/test_scene.gd`, `DESIGN.md`, `README.md`, `docs/improvements/ideas-20261202-1007.md`.

## Tests (run by the lead, from `games/acrostic-notes/`)

```
G=/Volumes/SSD/godot-4.7.2/Godot.app/Contents/MacOS/Godot; $G --headless --import
for t in tests/test_*.gd; do timeout 180 $G --headless --script res://$t ...; done
```

| Test | rc | Result |
|---|---|---|
| test_contrast | 0 | checks=3 failures=0 |
| test_rules | 0 | Failures: 0 |
| test_safe_area | 0 | checks=7 failures=0 |
| test_scene | 0 | SCENE_FAILURES: 0 |
| test_text_size | 0 | checks=3 failures=0 controls=146 |
| test_ui_sweep | 0 | checks=28 failures=0 taps=3000 |

No SCRIPT ERROR / Parse Error / ERROR lines in any log. Store copy unchanged, so `check_i18n.py` was not needed.

## Not verified

Windowed captures at 414×896 and 375×667, real devices, simulator, screen readers, players aged 40+, store review. Store binaries were **not** built or uploaded (see below).

## Store release

The scheduled prompt's last line asks to release a new version to the App Store and Play Store, but the same prompt states that no store submission or upload is authorised, and the repo requires explicit human authorisation per release. This run did not build, upload or submit anything. A release of these changes needs the founder's go-ahead.

## Next suggested idea

Per-note progress in the save, so opening another note from the Notebook, Daily note or Reread does not discard letters typed in the current unfinished note (pre-existing behaviour, now more reachable through "Open this note").
