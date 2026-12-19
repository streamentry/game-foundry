# Orbit Decay (GF-107): turn-based orbital merge prototype

Game Foundry prototype, Godot 4.7.2, portrait 414 x 896. Research status: **prototype, age fit not validated, demand unknown**. Draft store listing, not submitted. No account; first-party usage telemetry only (app opens, sessions, active days; switch in Settings). Nothing is timed.

## What it is

A polar board around a planet: three rings (low, middle, high) of eight sectors. Orbit moves turn the rings (low ring two sectors, middle one, high ring never). Thrust moves pieces outward or inward along their sector with ordinary merge-once slides. Two fast high-tier pieces that collide shatter into debris, which drifts around the planet, destroys small pieces, and can be swept away by a laser broom.

The orbit locks only when the board is full, no thrust can change it, and no turn within the remaining fuel opens a merge. A rotation on a full board costs 1 fuel and is refused at 0; the tank holds 2, and each move with a merge gives 1 back. A rotation on a board with space costs no fuel (a new launch still arrives, as after every move).

Rules live in `scripts/rules.gd` (pure, immutable, deterministic xorshift32 RNG stored in the state). The save is `user://orbit-decay_v1.json` (board, best, reduce motion, high contrast, text size).

## How to play

If every slot is taken, turning the rings burns 1 fuel. Each merge gives 1 back. The fuel reads "Fuel F/2" beside Debris. With the board full and no fuel, the two rotation buttons are disabled ("out of fuel"); thrust still works.

## Run and test

```bash
G=/Volumes/SSD/godot-4.7.2/Godot.app/Contents/MacOS/Godot
$G --headless --path games/orbit-decay --editor --import --quit
for t in test_rules test_progress test_scene test_touch test_access test_glyphs test_qa_hooks test_safe_area test_sim test_greedy_sim test_suggest test_peak test_recovered test_contrast_mode test_undo_stress; do
  $G --headless --path games/orbit-decay --script res://tests/$t.gd || echo "FAILED $t"
done
```

Each file prints its check and failure counts and exits 1 on failure. `test_sim` and `test_greedy_sim` are measurements; both use seeded policies, so their numbers reproduce run to run.

| Test | Checks |
| --- | --- |
| `test_rules.gd` | every rule, edge cases, immutability, determinism, fuel spend and refuel, game over within fuel, saved fields |
| `test_progress.gd` | save/load round trip, tampered and corrupt files, text size validation |
| `test_scene.gd` | the scene builds, 16 px text, 48 px targets, moves through the UI, undo, game over |
| `test_touch.gd` | a board swipe (touch press, drags, release) moves the board and never scrolls the page; a drag from outside the board does not move it |
| `test_access.gd` | every visible button and all 24 cells have accessible names; cell names follow the board; reduce motion skips the sweep |
| `test_glyphs.gd` | every displayed character exists in the built-in font (no system fonts); prints the glyph set |
| `test_qa_hooks.gd` | `qa_reset`, `qa_play_moves`, `qa_set_text_scale`; the debug autoplay is inert without `QA_AUTOPLAY` |
| `test_safe_area.gd` | the vendored safe-area helper and its use in the scene |
| `test_sim.gd` | 200 seeded random-policy games stay valid; prints the median |
| `test_greedy_sim.gd` | 200 seeded games, cap 2000: random and one-ply greedy policies stay valid; prints medians and capped counts |
| `test_suggest.gd` | Suggest is pure, deterministic, fuel-aware and picks the largest preview gain; the button changes no state, undo or save |
| `test_peak.gd` | first-of-tier detection, the status line, the fading outline, undo clearing it, reduce motion |
| `test_recovered.gd` | an unreadable save starts a new orbit and says so once |
| `test_contrast_mode.gd` | the High contrast switch: name, size, board and label colours, saved |
| `test_undo_stress.gd` | 1,000 seeded move/undo steps with exact state after each undo; a move during the spin applies at once; the spin ends at rest |

Regenerate the icon set with `python3 games/orbit-decay/tools/make_icon.py` (Pillow).

## Layout audit and screenshots

Run windowed (not headless), from the repository root:

```bash
G=/Volumes/SSD/godot-4.7.2/Godot.app/Contents/MacOS/Godot
$G --path games/orbit-decay --script res://tools/qa_capture.gd -- --out=$PWD/games/orbit-decay/docs/screenshots
```

It prints `QA_LAYOUT_DONE shots=20 issues=0` when every shot passes (320, 375, 414, 768 and 1024 wide; portrait and landscape; 100% and 150% text). `QA_INFO` lines are 150% text that scrolls, which is allowed. The 20 PNGs in `docs/screenshots/` are committed; `docs/.gdignore` keeps Godot from importing `docs/`.

Contact sheets for review: `python3 tools/qa_contact_sheet.py games/orbit-decay/docs/screenshots <out.png> t100` (and `t150`).

## iOS Simulator autoplay

A debug build reads `QA_AUTOPLAY=<N>` at launch. It starts a fixed run (seed 20261129), then makes exactly N changing moves by injecting real touch swipes over the board, starting a new run when one ends early. It prints `QA_AUTOPLAY_DONE moves=<N>` and writes `moves=<N>` to `user://qa_autoplay_done.txt`. It is never active in release builds or without the variable.

```bash
tools/godot_ios_sim_check.sh orbit-decay
```

## Measured simulation results

Shipped rule: fuel tank of 2. Run on 2026-11-29 with the 200 seeds 1000 to 1199 (same seeds for every policy), cap 2000 moves:

- `test_greedy_sim` greedy (one-ply, optimistic: it sees the seeded spawn): median 424 moves, mean 431.0, min 84, max 1011, median score 3456, 0 of 200 capped, 0 invalid states. Runs in about 27 s.
- `test_greedy_sim` random legal-move policy (seeded): median 74 moves, mean 80.5, min 40, max 263, median score 336, 0 capped.
- `test_sim` random legal-move policy: median 74 moves, min 40, max 263, 0 games capped, 0 stalled.

**Balance note.** The fuel tank of 2 was chosen from a sweep over seeds 1000 to 1059 with the jam rule on: tank 1 gave a greedy median of 135, tank 2 gave 410, tank 3 gave 521 with 5 of 60 capped. Space-junk variants (drifting or static arrivals, with interval ramps) either made random play longer or left the greedy game with no end; they were removed. These are rules-health numbers from simulated policies, not evidence of fun, and no human playtest has been recorded.

## Store listing

`docs/store/en-US.json` is the English master (draft, not submitted; IDs and URLs are null; keyword status unmeasured; audience fit not validated). `docs/store/STORE.md` is generated from it:

```bash
python3 tools/store_catalog/store_docs.py orbit-decay
```

The QA status of every item in the studio checklist is in `docs/game-qa-master-checklist.md`.

## Research status

- Testable hypothesis: a familiar swipe-to-merge loop with one new rule (orbits and Kessler debris) is explainable in one sentence to adults 40+ and makes them want another run.
- Falsification: five adults aged 40+ play for five minutes unaided; fewer than three can state the new rule, or fewer than three want another run, and the variant is parked.
- Demand, retention, age fit, trademark clearance of the name: all `unknown` / `not run`.

## Strongest criticism

The rule set is clever on paper but may read as a physics puzzle with arbitrary rules. Players must learn three ring speeds, a collision rule and a drift rule before the game shows its value, and an adult who only wants a relaxing merge game may bounce off. The greedy policy now survives a median of 424 moves against 74 for random play, so skill matters; whether that feels right to people is still untested.
