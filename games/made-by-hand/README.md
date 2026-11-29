# Made by Hand: spot-the-fake merge puzzle

**Game Foundry prototype GF-103 · Godot 4.7.2 · slug `made-by-hand`**
Research status: **prototype, age fit not validated, demand unknown.** No search demand, retention, virality or 40+ playtest has been measured. Spec: `docs/ideas/merge-grid-variants-2026-11-29.md` §3.3. The name is a working title; trademark clearance has not been run.

## What it is

A turn-based sliding-merge puzzle on a 4×4 board. Real tiles merge up a seven-step ladder (Sketch → Masterpiece). Every third changing move, a **Slop** tile appears. It copies a real tier 1–3 but has visible tells. Merging it with a real tile creates immovable **Engagement Bait** (−20). Two Slops become a **Bloat** that slides but never merges, and a Bloat on the edge you swipe toward is ejected (+30). The corner-parking strategy of classic merge games fails because a fake can only be spotted by looking before you swipe.

Offline only: no account, no network, no ads, no analytics, no timer. Progress and best score are one local JSON file.

## Run

```bash
G=/Volumes/SSD/godot-4.7.2/Godot.app/Contents/MacOS/Godot
$G --headless --path games/made-by-hand --editor --import --quit
$G --headless --path games/made-by-hand --script res://tests/test_rules.gd
$G --headless --path games/made-by-hand --script res://tests/test_progress.gd
$G --headless --path games/made-by-hand --script res://tests/test_scene.gd
$G --headless --path games/made-by-hand --script res://tests/test_safe_area.gd
$G --headless --path games/made-by-hand --script res://tests/test_sim.gd
```

Open `games/made-by-hand/project.godot` in the Godot 4.7.2 editor and press F5 to play. Input: swipe the board (≥ 40 px, dominant axis), tap the four arrows, or use arrow keys / WASD.

Last verified results (2026-11-29, headless, Godot 4.7.2):

| Suite | Result |
| --- | --- |
| test_rules | 273 checks, 0 failures |
| test_progress | 14 checks, 0 failures |
| test_scene | 23 checks, 0 failures |
| test_safe_area | 7 checks, 0 failures |
| test_sim | 200 seeded games, 8234 checks, 0 failures. Median run **37 moves** (min 26, max 64). Events across all games: 2736 merges, 1527 bait, 324 bloats, 258 ejections |

The median is above the spec's stop line of 30 moves for the random policy. A random policy is not a human player, so this says nothing about difficulty for people.

## Files

- `scripts/rules.gd`: pure, immutable rules (`new_game`, `apply_move`, `undo`, `slide_board`, `spawn`, `valid_state`, `normalize`)
- `scripts/progress.gd`: `user://made-by-hand_v1.json`, atomic temp-and-rename save, strict per-field validation
- `scripts/tile_style.gd`: tile presentation and tell levels (pure, testable)
- `scripts/tile_view.gd`, `scripts/ui_kit.gd`: drawing and control styling
- `scripts/main.gd` + `scenes/main.tscn`: layout, input, feedback (built in code)
- `scripts/safe_area.gd`: vendored unchanged from `games/sliding-tiles`
- `tools/make_icon.py`: draws `icon.png`, `icon_bg.png`, `icon_fg.png` with PIL (original art, no stock)
- `DESIGN.md`: visual system, palette, contrast, motion, icon brief, accessibility

## Rule decisions where the spec was open

- `apply_move` returns a result dictionary `{state, changed, gained, events}`. The spec's "returns identical state with changed=false" is implemented as `changed=false` with a copied state, and nothing spawns.
- Slop + Slop merges whenever they meet, regardless of shown tier (the spec says "any mimic tiers"). Real + Slop merges only when shown tiers match. Otherwise they bump.
- Bloat ejection happens first. A Bloat on the leading edge at move start is removed (+30), then the rest of the line slides. A second Bloat behind it then slides into the gap in the same move.
- Scores can go negative (Bait is −20). Nothing clamps them.
- Undo history lives inside the saved state, so undo survives a relaunch.
- Load validation is per field. A tampered game becomes a fresh game. A bad best, tell or motion flag falls back to its default, and the game is kept if valid.
- The Slop cadence counts changing moves only. A no-op swipe never advances it.

## Strongest criticism

1. **The accessibility tension is real.** A spot-the-fake mechanic depends on noticing small visual tells: a 2–5° tilt, one extra stroke at Subtle. For adults 40+ with reduced contrast sensitivity, or anyone relying on screen readers, that is a skill check, not a readable rule. The tile accessibility label shows the mimic name and tier, so a screen-reader user can never find the fake. Clear and Labeled tells help sighted players but do not fix this. Before any store build, the game needs a non-visual fairness story or an explicit "fake spotting is optional" option. Otherwise the fairness claim is weak.
2. **The rule is easy to explain but the strategy may be shallow.** The median random run is 37 moves. Whether a human learns a useful habit (look before swiping) is untested.
3. **Engagement Bait and Bloat are the new rules, and only the Bait penalty is clearly punishing.** Players may just treat Slops as a nuisance and never learn them. Five 40+ players must be asked to explain the rule in their own words before this variant is kept (stop rule in the spec).
4. **Presentation is unverified on devices.** Headless tests check rules and state. They do not check legibility on phones, touch precision, or the 96 px tile against real screen density. The tile-name measurement was done in Godot's fallback font; the shipped default font may differ.
5. **Not a store build.** Export presets are copied from `sliding-tiles` with new identifiers. The iOS provisioning profile UUID is blank, so signing must be set up before any upload.

## Not done

- No on-device or emulator screenshots, so the screenshots section of DESIGN.md is a brief, not captured art.
- No playtest with adults 40+.
- No trademark or name clearance.
- Export not run.
