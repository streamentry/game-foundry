# Stomplands (GF-104) — prototype

A turn-based merge puzzle on a 5x5 city. Merge Skyscrapers to hatch your Giant, and every step it takes crushes buildings into rubble and adds power. Original rules and art; no franchise references.

**Research status:** prototype, `age fit not validated`, demand unknown, retention unknown, trademark clearance of the name `not run`. No store submission. The QA status of every checklist item is in `docs/game-qa-master-checklist.md`.

## Run

```bash
G=/Applications/Godot.app/Contents/MacOS/Godot   # or your Godot 4.7.2 binary
$G --path games/stomplands                      # open the game
```

## Test

```bash
G=/Volumes/SSD/godot-4.7.2/Godot.app/Contents/MacOS/Godot   # Godot 4.7.2
$G --headless --path games/stomplands --editor --import --quit
for t in test_rules test_progress test_settings test_scene test_glyphs test_cell_fit test_touch test_access test_safe_area test_sim test_greedy_sim test_events test_hint test_records test_motion test_undo_stress test_wiring; do
  $G --headless --path games/stomplands --script res://tests/$t.gd || echo "FAILED $t"
done
```

Each test prints `<Name>: N checks, M failures` and exits 0 or 1. `test_glyphs` prints the glyph set it checked against the bundled font.

- `test_rules.gd`: move rules, immutability and determinism.
- `test_progress.gd`: save round trip and tampered-save reset.
- `test_settings.gd`: text size and motion settings, defaults for old saves, corrupt file.
- `test_scene.gd`: the real scene: layout, contrast, moves, Undo, Restart, text size.
- `test_glyphs.gd`: every displayed character exists in `ThemeDB.fallback_font`.
- `test_cell_fit.gd`: every cell tier, Rubble and Giant panel at 100/125/150% text fits its width with 4 px to spare, stays at 16 px or more, and has no vertical overlap.
- `test_touch.gd`: real touch sequences; a board swipe moves the city and never scrolls the page; the debug autoplay is inert without `QA_AUTOPLAY`.
- `test_access.gd`: every button and board cell has an accessibility name; Giants are described once.
- `test_safe_area.gd`: safe-area insets.
- `test_sim.gd`: 200 seeded random-policy games end in game over with valid states.
- `test_greedy_sim.gd`: greedy and random policies over the same 200 seeds (measurement).
- `test_events.gd`: moment-line events for every kind, ordering, purity, 20 seeded games.
- `test_hint.gd`: Suggest is pure, deterministic and always picks a changing side over 200 positions; hint-following median score vs random (measurement).
- `test_records.gd`: records validation, growth only, Undo never lowers, file round trip.
- `test_motion.gd`: pulse and nudge end at rest, highlight toggle, Reduce motion starts no tweens.
- `test_undo_stress.gd`: 1,000 move/undo cycles on 5 seeds unwind to the starting state.
- `test_wiring.gd`: the real scene: blocked move note, hatch moment and Undo, Suggest leaves the game unchanged, records labels, 16 px floor.

`test_sim.gd` (unseeded shuffle) last gave a median of 164.5 moves, with all 200 games hatching a Giant. `test_greedy_sim.gd` (seeded random policy) gave a random median of 162.5 and a greedy median of 197.0 moves; 3 of 200 greedy games reached the 2000-move cap. The greedy policy is a measurement, not a strategy guide.

## Layout capture

```bash
$G --path games/stomplands --script res://tools/qa_capture.gd -- --out=$PWD/games/stomplands/docs/screenshots
```

Run it windowed (not `--headless`). It renders 20 shots (320, 375, 414, 768 and 1024 widths, portrait and landscape, at 100% and 150% text) into `docs/screenshots/`, audits each one, and prints `QA_LAYOUT_DONE shots=20 issues=0`. The `QA_INFO` lines at 150% report content that scrolls; that is expected.

## Debug autoplay (iOS Simulator smoke check)

```bash
QA_AUTOPLAY=20 $G --path games/stomplands        # debug builds only
tools/godot_ios_sim_check.sh stomplands          # simulator build, install, launch
```

With `QA_AUTOPLAY=N` in a debug build, the game starts a fixed seed and makes N moves through real touch swipes, then prints `QA_AUTOPLAY_DONE moves=N`. It never runs in release builds or without the variable, and it never writes the save or settings files.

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

- Real-device playtest not done. The 20 layout captures are from the desktop renderer, not a phone.
- The iOS simulator check (`tools/godot_ios_sim_check.sh`) has not been run for this build.
- Export presets are copied from `sliding-tiles`; the iOS provisioning profile is blank and the bundle id is `com.streamentry.stomplands`, so the signing setup must be done before any build.
- No trademark clearance run.
