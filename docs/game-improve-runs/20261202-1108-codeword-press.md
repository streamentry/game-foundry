# Game improve run 20261202-1108 — codeword-press

**Game:** Codeword Press (`games/codeword-press/`). Chosen because it is first alphabetically among the Godot games with no earlier game-improve run (kakuro-compass and good-eye were already done).

**Status of evidence:** code and headless tests only. No windowed capture (`tools/qa_shot.gd`), device, simulator, VoiceOver/TalkBack, adult 40+ playtest or store check was run.

## Five ideas

| # | Idea | Result | Checklist rows |
|---|---|---|---|
| 1 | Gentle code hint (Undo · Clear · Hint · Check) | **Shipped** | G8, E2 |
| 2 | Next open code after a fresh letter; Undo reselects the changed code | **Shipped** | F6, G4 |
| 3 | Today's press in the menu (no streaks) | **Shipped** | P3 (partial), P2 |
| 4 | Hardware keyboard play | **Shipped (letters, Backspace, Ctrl/Cmd+Z; arrows/Tab best-effort)** | F1, input access |
| 5 | 1,000-step undo stress, old-save compatibility test, key event list | **Shipped** | G4, E2 |

Idea spec: `games/codeword-press/docs/improvements/ideas-20261202-1108.md`.

Implementation: three Haiku agents for code (rules helpers + rule tests; hint/advance/undo in main.gd; daily + keyboard in main.gd) and one for the new `tests/test_journey.gd`. Ideas 1–4 were grouped because they all touch `main.gd`/`rules.gd`; the agents ran one after another on `main.gd`.

## Review notes (lead)

- `rules.gd` gains pure helpers `used_codes`, `hint`, `next_open`, `step_code`, `daily_index`; none mutate inputs (tested). `solve_count` and all existing rule checks are untouched. Hint walks from blank to solved on all 16 presses in ≤ 26 steps and never proposes a given.
- Hint goes through `put()`, so it lands on the undo history, ripples, chimes words and completes the press normally. Not counted, limited or saved. Disabled on a printed press.
- Auto-advance only after filling an empty code on an unfinished press; the ripple still plays on the filled code.
- Lead fix in review: the agent's menu copy promised arrow keys. Godot's GUI focus navigation consumes arrows and Tab whenever a button holds focus, so `_unhandled_key_input` does not see them then. Menu copy now promises only letters and Backspace; DESIGN.md records the limitation.
- "Clear code" button relabelled "Clear" so four actions fit at 375 px; store copy says "clear code" as a description, which stays accurate, so store copy was not changed.
- Save format unchanged (version 1, same keys); `test_journey` loads an old-format save.
- P3 is only partly closed: 16 presses, so the daily repeats every 16 days, and there is deliberately no forgiving-streak counter.

## Files changed

`games/codeword-press/`: `scripts/rules.gd`, `scripts/main.gd`, `tests/test_rules.gd`, `tests/test_scene.gd`, `tests/test_journey.gd` (new), `DESIGN.md`, `README.md`, `docs/improvements/ideas-20261202-1108.md`.

## Tests (run by the lead, from `games/codeword-press/`)

```
G=/Volumes/SSD/godot-4.7.2/Godot.app/Contents/MacOS/Godot; $G --headless --import
for t in tests/test_*.gd; do timeout 180 $G --headless --script res://$t > /Volumes/SSD/game-foundry-builds/$(basename $t).log 2>&1; ...; done
```

| Test | rc | Result |
|---|---|---|
| test_contrast | 0 | checks=3 failures=0 |
| test_journey | 0 | JOURNEY_FAILURES: 0 |
| test_rules | 0 | Failures: 0 |
| test_safe_area | 0 | checks=7 failures=0 |
| test_scene | 0 | SCENE_FAILURES: 0 |
| test_text_size | 0 | checks=3 failures=0 controls=141 |
| test_ui_sweep | 0 | checks=28 failures=0 taps=3000 |

No SCRIPT ERROR / Parse Error / ERROR lines in any log. `python3 tools/check_niche_playtest_content.py` rc=0. Store copy unchanged, so `check_i18n.py` was not needed.

## Not verified

Windowed captures at 414×896 and 375×667, real devices, simulator, screen readers, hardware keyboard on a real tablet, players aged 40+, store review. Store binaries were **not** built or uploaded (see below).

## Store release

The scheduled prompt's last line asks to release a new version to the App Store and Play Store, but the same prompt states that no store submission or upload is authorised and that store binaries must not be built, and the repo requires explicit human authorisation per release. This run did not build, upload or submit anything. A release needs the founder's go-ahead.

## Next suggested idea

A2 grayscale capture of the selected-code state (copper fill vs cream) and a "wrong" mark after Check that is shape-based rather than only a count — needs a design decision because Check deliberately does not name wrong codes.
