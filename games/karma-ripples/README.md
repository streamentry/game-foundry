# Ripples

Godot 4.7.2 prototype for research, not a release; demand and 40+ age fit not validated.

Ripples is MM-007 from the mindful-mechanics concept list: a small village square runs a fixed 60-second loop of eight villagers. Without help it jams. You place at most one small intention on one villager at one moment, then watch the same chain play out every time. You cannot control anyone.

## How to play

- Pick a scene (three handmade squares), an intention (Patience, Hold the door, Hold back the insult, Offer help), a villager and a moment in the loop.
- Press Place intention, then Play. Or press Step one tick to advance one half-second at a time.
- Pace sets the speed: slow is one tick a second, normal is two ticks a second (a full loop in 60 s).
- At the end, the count of upset villagers and a cause-to-effect list show what led to what.
- Circles are calm, squares are irritated, triangles are upset. A ring marks the villager you chose.

## Verify

Run from this folder (the Godot binary path matches the monorepo setup):

```sh
G=/Volumes/SSD/godot-4.7.2/Godot.app/Contents/MacOS/Godot
timeout 180 $G --headless --path . --editor --import --quit
timeout 180 $G --headless --path . --script res://tests/test_rules.gd
timeout 180 $G --headless --path . --script res://tests/test_progress.gd
timeout 180 $G --headless --path . --script res://tests/test_scene.gd
```

Last recorded results:

- `Ripples rules: 84 checks, 0 failures` (exit 0, about 25 s headless)
- `Ripples progress: 18 checks, 0 failures` (exit 0)
- `Ripples scene: 22 checks, 0 failures` (exit 0)

## Measured difficulty

`scripts/karma_placements.gd` enumerates every legal single placement (8 villagers x 4 intentions x 120 ticks = 3840 per scene) and runs each one. Outcomes compare the upset count at the end with the no-intention baseline:

| Scene | Baseline upset | Full (0 upset) | Partial | None | Worse | Villagers with partial results |
| --- | --- | --- | --- | --- | --- | --- |
| 0 Bread Day | 4 | 213 (5.5%) | 194 | 3433 | 0 | 8 |
| 1 Rain at the Well | 4 | 16 (0.4%) | 75 | 3749 | 0 | 7 |
| 2 Fair Day | 4 | 52 (1.4%) | 45 | 3743 | 0 | 4 |

Scene 1 before the redesign had 24 full, 4 partial (2 villagers), 3611 none and 201 worse placements, with a baseline of 3. Targets checked in `tests/test_rules.gd`: a meltdown with no intention, at least one full solution, full under 10%, at least six partial placements across at least three villagers.

## Not built yet

- No device runs, no player sessions, no accessibility review with adults 40+.
- Difficulty is measured only by the rules enumeration above, not by players.
- No sound, art assets or animation beyond the tick-by-tick board.
- No cross-scene scoring or unlock path; progress only records which scenes were untangled.
- No export presets or store listing.
