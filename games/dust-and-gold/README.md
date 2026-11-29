# Dust & Gold

Godot 4.7.2 prototype for research, not a release; demand and 40+ age fit not validated.

Concept MM-001 from `docs/ideas/mindful-mechanics-2026-11-29.md`: a small garden where every placed tile ages, turns to grey dust, and eventually locks the board. The Sweep clears the garden and banks points.

## How to play

- Choose Stone, Reed or Pool, then tap an empty square to place it. Each placement is one turn.
- Every turn, every tile ages. Tiles fade after a few turns and turn to grey dust after six.
- Dust blocks its square. When 18 squares hold dust, the garden locks.
- Sweep clears the whole garden. Tap it twice to confirm. The points banked depend on how beautiful the garden is at that moment.
- Banked points unlock palettes. Pace sets how fast fading looks; it does not change the rules.

## Verify

Run from this folder (`G` is the Godot 4.7.2 binary):

```
G=/Volumes/SSD/godot-4.7.2/Godot.app/Contents/MacOS/Godot
cd /Volumes/SANDISK-Data/game-foundry/games/dust-and-gold
timeout 180 $G --headless --path . --editor --import --quit
timeout 180 $G --headless --path . --script res://tests/test_rules.gd
timeout 180 $G --headless --path . --script res://tests/test_progress.gd
timeout 180 $G --headless --path . --script res://tests/test_scene.gd
```

Last run: rules 65 checks, 0 failures; progress 20 checks, 0 failures; scene 20 checks, 0 failures.

## Not built yet

- Visual check on a real phone and on 320/768/1024 widths; the layout has only been run headless.
- Adult 40+ playtest (5-minute unguided session, age band recorded) to see whether players find the sweep rule unprompted.
- Sound, haptics and screen-reader labels for the board squares.
- Keyboard or switch control for placing tiles (touch and mouse only).
- Tuning of the scoring constants against playtest data.
- Store listing, privacy notes and any export preset.
