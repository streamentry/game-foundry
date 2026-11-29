# Stomplands (GF-104) — prototype

A turn-based merge puzzle on a 5x5 city. Merge Skyscrapers to hatch your Giant, and every step it takes crushes buildings into rubble and adds power. Original rules and art; no franchise references.

**Research status:** prototype, `age fit not validated`, demand unknown, retention unknown, trademark clearance of the name `not run`. No store submission.

## Run

```bash
G=/Applications/Godot.app/Contents/MacOS/Godot   # or your Godot 4.7.2 binary
$G --path games/stomplands                      # open the game
```

## Test

```bash
$G --headless --path games/stomplands --editor --import --quit
$G --headless --path games/stomplands --script res://tests/test_rules.gd
$G --headless --path games/stomplands --script res://tests/test_progress.gd
$G --headless --path games/stomplands --script res://tests/test_scene.gd
$G --headless --path games/stomplands --script res://tests/test_safe_area.gd
$G --headless --path games/stomplands --script res://tests/test_sim.gd
```

Each test prints `<Name>: N checks, M failures` and exits 0 or 1.

`test_sim.gd` runs 200 seeded random-policy games. The last run gave a median of 164.5 moves, and all 200 games hatched a Giant.

## Regenerate the icon

```bash
python3 games/stomplands/tools/make_icon.py
```

## Rules in one paragraph

Swipe, press an arrow, or use the keyboard. Buildings and rubble slide (Giants are walls), then your Giant steps one cell, then each Wild Giant steps toward your highest building. Equal buildings merge; two Skyscrapers hatch your Giant (power 3). Crushed Skyscrapers add power. Giants fight on contact; the higher power wins. Wild Giants arrive every 25 moves after the first hatch. The game ends when no move changes the board.

## Decisions where the spec was silent

- A Giant hatched on a move stands still for that move.
- Hatch is blocked if its 2x2 would overlap a Wild Giant, so the two Skyscrapers bump.
- Hatch scores 32 points; absorbed buildings score their value.
- Crushed buildings give no points; only Skyscrapers add power.
- Crushed buildings become Rubble in the vacated cells in reading order.
- Wild Giant power is 3 plus the Wild Giants you have defeated. Ties keep a power of at least 1.
- A new Wild Giant waits and retries each move if no edge 2x2 is free.
- Wild Giants step toward the first highest building in reading order and are blocked by any Giant.
- Spawns happen after the Wild Giant arrival step; game over is checked after the spawn.

## Strongest criticism

The rules are learnable in one paragraph, but the visible result of most moves is small. Without a test with adults 40+ it is unknown whether crushing and hatching feel satisfying or just destructive. The city-destruction theme may also read as off-tone for the target audience. Test with five adults aged 40+ before adding anything.

## Not done

- Screenshots and real-device playtest not captured; layout is checked headlessly only.
- Export presets are copied from `sliding-tiles`; the iOS provisioning profile is blank and the bundle id is `com.streamentry.stomplands`, so the signing setup must be done before any build.
- No trademark clearance run.
