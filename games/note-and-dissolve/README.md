# Note & Dissolve (MM-004)

Godot 4.7.2 prototype for research, not a release. Demand, adults 40+ fit and playtests are **not validated**. Store listing is a draft, not release approved.

A recognition game inspired by mental noting in vipassana practice: a passing thought is labelled and let go. Thoughts drift from the courtyard edge toward an awareness ring. Name a thought with its button while it is inside the ring. Hold a gold thought to grab it, or swipe across a red one to strike it. Keep the centre clear.

## How to play

- Thoughts drift inward. Press the name button at the bottom (Wanting, Planning, Anger, Worry, Remembering) while the matching thought is inside the ring.
- Hold a gold thought until the ring around it fills to grab it, or tap it and press Hold on. Strike a red thought by swiping across it, or tap it to select it and press Push away (the same result).
- Remembering thoughts can only be named.
- Thoughts that reach the centre add to the clutter count. Five ends the session. A session clears only when every thought has left and none reached the centre.
- Sixty sessions in six named chapters open in order as each is cleared; a finished chapter sets a stone on the courtyard rim. Start again replays the same session. Settings: Pace (Slow is the default and gentler), text size 100/125/150%, reduce motion, stronger contrast.
- Progress and the session in play are saved on this device only.

## Content and difficulty

- 60 sessions generated from their index (`scripts/sessions.gd`): 2 to 5 labels, bursts of 1 to 3 thoughts, a narrowing ring and faster drift.
- Twist, measured on every session on Slow (`tests/test_levels.gd`): naming clears all 60; grabbing only, striking only, both, or doing nothing never clears, and each ends with more clutter. On Normal, scripted naming clears 24 of 60 (the imperfect noter 9); grabbing, striking, both and doing nothing clear none.
- Ramp, scripted imperfect noter (one wrong label in six presses), Slow:

| Sessions | Clear rate | Average clutter |
| --- | --- | --- |
| 1–10 | 100% | 0.00 |
| 11–20 | 100% | 0.00 |
| 21–30 | 100% | 0.00 |
| 31–40 | 80% | 0.30 |
| 41–50 | 70% | 0.40 |
| 51–60 | 0% | 4.40 |

These are scripted players, not people.

## Verify

```sh
G=/Volumes/SSD/godot-4.7.2/Godot.app/Contents/MacOS/Godot
cd /Volumes/SANDISK-Data/mm-wt/note-and-dissolve/games/note-and-dissolve
timeout 180 $G --headless --path . --editor --import --quit
for t in tests/test_*.gd; do timeout 300 $G --headless --path . --script res://$t; echo "exit $?"; done
# Screenshots (needs a GPU; not headless, about 2 minutes):
timeout 400 $G --path . --windowed --resolution 200x200 --script res://tests/capture_screens.gd -- $PWD/docs/screenshots
```

Test scripts: `test_rules.gd` (pure rules, twist on 10 seeds), `test_levels.gd` (60 sessions, twist, ramp), `test_progress.gd` (save, validation, migration, exact resume), `test_copy.gd` (hidden-rule words, hint thresholds, store listing), `test_scene.gd` (screens, unlock, failure and hint, touch gestures on the courtyard at 320x568), `test_layout.gd` (10 sizes at 100% and 150%), `test_fold.gd` (courtyard and name buttons on the first screen at 100%; courtyard at least 40% visible at 150%), `test_contrast.gd` (text pairs at 4.5:1).

## Not validated

- Whether anyone finds the rule unaided, and whether adults 40+ find the game satisfying. See `docs/playtest.md` (not run).
- Demand, keyword volume, store performance and retention. None measured.
- Real devices: no iPhone, Android or notched-device check. Godot 4.7.2 iOS simulator library is x86_64-only in this environment.
- Screen readers (VoiceOver, TalkBack): names are set in code; no pass run.
- Sound and haptics: none in this build.
- The clear ripples, rim stones and Stronger contrast look were reviewed in desktop captures only (414x896, 375x667), not on a device.
- Pace values, burst sizes and the clutter limit are first guesses tuned by scripted players only.

## Files

- `scripts/note_rules.gd`, `scripts/note_catalog.gd`, `scripts/sessions.gd`: pure rules and generated content.
- `scripts/progress.gd`: validated save, migration and resume.
- `scripts/main.gd`, `scripts/ui_builder.gd`, `scripts/palette.gd`, `scripts/copy.gd`: screens, theme and copy.
- `scripts/courtyard_board.gd`: drawing and gestures. `scripts/safe_area.gd`: safe-area insets.
- `docs/game-qa-master-checklist.md`, `docs/playtest.md`, `docs/store/`: evidence, playtest script and store draft.

## Credits

Lora by The Lora Project Authors, SIL Open Font License 1.1 (fonts/OFL.txt).
