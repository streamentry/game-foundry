# Stillness Detective (MM-008)

Godot 4.7.2 prototype, playtest-ready for research. Not a release. Demand and adults 40+ fit are **not validated**; no playtest has run (`docs/playtest.md`).

Five cases, each one quiet room with five clues to find and a three-option question. Case 1 is open; solving a case opens the next.

## How to play

- **Touch and hold** an object in the room to rest your finger on it. The ring on the object and the bar under the room show progress.
- **Close eyes** dims the room. Listen near the object you want to follow.
- The **notebook** lists the clues you have found. The note shows the one you just found; Close note keeps it in the notebook.
- When all five clues are in, answer the question. A wrong answer only says "Not quite".
- **Menu**: case list, how to play again, Standard or Gentle, text size (100, 125, 150%), reduce motion, high contrast, sound, vibration, and restart this case.
- Solved cases keep a **case file** in the case list: the evidence, the finding and the closing line.
- Found clues and your settings are saved on the device, and survive a restart. Holds in progress do not.

## Settings

- **Standard** (default): holds as written. Movement over 10 px restarts a hold; on watch or lean, a lift over 0.25 s does too.
- **Gentle**: holds are 20% shorter. Movement under 28 px is ignored. A lift under 0.8 s keeps watch and lean progress. A single stray halves progress; strays close together restart it.
- Gentle is never stricter than Standard. Checked per clue in `tests/test_rules.gd` and `tests/test_cases.gd`.
- Saves from the earlier prototype (one case, "normal" or "slow") load as Standard or Gentle.

## Cases and difficulty ramp

Figures from `tests/test_cases.gd` (ramp lines). Hold times are on Standard; Gentle is 0.8 times these.

| Case | Title | Clue techniques, in order | Longest hold | Total hold | Smallest target radius (room units) | Chained clues |
| --- | --- | --- | --- | --- | --- | --- |
| 1 | The Teahouse Window | settle, dim, watch, lean, lean | 8.0 s | 23.0 s | 70 | 0 |
| 2 | The Sleeper Compartment | settle, watch, dim, lean, lean (bell pull after wool) | 9.0 s | 27.0 s | 44 | 1 |
| 3 | The Attic Bell | settle, dim, watch, lean, lean (clapper cloth after fibre) | 9.0 s | 27.5 s | 44 | 1 |
| 4 | The Bookbinder's Bench | settle, watch, dim, lean, lean (ledger stub after cut) | 9.0 s | 27.5 s | 44 | 1 |
| 5 | The Lakeside Boathouse | settle, watch, dim, lean, lean (painter cut after empty hook) | 9.5 s | 29.0 s | 44 | 1 |

Each target's touch area is at least 48 px at the smallest room scale used in the layout audit (0.55). Every case is a distinct room drawn from simple shapes in `scripts/cases/`.

## Verify

```
cd games/stillness-detective
G=/Volumes/SSD/godot-4.7.2/Godot.app/Contents/MacOS/Godot
timeout 180 $G --headless --path . --editor --import --quit
for t in tests/test_*.gd; do timeout 400 $G --headless --path . --script res://$t; echo "exit $?"; done
# screenshots (needs a GPU, not headless; about two minutes)
timeout 400 $G --path . --windowed --resolution 200x200 --script res://tests/capture_screens.gd -- $PWD/docs/screenshots
```

Tests: `test_rules` (teahouse rule traces), `test_cases` (every clue in every case: still input reveals, restless input never does, Gentle never later than Standard over eight traces; per-seed policy checks for grasping, fighting and dodging; question checks; ramp; hidden-rule wording; hints), `test_progress` (save round trip, corruption, wrong types, version 1 migration, unlocks, resume), `test_scene` (onboarding, settings, touch on the room, overlays, hints, capture, unlock and resume), `test_layout` and `test_fold` (10 viewports at 100% and 150% text), `test_contrast` (palette pairs at 4.5:1).

Last run (2026-12-10): all twelve scripts exit 0 with no `SCRIPT ERROR`, `Parse Error` or `FAIL` lines (2,928 checks). Earlier run: all seven scripts exit 0 with no `SCRIPT ERROR`, `Parse Error` or `ERROR:` lines (1606 + 11 + 140 + 560 + 44 + 129 + 77 checks).

## Files

- `scripts/case_rules.gd`: pure rules. `scripts/case_library.gd`: the case registry. `scripts/cases/`: one file per case (data only).
- `scripts/progress.gd`: save version 2 with version 1 migration. `scripts/copy.gd`: all player text and the hidden-rule word list.
- `scripts/main.gd`: screens, overlays, settings and save wiring. `scripts/room_view.gd`: drawing and touch input. `scripts/palette.gd` and `scripts/theme_builder.gd`: colours and the one theme. `scripts/safe_area.gd`: safe-area insets.
- `docs/screenshots/`: 1x captures at each audit size and text scale (first run and play state).
- `docs/store/en-US.json` and `docs/store/STORE.md`: draft store copy, not release approved.
- `docs/game-qa-master-checklist.md`: the QA checklist with this game's status.
- `export_presets.cfg`: Web Playtest preset only.

## Credits

IBM Plex Serif by IBM Corp. (Copyright 2017 IBM Corp. with Reserved Font Name "Plex"), SIL Open Font License 1.1 (fonts/OFL.txt).

## Not validated

- Whether anyone aged 40+ finds the hidden rule unaided, or describes it as intended. No sessions have run.
- Device behaviour. No physical phone or iOS Simulator run (the Godot 4.7.2 simulator library is x86_64-only on this machine). Layouts are checked headless at 10 viewports.
- Keyword demand, store performance, retention. None measured.

## Not built yet

- Analytics, daily play, monetisation, translations, store icon.
- A breather case, more than five cases, and a generated level set.
