# Made by Hand: spot-the-fake merge puzzle

**Game Foundry prototype GF-103 · Godot 4.7.2 · slug `made-by-hand`**
Research status: **prototype, launch-quality checks partly done, age fit not validated, demand unknown.** No search demand, retention, virality or 40+ playtest has been measured. Spec: `docs/ideas/merge-grid-variants-2026-11-29.md` §3.3. The name is a working title; trademark clearance has not been run. Not submitted to any store.

## What it is

A turn-based sliding-merge puzzle on a 4×4 board. Real tiles merge up a seven-step ladder (Sketch → Masterpiece). Every third changing move, a **Slop** tile appears. It copies a real tier 1–3 and looks like one, but it has visible tells. Merging it with a real tile creates immovable **Engagement Bait** (−20). Two Slops become a **Bloat** that slides but never merges, and a Bloat on the edge you swipe toward is ejected (+30). The corner-parking strategy of classic merge games fails because a fake can only be spotted by looking before you swipe.

Offline: no account, no ads, no timer; first-party usage telemetry only (app opens, sessions, active days; switch in Settings). Progress and best score are one local JSON file.

## Run

```bash
G=/Volumes/SSD/godot-4.7.2/Godot.app/Contents/MacOS/Godot
$G --headless --path games/made-by-hand --editor --import --quit
$G --headless --path games/made-by-hand --script res://tests/test_rules.gd
$G --headless --path games/made-by-hand --script res://tests/test_progress.gd
$G --headless --path games/made-by-hand --script res://tests/test_scene.gd
$G --headless --path games/made-by-hand --script res://tests/test_safe_area.gd
$G --headless --path games/made-by-hand --script res://tests/test_sim.gd
$G --headless --path games/made-by-hand --script res://tests/test_greedy_sim.gd
$G --headless --path games/made-by-hand --script res://tests/test_glyphs.gd
$G --headless --path games/made-by-hand --script res://tests/test_touch.gd
$G --headless --path games/made-by-hand --script res://tests/test_access.gd
$G --headless --path games/made-by-hand --script res://tests/test_qa.gd
# added 2026-12-04: test_hints, test_high_contrast, test_moments, test_gallery, test_lesson
```

Each suite must exit 0 and print no `SCRIPT ERROR`, `Parse Error` or `FAIL` line. A parse error can still exit 0 in some Godot builds, so check the output as well.

Layout audit (windowed, not headless). It renders 20 shots and prints `QA_LAYOUT_DONE shots=20 issues=0` when the layout passes:

```bash
$G --path games/made-by-hand --script res://tools/qa_capture.gd -- --out=$PWD/games/made-by-hand/docs/screenshots
python3 tools/qa_contact_sheet.py games/made-by-hand/docs/screenshots /tmp/made-by-hand_t100.png t100
```

iOS Simulator smoke check (builds and runs on a simulator; uses the debug-only autoplay):

```bash
tools/godot_ios_sim_check.sh made-by-hand 20
```

Open `games/made-by-hand/project.godot` in the Godot 4.7.2 editor and press F5 to play. Input: swipe the board (≥ 40 px, dominant axis), tap the four arrow buttons, or use arrow keys / WASD.

### QA hooks

- `qa_reset(seed)`: a fresh deterministic run. Best score and settings are kept. A QA session never writes the save file.
- `qa_set_text_scale(scale)`: the same path as the Text size control (1.0, 1.25 or 1.5).
- `qa_play_moves(n)`: n changing moves through the normal move path, stopping at game over.
- Debug-only autoplay: with `QA_AUTOPLAY=<N>` set in a debug build, the game makes N changing moves through real touch events and prints `QA_AUTOPLAY_DONE moves=N`. It is inert in release builds and when the variable is absent.

## Update 2026-12-04 (improve run)

Hint, High contrast, merge moment with new-tier frame, Gallery line and First Slop lesson were added. All 15 headless suites exit 0 with no error lines (Hints 35472, HighContrast 47, Moments 28, Gallery 33, Lesson 3713 checks; existing suites unchanged in count apart from Glyphs 5908). Layout audit rerun: `QA_LAYOUT_DONE shots=20 issues=0`. See `docs/game-improve-runs/20261204-1403-made-by-hand.md`.

## Last verified results (2026-11-29, Godot 4.7.2, headless unless noted)

| Suite | Result |
| --- | --- |
| test_rules | 273 checks, 0 failures |
| test_progress | 19 checks, 0 failures |
| test_scene | 23 checks, 0 failures |
| test_safe_area | 7 checks, 0 failures |
| test_sim | 200 seeded games, 8234 checks, 0 failures. Median run **37 moves** (min 26, max 64). Events across all games: 2736 merges, 1527 bait, 324 bloats, 258 ejections |
| test_greedy_sim | 200 seeded games, 46225 checks, 0 failures. Greedy median **64 moves** (min 31, max 110). Random policy median **37** (same policy as test_sim) |
| test_glyphs | 5268 checks, 0 failures. 68 distinct characters, all in the built-in font |
| test_touch | 15 checks, 0 failures. A board swipe moves tiles and sends no touch or drag event to the page; the guard test fails when the guard is removed |
| test_access | 23 checks, 0 failures. Every visible button and cell is named; a Slop reads like a real tile unless Labeled; reduce motion; keyboard; 100% and 150% text |
| test_qa | 20 checks, 0 failures. QA hooks, no save writes during QA, Text size path, autoplay gate |
| qa_capture (windowed) | `QA_LAYOUT_DONE shots=20 issues=0`. 320×568 to 1024×1366, portrait and landscape, 100% and 150% text. Portrait 100% fits without scrolling |

