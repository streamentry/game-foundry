# Stillness Detective (MM-008)

Godot 4.7.2 prototype for research, not a release; demand and 40+ age fit not validated.

A quiet dawn teahouse with one question: why was the window latched from the inside? Five clues come from attention and stillness, not speed.

## How to play

- Hold still for eight seconds to let the dust settle and reveal a ring on the boards.
- Close your eyes, keep the dot near the clock, and hold for four seconds to hear the ticking clue.
- Rest one finger on the steam for five seconds to see the draft.
- Lean in on the latch or the scroll for three seconds each.
- Quick taps or moving the dot start the hold over on Standard. Gentle is more forgiving (see below).
- When all five clues are in the notebook, answer the question. A wrong answer only says "Not quite".

## Settings

- **Standard** (default): holds as written. Movement over 10 px restarts a hold, and on the steam, latch or scroll a lift over 0.25 s does too.
- **Gentle**, for players with hand tremor or less fine motor control: holds are 20% shorter (eight seconds becomes 6.4). Movement under 28 px is ignored. A lift under 0.8 s keeps watch and lean progress. A single tap or large move halves progress; taps or moves again within 1.5 s drain it to zero.
- Gentle is never stricter than Standard. Scripted traces in `tests/test_rules.gd` check this.
- Saves from the earlier "Normal" and "Slow" settings load as Standard and Gentle.

## Verify

```
cd /Volumes/SANDISK-Data/game-foundry/games/stillness-detective
G=/Volumes/SSD/godot-4.7.2/Godot.app/Contents/MacOS/Godot
timeout 180 $G --headless --path . --editor --import --quit
timeout 180 $G --headless --path . --script res://tests/test_rules.gd
timeout 180 $G --headless --path . --script res://tests/test_progress.gd
timeout 180 $G --headless --path . --script res://tests/test_scene.gd
```

## Not built yet

- First-person 3D room and rich sound design (out of scope for this prototype).
- Audio cues for the ticking clue and steam.
- Notebook re-reading: notes can be closed but not reopened.
- Hints, undo, or an accessibility options screen beyond the two settings.
- Playtests with adults aged 40+, and any measured effect of the experience.
- Store listing, icon, export presets and privacy notes.
