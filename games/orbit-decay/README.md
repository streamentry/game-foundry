# Orbit Decay (GF-107): turn-based orbital merge prototype

Game Foundry prototype, Godot 4.7.2, portrait 414 x 896. Research status: **prototype, age fit not validated, demand unknown**. No store submission, no analytics, no account, no network. Nothing is timed.

## What it is

A polar board around a planet: three rings (low, middle, high) of eight sectors. Orbit moves turn the rings (low ring two sectors, middle one, high ring never). Thrust moves pieces outward or inward along their sector with ordinary merge-once slides. Two fast high-tier pieces that collide shatter into debris, which drifts around the planet, destroys small pieces, and can be swept away by a laser broom.

The orbit locks only when the board is full and no thrust can change it at any ring alignment reachable by turning; a full board can still turn, but it spawns nothing.

Rules live in `scripts/rules.gd` (pure, immutable, deterministic xorshift32 RNG stored in the state). The save is `user://orbit-decay_v1.json`.

## Run and test

```bash
G=/Volumes/SSD/godot-4.7.2/Godot.app/Contents/MacOS/Godot
$G --headless --path games/orbit-decay --editor --import --quit
$G --headless --path games/orbit-decay --script res://tests/test_rules.gd
$G --headless --path games/orbit-decay --script res://tests/test_progress.gd
$G --headless --path games/orbit-decay --script res://tests/test_scene.gd
$G --headless --path games/orbit-decay --script res://tests/test_safe_area.gd
$G --headless --path games/orbit-decay --script res://tests/test_sim.gd
```

Regenerate the icon set with `python3 games/orbit-decay/tools/make_icon.py` (Pillow).

## Research status

- Testable hypothesis: a familiar swipe-to-merge loop with one new rule (orbits and Kessler debris) is explainable in one sentence to adults 40+ and makes them want another run.
- Falsification: five adults aged 40+ play for five minutes unaided; fewer than three can state the new rule, or fewer than three want another run, and the variant is parked.
- Simulation (`test_sim.gd`, random legal-move policy, 200 seeded games, cap 2000 moves) is a rules-health check only, not evidence of fun. Its output is recorded in the final report of the build.
- Demand, retention, age fit, trademark clearance of the name: all `unknown` / `not run`.

## Strongest criticism

The rule set is clever on paper but may read as a physics puzzle with arbitrary rules. Players must learn three ring speeds, a collision rule and a drift rule before the game shows its value, and an adult who only wants a relaxing merge game may bounce off. The game also has no evidence yet that the orbital metaphor beats a plain swipe merge.
