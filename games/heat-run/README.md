# Heat Run

Heat Run is a turn-based caper merge puzzle set in the fictional harbour town of Port Saltmere. Each swipe is one turn. Your best jobs raise Heat, and at 5 Heat a Patrol car rolls in and walks against your swipe. Nobody is hurt; getting caught only knocks a job down a level.

**Status: prototype. Age fit not validated. Demand unknown.** This is a research build (`GF-101`, founder-directed merge-grid variant), not a production approval.

## Run

Godot 4.7.2 (the pinned version).

```bash
G=/Volumes/SSD/godot-4.7.2/Godot.app/Contents/MacOS/Godot
$G --headless --path games/heat-run --editor --import --quit
$G --headless --path games/heat-run --script res://tests/test_rules.gd
$G --headless --path games/heat-run --script res://tests/test_progress.gd
$G --headless --path games/heat-run --script res://tests/test_scene.gd
$G --headless --path games/heat-run --script res://tests/test_safe_area.gd
$G --headless --path games/heat-run --script res://tests/test_sim.gd
```

Open `games/heat-run/project.godot` in the Godot editor and press F5 to play. Controls: swipe (40 px minimum), on-screen arrows, or arrow keys and WASD.

Regenerate the icon set with `python3 games/heat-run/tools/make_icon.py` (needs Pillow).

## Tests

- `test_rules.gd`: slide and merge-once semantics, heat and cooling, Patrol steps, busts and blocking, Getaway Car and Crew, spawn odds over thousands of seeds, no-change moves, game over, undo, immutability and determinism, and save-data validation.
- `test_progress.gd`: round trip, atomic write, and rejection of garbage and tampered files.
- `test_scene.gd`: the screen builds and keyboard, on-screen arrows, pointer swipes and Undo each change the board and save.
- `test_safe_area.gd`: the vendored safe-area helper (copied unchanged from `games/sliding-tiles`).
- `test_sim.gd`: 200 seeded random-policy games; every state validates and every undo restores exactly.

## Files

- `scripts/rules.gd`: pure rules, immutable API (`new_game`, `apply_move`, `undo`).
- `scripts/catalog.gd`: names, glyphs and palette.
- `scripts/progress.gd`: `user://heat-run_v1.json`, versioned, validated, atomic.
- `scripts/board_view.gd`: board rendering and swipe detection.
- `scripts/main.gd`, `scenes/main.tscn`: screen layout and input routing.
- `tools/make_icon.py`: icon generator.

## Research status

Testable hypothesis: a one-sentence rule (patrols walk against your swipe) makes the familiar merge loop feel fresh rather than confusing, for adults 40+. Falsification follows the parent spec: five adults aged 40+ playing for five minutes unaided; park the variant if fewer than three can state the rule in their own words or want another run.

Simulation (`test_sim.gd`, 200 seeded random-policy runs): all 200 ended in game over, median 108 moves, max 367. The stop rule parks a variant at a median under 30 moves; this clears it, but a random policy says little about human play.

Not measured: search demand, adult-40+ fit in any age band, retention, sharing, trademark clearance of "Heat Run".

## Strongest criticism

The rule is easy to state and hard to feel. Patrols move against the swipe, so a corner strategy fails, but a player who only watches the Patrol count may never notice the mechanic that is supposed to be the point. The Heat meter, the Patrol count and the status line compete for attention on one screen. Until adults 40+ have played it unaided, the claim that it is "fresh, not confusing" is untested. The icon, palette and copy are original, but the core loop is still a classic slide-and-merge; the differentiation is one rule, and rules can be copied.