The median is above the spec's stop line of 30 moves for the random policy. A random policy is not a human player, so this says nothing about difficulty for people.

## Files

- `scripts/rules.gd`: pure, immutable rules (`new_game`, `apply_move`, `undo`, `slide_board`, `spawn`, `valid_state`, `normalize`)
- `scripts/progress.gd`: `user://made-by-hand_v1.json`, atomic temp-and-rename save, strict per-field validation, Text size
- `scripts/tile_style.gd`: tile presentation and tell levels (pure, testable)
- `scripts/tile_view.gd`: draws one cell; names wrap and shrink only when they must
- `scripts/ui_kit.gd`: control styling and text scale
- `scripts/main.gd` + `scenes/main.tscn`: layout, input, feedback, QA hooks and debug autoplay (built in code)
- `scripts/safe_area.gd`: vendored unchanged from `games/sliding-tiles`
- `tools/qa_capture.gd`: layout audit, vendored unchanged from `tools/qa_capture.gd` at the repo root
- `tools/make_icon.py`: draws `icon.png`, `icon_bg.png`, `icon_fg.png` with PIL (original art, no stock)
- `tests/`: the suites above, plus `spy_scroll.gd` (test double for the page's ScrollContainer)
- `docs/game-qa-master-checklist.md`: every checklist ID with status and evidence
- `docs/store/en-US.json` and `docs/store/STORE.md`: draft listing (not submitted; IDs null)
- `docs/screenshots/`: 20 layout captures from `tools/qa_capture.gd`
- `DESIGN.md`: visual system, palette, contrast, motion, icon brief, accessibility

## Rule decisions where the spec was open

- `apply_move` returns a result dictionary `{state, changed, gained, events}`. The spec's "returns identical state with changed=false" is implemented as `changed=false` with a copied state, and nothing spawns.
- Slop + Slop merges whenever they meet, regardless of shown tier (the spec says "any mimic tiers"). Real + Slop merges only when shown tiers match. Otherwise they bump.
- Bloat ejection happens first. A Bloat on the leading edge at move start is removed (+30), then the rest of the line slides. A second Bloat behind it then slides into the gap in the same move.
- Scores can go negative (Bait is −20). Nothing clamps them.
- Undo history lives inside the saved state, so undo survives a relaunch.
- Load validation is per field. A tampered game becomes a fresh game. A bad best, tell, motion flag or text size falls back to its default, and the game is kept if valid.
- The Slop cadence counts changing moves only. A no-op swipe never advances it.
- Greedy simulation score (a finishing-spec addition, not a rule): points gained + 10 × empty cells − 1000 on game over − 20 × Bait tiles on the board. The Bait term is the game-specific one, because Bait is immovable and blocks its line.

## Accessibility notes

- Every visible control has an accessible name. Every board cell reads "Row r, column c: name, tier t", or "empty".
- **Known limitation (fairness for screen-reader users).** A Slop's accessible name matches a real tile's, so a screen-reader user cannot tell a fake from a real tile. This is deliberate: a name that revealed the fake would give the answer away. Only the Labeled setting adds ", marked AI?" to the name. Subtle and Clear tells are visual. A non-visual version of the fake-spotting rule is still an open design problem.
- Text size 100%, 125% and 150% changes every font size. At 150% a few long tile names shrink to fit their tiles (down to 12 px).
- Reduce motion turns off the tile pulse.
- No high-contrast option yet (see the checklist, X4).

## Strongest criticism

1. **The accessibility tension is real.** A spot-the-fake mechanic depends on noticing small visual tells: a 2–5° tilt, one extra stroke at Subtle. For adults 40+ with reduced contrast sensitivity, or anyone relying on screen readers, that is a skill check, not a readable rule. Clear and Labeled tells help sighted players but do not fix this. The accessibility note above records this as a known limitation. Before any store build, the game needs a non-visual fairness story or an explicit "fake spotting is optional" option.
2. **The rule is easy to explain but the strategy may be shallow.** The median random run is 37 moves and the greedy median is 64. Whether a human learns a useful habit (look before swiping) is untested.
3. **Engagement Bait and Bloat are the new rules, and only the Bait penalty is clearly punishing.** Players may just treat Slops as a nuisance and never learn them. Five 40+ players must be asked to explain the rule in their own words before this variant is kept (stop rule in the spec).
4. **Presentation is unverified on devices.** The layout audit renders at phone and tablet sizes, but no real device or simulator run has been done. The tile-name measurements use Godot's built-in font, which is what ships.
5. **Not a store build.** Export presets are copied from `sliding-tiles` with new identifiers. The iOS provisioning profile UUID is blank, so signing must be set up before any upload. The store listing is a draft with null IDs.

## Not done

- No on-device or simulator screenshots (the layout audit uses the renderer in a windowed Godot session).
- No playtest with adults 40+, and no screen-reader pass with VoiceOver or TalkBack.
- No trademark or name clearance.
- No export, no build size, no launch-time or frame-rate measurement.
- No store submission. Checklist items that need people or a store are marked Unknown in `docs/game-qa-master-checklist.md`.
