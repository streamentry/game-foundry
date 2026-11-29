# Note & Dissolve (MM-004)

Godot 4.7.2 prototype for research, not a release; demand and 40+ age fit not validated.

A top-down recognition game inspired by the mental-noting practice in vipassana meditation, where a passing thought is briefly labelled and let go. Thoughts drift in from the courtyard edge toward an awareness ring. Press the matching label while a thought is inside the ring to note it and let it dissolve.

## How to play

- Thoughts drift inward. A thought inside the ring can be noted: press its label button at the bottom (Wanting, Planning, Anger, Worry, Remembering).
- A gold thought can be grabbed: hold it. A red thought can be struck: tap it. Both split it into two smaller thoughts of the same kind, and a grab shows a number that fades. That number is not a score.
- A wrong label does nothing harmful; the thought keeps drifting.
- Thoughts that reach the centre unnoticed add clutter. Five clutter ends the session. Noting every thought clears the wave.
- Pace: Slow or Normal. Changing pace restarts the same thoughts.

## Verify

```sh
G=/Volumes/SSD/godot-4.7.2/Godot.app/Contents/MacOS/Godot
cd /Volumes/SANDISK-Data/game-foundry/games/note-and-dissolve
timeout 180 $G --headless --path . --editor --import --quit
timeout 180 $G --headless --path . --script res://tests/test_rules.gd
timeout 180 $G --headless --path . --script res://tests/test_progress.gd
timeout 180 $G --headless --path . --script res://tests/test_scene.gd
```

## Not built yet

- Safe-area insets for notched phones; landscape and tablet layouts.
- Multi-touch handling and a true swipe gesture for striking (current input is tap or press).
- Sound, haptics, reduced-motion option, and text scaling beyond the fixed 22 px size.
- Visual check on a real device and playtests with adults 40+ (age band recorded per session).
- Tuned wave length, pace values and the clutter limit: all are first guesses.
- Any achievements, store metadata or icon.
