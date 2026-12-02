# Heat Run

Heat Run is a turn-based caper merge puzzle set in the fictional harbour town of Port Saltmere. Each swipe is one turn. Your best jobs raise Heat, and at 5 Heat a Patrol car rolls in and walks against your swipe. Nobody is hurt; getting caught only knocks a job down a level.

**Status: prototype. Age fit not validated. Demand unknown.** This is a research build (`GF-101`, founder-directed merge-grid variant), not a production approval.

## Run

Godot 4.7.2 (the pinned version).

```bash
G=/Volumes/SSD/godot-4.7.2/Godot.app/Contents/MacOS/Godot
$G --headless --path games/heat-run --editor --import --quit
for t in test_rules test_progress test_scene test_coach test_safe_area test_sim test_glyphs test_touch test_access test_autoplay test_reward test_hint test_greedy_sim; do
  $G --headless --path games/heat-run --script res://tests/$t.gd
done
```

Layout capture (windowed, not `--headless`; writes the 20 committed PNGs and prints `QA_LAYOUT_DONE shots=20 issues=0`):

```bash
$G --path games/heat-run --script res://tools/qa_capture.gd -- --out=$PWD/games/heat-run/docs/screenshots
python3 tools/qa_contact_sheet.py games/heat-run/docs/screenshots /tmp/heat-run_t100.png t100
```

iOS Simulator smoke check (needs Xcode; drives `QA_AUTOPLAY` touch swipes and saves a screenshot):

```bash
tools/godot_ios_sim_check.sh heat-run 20
```

Open `games/heat-run/project.godot` in the Godot editor and press F5 to play. Controls: swipe on the board (40 px minimum), on-screen arrows, or arrow keys and WASD.

Regenerate the icon set with `python3 games/heat-run/tools/make_icon.py` (needs Pillow).

## Tests

- `test_rules.gd`: slide and merge-once semantics, heat and cooling, Patrol steps, busts and blocking, Getaway Car and Crew, spawn odds over thousands of seeds, no-change moves, game over, undo, immutability and determinism, and save-data validation. 99 checks.
- `test_progress.gd`: round trip, atomic write, rejection of garbage and tampered files, and the text size field (old saves default to 100%), the first-run coach step, and unreadable-save recovery. 50 checks.
- `test_scene.gd`: the screen builds and keyboard, on-screen arrows, pointer swipes and Undo each change the board and save. 17 checks.
- `test_coach.gd`: the three first-run coach steps advance only on real moves (a merge for step 2), undo never moves them back, the finished step is saved, and an unreadable save starts a fresh run with a notice. 29 checks.
- `test_reward.gd`: the highest tier on a board, the saved best job (old saves default to the board's tier, invalid values are rejected), the brass "New job" ribbon on a new best at tier 3 or above, no ribbon on undo or restart or under reduce motion (the best still updates), the ribbon never blocks input, and its 7:1 text contrast. 42 checks.
- `test_hint.gd`: `Rules.suggest_move` over 200 seeded runs never suggests a slide that changes nothing, never changes its input and is deterministic; a hand board prefers the slide no Patrol can bust; the Hint button is named, 48 px tall, never moves the board and its brass outline clears after a move. 32028 checks.
- `test_safe_area.gd`: the vendored safe-area helper (copied unchanged from `games/sliding-tiles`). 7 checks.
- `test_sim.gd`: 200 seeded random-policy games; every state validates and every undo restores exactly. 3 checks.
- `test_glyphs.gd`: every displayable character (labels, buttons, dialogs, tile names, status lines from 200 seeded runs) exists in the built-in font. Prints the character set checked.
- `test_touch.gd`: a real touch press, drags and release pushed through the viewport moves the board; the board receives every event; the page does not scroll; a drag that starts outside the board does not move it. Headless Godot does not drive ScrollContainer touch-drag scrolling, so the scroll checks are backed by a wheel control.
- `test_access.gd`: every button has a screen-reader name; every board cell is named by row, column and content, and the name changes after a move; reduce motion stops the pop; every tween ends at rest; back-to-back moves are both applied; no text is under 16 px at 100%, 125% or 150%; How to play explains Patrols. 38 checks.
- `test_autoplay.gd`: the debug autoplay is inert unless `QA_AUTOPLAY` is a positive integer; with `QA_AUTOPLAY=3` it makes three touch swipes; the QA hooks never write the save. 18 checks.
- `test_greedy_sim.gd`: greedy and random policies over the same 200 seeds as `test_sim.gd`. Measurement only; exits 1 only on an invalid state. Takes about two minutes.

## Files

- `scripts/rules.gd`: pure rules, immutable API (`new_game`, `apply_move`, `undo`).
- `scripts/catalog.gd`: names, tile shapes, text sizes and palette.
- `scripts/glyph_shape.gd`: draws the tile shapes (no font glyphs).
- `scripts/progress.gd`: `user://heat-run_v1.json`, versioned, validated, atomic; holds best, reduce motion, text size and the undo history.
- `scripts/board_view.gd`: board rendering, accessibility names, mouse and touch swipe detection.
- `scripts/main.gd`, `scenes/main.tscn`: screen layout, text size, input routing, QA hooks and the debug autoplay.
- `tools/qa_capture.gd`: shared layout capture (vendored unchanged from `tools/qa_capture.gd`).
- `tools/make_icon.py`: icon generator.
- `docs/game-qa-master-checklist.md`: every checklist item with its status and evidence.
- `docs/store/en-US.json` and `docs/store/STORE.md`: draft store listing (not submitted).

## Measured medians (200 seeds, moves per game)

- Random policy (`test_sim.gd`, unseeded global RNG): median 108, max 367, 200 of 200 game over.
- Random policy (`test_greedy_sim.gd`, seeded per game): median 113, max 389.
- Greedy one-ply policy (`test_greedy_sim.gd`, optimistic: sees the seeded spawn): median 192, max 674.

## QA hooks

- `qa_reset(seed)`, `qa_set_text_scale(scale)` and `qa_play_moves(n)` on the main scene root are used by `qa_capture.gd`. They never write the save file.
- `QA_AUTOPLAY=<n>` (debug builds only) starts a fresh run with seed 20261129 and makes n changing moves with real touch swipes, then prints `QA_AUTOPLAY_DONE moves=<n>`.

## Research status

Testable hypothesis: a one-sentence rule (patrols walk against your swipe) makes the familiar merge loop feel fresh rather than confusing, for adults 40+. Falsification follows the parent spec: five adults aged 40+ playing for five minutes unaided; park the variant if fewer than three can state the rule in their own words or want another run.

Simulation (`test_sim.gd`, 200 seeded random-policy runs): all 200 ended in game over, median 108 moves, max 367. A greedy one-ply policy lasts longer (median 192). The stop rule parks a variant at a median under 30 moves; this clears it, but a random or greedy policy says little about human play.

Not measured: search demand, adult-40+ fit in any age band, retention, sharing, trademark clearance of "Heat Run".

## Strongest criticism

The rule is easy to state and hard to feel. Patrols move against the swipe, so a corner strategy fails, but a player who only watches the Patrol count may never notice the mechanic that is supposed to be the point. The Heat meter, the Patrol count and the status line compete for attention on one screen. Until adults 40+ have played it unaided, the claim that it is "fresh, not confusing" is untested. The icon, palette and copy are original, but the core loop is still a classic slide-and-merge; the differentiation is one rule, and rules can be copied.
