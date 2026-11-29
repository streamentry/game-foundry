# The Difficult Guest (MM-010)

Godot 4.7.2 prototype for research, not a release; demand and 40+ age fit not validated.

A late-night tea stall at a crossroads. Five guests come one at a time: an old friend, two strangers and two regulars who test your patience. Each visit is a short conversation with four replies. Listening replies open the guest up. Witty replies are on screen and tempting, and they close the guest down. Reveals go into the Ledger of the Night and persist across nights.

## How to play

- Each reply is either **Listen** (a quieter reply that gives the guest room) or **Witty** (a sharp line with a thick border and amber fill).
- The openness track at the top shows where the guest stands. The diamond marks the point where they open up; the dark cell at the far left means they walk out.
- **Pour tea** is always available. It spends no beat, and it softens the next witty reply.
- Tap a guest's line to finish it at once, or change the Pace setting to Slow or Normal.
- When a guest is done, press Next guest. After five guests, the night's ledger is shown and you can start a new night.

## Verify

```
cd /Volumes/SANDISK-Data/game-foundry/games/difficult-guest
G=/Volumes/SSD/godot-4.7.2/Godot.app/Contents/MacOS/Godot
timeout 180 $G --headless --path . --editor --import --quit
timeout 180 $G --headless --path . --script res://tests/test_rules.gd
timeout 180 $G --headless --path . --script res://tests/test_progress.gd
timeout 180 $G --headless --path . --script res://tests/test_scene.gd
```

## Not built yet

- Visual check on a phone-sized simulator or device, in portrait and landscape, and at large text sizes.
- Playtests with adults 40+; no player sessions have been run.
- Sound, music or any art beyond the drawn stall.
- Localisation; all dialogue is English.
- Further guests or a longer story arc; the night is five guests only.
- Export presets and store metadata.
