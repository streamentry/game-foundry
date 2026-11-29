# Pneuma

Godot 4.7.2 prototype for research, not a release; demand and 40+ age fit not validated.

Pneuma is a paper kite flown through wind currents and gaps, side view. There is no jump button and no joystick: hold to breathe in and the kite rises, let go to breathe out and it glides forward and sinks. Rapid switching raises turbulence and pushes the kite off its line. Steady, slow holds and releases keep turbulence low. Project ID MM-003.

## How to play

- Hold the large button (or the Space key) to rise. Let go to glide and sink.
- Pass through each gap. The gaps narrow across the five courses.
- Quick switching raises the turbulence meter, which buffets the kite. Steady holds and releases keep it low.
- The breath ring grows and shrinks as a suggestion of rhythm. You do not have to follow it.
- Pace: Slow stretches the whole flight, so the same rhythm fits the course at a slower speed.

## Verify

```
cd /Volumes/SANDISK-Data/game-foundry/games/pneuma
G=/Volumes/SSD/godot-4.7.2/Godot.app/Contents/MacOS/Godot
timeout 180 $G --headless --path . --editor --import --quit
timeout 180 $G --headless --path . --script res://tests/test_rules.gd
timeout 180 $G --headless --path . --script res://tests/test_progress.gd
timeout 180 $G --headless --path . --script res://tests/test_scene.gd
```

Last run: `Pneuma rules: 67 checks, 0 failures` (exit 0), `Pneuma progress: 22 checks, 0 failures` (exit 0), `Pneuma scene: 15 checks, 0 failures` (exit 0).

## Layout

- `scripts/breath_rules.gd`: pure flight rules (`new_course`, `new_flight`, `step`, `turbulence`, `passed_gates`, `crashed`, `finished`, `breath_level`).
- `scripts/courses.gd`: five handmade courses of gates.
- `scripts/progress.gd`: saves unlocked courses and pace to `user://pneuma_v1.json`.
- `scripts/main.gd` and `scripts/kite_board.gd`: UI built in code and custom drawing.

## Not built yet

- Microphone breath detection (deferred and off by default; it is a privacy surface).
- Visual check on real iPhone and Android hardware, and the 320 px width.
- Accessibility testing with adults aged 40 and over.
- Sound, haptics, and any art or audio assets (all shapes are original and drawn in code).
- Export presets and store metadata.
- Telemetry or retention instrumentation.
- Tuning from playtests: the gap heights, rise and sink speeds, and turbulence constants are first guesses.
