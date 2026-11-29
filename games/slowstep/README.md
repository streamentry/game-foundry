# Slowstep (MM-009)

Godot 4.7.2 prototype for research, not a release; demand and 40+ age fit not validated.

Slowstep is a walking-meditation (kinhin) cadence game. Each accepted step paints a brush stroke onto a generated ink-wash landscape. Steady, even steps paint clean strokes. Rushed or uneven steps smudge the painting. The walk ends after a set number of steps, and the result shows the painting with clean strokes and smudges only. There is no score, streak or step ranking.

## How to play

- Tap **Step** (or press the space bar) once for each slow step.
- Keep the steps even. The Normal pace expects one step every 1.2 to 2.5 seconds; Slow expects 2.0 to 3.6 seconds.
- Rushing or sudden changes in rhythm smudge the painting. Smudges never end the walk.
- Every fifth clean step shows one short prompt, such as "Notice something blue." Only one prompt shows at a time.
- **App switched** simulates leaving the app, which smudges the painting.
- Pace and Restart start a new walk. The walk is saved between launches.

## Scope of this prototype

Steps are simulated by taps. The prototype does not request GPS, pedometer or motion permissions and does not use the network. The rules take timestamps as input, so a real step sensor could feed the same calls later.

## Safety note for any future real version

- The real version must encourage looking up, not at the screen. Prompts should be heard or felt as much as read.
- It must never prompt, vibrate or ask for attention while the player is crossing a road or near traffic.
- Sensor use would need its own privacy review and explicit permission. This prototype has none of it.

## Verify

Run from `games/slowstep/` (the Godot binary is at `/Volumes/SSD/godot-4.7.2/Godot.app/Contents/MacOS/Godot`):

```sh
G=/Volumes/SSD/godot-4.7.2/Godot.app/Contents/MacOS/Godot
timeout 180 $G --headless --path . --editor --import --quit
timeout 180 $G --headless --path . --script res://tests/test_rules.gd
timeout 180 $G --headless --path . --script res://tests/test_progress.gd
timeout 180 $G --headless --path . --script res://tests/test_scene.gd
```

Each test prints a summary line such as `Slowstep rules: N checks, M failures` and exits 0 only when M is 0.

## Not built yet

- Real step sensing, with a privacy and permission review
- Real device checks for touch, screen reader use and one-handed play
- Adult 40+ playtesting for pace, legibility and prompt wording
- Sound, haptics and reduced-motion settings
- Landscape and tablet layouts
- Store listing, icon and release build
