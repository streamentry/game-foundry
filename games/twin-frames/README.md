# Twin Frames: two exposures, one coordinate

**Merge-grid variant GF-102**, Godot 4.7.2 prototype. Slug `twin-frames`, working title (not trademark-cleared).

## Game

Two 4x4 frames, A above B, hold light tiers 1 to 8. A swipe slides both frames the same way; equal tiles in one frame bump rather than merge. Tap a square where A and B hold the same tier to expose it: the stronger frame climbs one tier there, the weaker frame loses that tile and its lowest orthogonal neighbour. Exposing costs no move. The game ends when no swipe changes a frame and no pair matches.

Controls: swipe on the frames (40 px minimum; a swipe that starts outside the frames never moves them), the Up/Left/Down/Right buttons, arrow keys or WASD, and tap for expose. Undo is unlimited. Restart asks for confirmation. How to play holds the rules, Text size (100%, 125%, 150%) and Reduce motion.

## Run and test

```bash
G=/Volumes/SSD/godot-4.7.2/Godot.app/Contents/MacOS/Godot
$G --headless --path games/twin-frames --editor --import --quit
for t in test_rules test_progress test_scene test_safe_area test_glyphs test_touch test_access test_qa_hooks test_sim test_greedy_sim test_hint test_events test_records test_undo_stress test_wiring; do
  $G --headless --path games/twin-frames --script res://tests/$t.gd || echo "FAILED $t"
done
```

What each file covers:

| Test | Covers |
| --- | --- |
| `test_rules.gd` | Pure rules: slides, exposes, undo, game over, input immutability |
| `test_progress.gd` | Save validation, corrupt files, text size saved and defaulted |
| `test_scene.gd` | Scene builds, keys, mouse swipe, cell tap, game-over layer |
| `test_safe_area.gd` | Safe-area inset math |
| `test_glyphs.gd` | Every displayed character is in Godot's fallback font; prints the glyph set |
| `test_touch.gd` | Real touch events: board swipes move and do not scroll, outside drags do not move, a tap exposes |
| `test_access.gd` | Every visible button and board cell is named; names follow moves; reduce motion; pops return to rest |
| `test_qa_hooks.gd` | Autoplay is inert without `QA_AUTOPLAY`; `qa_reset` is deterministic and never writes the save; text scale floor and scaling |
| `test_sim.gd` | 200 seeded games with a random expose-first policy; invariants on every step |
| `test_greedy_sim.gd` | The same seeds under a one-ply optimistic greedy policy and the random policy |
| `test_hint.gd` | Suggest: hand-built cases, purity, determinism, 200-seed suggestion policy (median 60 moves) |
| `test_events.gd` | Moment line, frame titles and leader wording; calm, short copy over 50 seeded games |
| `test_records.gd` | Light log validation, never lowers, counts a finished board once, atomic save |
| `test_undo_stress.gd` | 1,000 seeded slides, exposes and undos; every undo restores the exact saved state |
| `test_wiring.gd` | Scene: two-press Suggest, frame titles, moment line, Sound/Vibration switches, light strip, bloom ends at rest |

Test output headers: `Rules`, `Progress`, `Scene`, `safe area`, `Glyphs`, `Touch`, `Access`, `QA hooks`, `Sim`, `GreedySim`. Each prints its check and failure counts and exits 1 on any failure.

## Layout audit and screenshots

```bash
G=/Volumes/SSD/godot-4.7.2/Godot.app/Contents/MacOS/Godot
$G --path games/twin-frames --script res://tools/qa_capture.gd -- --out=$PWD/games/twin-frames/docs/screenshots
```

Run it windowed (no `--headless`). It renders 320x568, 375x812, 414x896, 768x1024 and 1024x1366 in portrait and landscape at 100% and 150% text (20 shots), audits fonts (16 px floor), targets (48 px), overflow and overlap, and checks that the 100% portrait content fits the safe area. It ends with `QA_LAYOUT_DONE shots=20 issues=0`. `tools/qa_capture.gd` is the shared copy from the merge-grid tools, unchanged.

Contact sheets for review:

```bash
python3 tools/qa_contact_sheet.py games/twin-frames/docs/screenshots /path/to/twin-frames_t100.png t100
python3 tools/qa_contact_sheet.py games/twin-frames/docs/screenshots /path/to/twin-frames_t150.png t150
```

## iOS Simulator smoke check

```bash
tools/godot_ios_sim_check.sh twin-frames 20
```

Exports a debug iOS build, installs it on the QA simulator, and runs with `QA_AUTOPLAY=20`. The debug-only autoplay makes 20 changing moves through real touch swipes and prints `QA_AUTOPLAY_DONE moves=N`. It is inert in release builds and without the variable. Not run for this revision.

## Measured simulations

Measured on this build with the rules unchanged (2026-11-29):

- `test_sim` (200 seeds, expose-first, random swipe order): median **29.0** moves, mean 35.8, range 27 to 62.
- `test_greedy_sim` (200 seeds, one-ply optimistic greedy): median **61.0** moves, mean 59.4, range 27 to 77.
- `test_greedy_sim` random policy (seeded shuffle): median **29.0** moves, mean 35.8, range 27 to 62.

**Rule concern:** the study's stop rule parks a variant whose 200-game median is under 30 moves. The simple policy's median is 29.0, which is under that line. The greedy policy reaches 61.0, so the rule is not trivially punishing for a player who plans, but the owner should decide whether the parking rule applies. No rules were changed for this pass.

## Status

- Headless tests: all ten files exit 0 with no `SCRIPT ERROR` or `Parse Error` lines (see the checks above).
- Layout: `QA_LAYOUT_DONE shots=20 issues=0`. Portrait content at 100% fits 375x812 and 414x896 without scrolling.
- Glyphs: 68 distinct characters, all in the engine fallback font.
- Not verified: on-device rendering and touch feel, VoiceOver and TalkBack, the iOS simulator run, and any playtest. Touch scrolling cannot be exercised headless (no touchscreen), so the "board swipes never scroll" check proves the handling path, not device scrolling.

## Research status

Prototype. **Age fit not validated** (no adults aged 40+ have played it). **Demand unknown.** No search, retention or virality data exists. The five-player falsification test in the spec has not been run.

## Strongest criticism

The rule is easy to state, but its strategic depth is unproven. The simple policy's median of 29 moves sits under the park line, and the corner-avoidance claim is a hypothesis: the expose-first policy may win on matches alone, and a human who watches for pairs may not need any frame-level planning. The tile names and glyphs are original, but a two-grid merge is a familiar genre, so differentiation rests on one rule that players must actually notice.
