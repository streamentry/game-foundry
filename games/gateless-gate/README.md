# The Gateless Gate (MM-006)

Godot 4.7.2 prototype for research, not a release; demand and 40+ age fit not validated.

A short sequence of six single-screen Zen koan paradoxes, drawn with simple shapes. Each room traps the
goal-seeking presses that would work in an ordinary maze. The solution comes from doing something that looks like
the wrong move: stepping away, putting something down, sitting, or waiting.

## How to play

- Use the four large direction buttons, or tap a square to step one square toward it.
- The figure cannot pass walls, a guardian, or a shut way. A refused press says why and does not change the room.
- SIT, PUT DOWN and WAIT are extra verbs. Hints appear after you have tried for a while.
- Rooms run in order. Passed rooms unlock the next one, and Previous Room lets you revisit any room you have reached.
- Pace (Slow or Normal) only changes how long the stillness ring takes. Nothing in the game is timed against you.

## Room 4: The Mirror

Every direction is reversed while the glass is up, and a wall runs across the whole room in the reflection (drawn
faint, with an outline). No sequence of moves, puts, chest actions or waiting reaches the exit while it holds; a
press into it says the glass shows a wall. Stop pressing, then SIT: the glass and its wall clear together, and a
straight path up and right reaches the exit. The rules tests search every reachable state to prove both halves.

## Verify

```
cd /Volumes/SANDISK-Data/game-foundry/games/gateless-gate
G=/Volumes/SSD/godot-4.7.2/Godot.app/Contents/MacOS/Godot
timeout 180 $G --headless --path . --editor --import --quit
timeout 180 $G --headless --path . --script res://tests/test_rules.gd
timeout 180 $G --headless --path . --script res://tests/test_progress.gd
timeout 180 $G --headless --path . --script res://tests/test_scene.gd
```

Each test prints a summary line such as `Gateless Gate rules: N checks, M failures` and exits 0 only when M is 0.

## Not built yet

- Art, sound, and any finished visual identity; the board is plain shapes and colour.
- Playtesting with adults 40+ (age band recorded per session), including readability at 150% text size.
- Landscape and tablet layouts, and VoiceOver or TalkBack labels for the board.
- Store metadata, privacy notes, and any export preset.
- More rooms. Six is the prototype scope; the paradox content is the expensive part to scale.
- Confirmation that the stillness and mirror rules feel like a puzzle rather than a frozen or broken screen.
