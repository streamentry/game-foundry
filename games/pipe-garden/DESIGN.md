# Pipe Garden — visual and motion system v0.2

> **Telemetry:** Configured native releases send minimal first-party usage statistics (such as app opens, sessions and active days) to count monthly active devices (a proxy for MAU). Collection is on by default with a Settings off switch; builds without telemetry configuration, Web exports and forks send nothing. No user content is sent. See [Game Foundry telemetry policy](../../docs/TELEMETRY.md).

**Positioning and emotional promise.** A quiet greenhouse workbench where a single water route is
found by turning copper pipes one tap at a time. The player should feel patient and capable, never
rushed or talked down to. No health, memory or cognitive claims.

**Three adjectives:** botanical · engineered · tranquil.

**Signature interaction:** every tap rotates one pipe in place, with a soft copper squash-and-settle
on that tile. Completing the single route releases a short, restrained burst of leaf and copper tiles
across the board, then stops.

## 1. Color tokens

Palette is taken from the app icon: forest green field, cream tiles, copper pipe, leaf-green sprigs.

| Token | Hex | Use |
|-------|-----|-----|
| `bg` | `#F3EEDD` | Screen background (cream, the icon's tile family) |
| `surface` | `#FBF8EE` | Raised cell and panel fill |
| `surface_alt` | `#E6DCC2` | Endpoint (END) cells, secondary buttons |
| `ink` | `#1E3A2B` | Headings, body text, pipe marks, borders on focus |
| `ink_muted` | `#4F5E4C` | Captions and explanatory text |
| `accent` | `#A4572A` | Copper: primary button, active tile border, celebration |
| `accent_ink` | `#FFFFFF` | Text on accent |
| `success` | `#2F6B3A` | Completed-route status text (always with words) |
| `error` | `#9E3E40` | Reserved for rule-violation text (none shipped in pipe mode) |
| `focus` | `#1E3A2B` | 3 px focus ring around every control |
| `copper_hi` | `#E3A574` | Pipe shine line and hub on an idle (copper) tile |
| `water_hi` | `#9ED2A6` | Pipe shine line and hub on a connected (water) tile |
| `glow` | `#F2C9A0` | Completed-route sweep tint across the board (`self_modulate`, none in reduced motion) |

Contrast (WCAG 2.x, computed):

- `ink` on `surface` 11.66:1; `ink` on `bg` 10.67:1; `ink` on `surface_alt` 9.07:1
- `accent_ink` on `accent` 5.28:1
- `ink_muted` on `bg` 5.95:1; on `surface_alt` 5.06:1
- `success` on `surface` 6.02:1; `error` on `surface` 6.14:1
- `focus` on `bg` 10.67:1

State is never color-only. Route completion is stated in words ("All N pipes form one
connected route. Flow complete."), each tile shows its shape name (END, LINE, BEND) and its
orientation glyph, and the active tile has a 3 px border as well as a tint.

## 2. Typography scale (Godot default face, px)

| Role | Size | Weight |
|------|-----:|--------|
| Kicker (small caps label) | 12 | regular, `accent` |
| Title | 28 | bold-looking by size |
| Body / instructions | 15 | regular |
| Heading (puzzle name) | 16 | regular |
| Button label | 17 | regular |
| Tile glyph | 25 | regular (19 for non-pipe modes) |
| Tile caption (END / LINE / BEND) | inside tile, 13 | regular |
| Footnote | 13–14 | regular, `ink_muted` |

No bundled font: keeps the export small and the text scales with the system UI. Deliberate choice
for this research build, not a brand face.

## 3. Spacing and layout

- **Layout order (top to bottom):** kicker, title and rule paragraph; the heading and the chapter line; the board; the progress line (route size and, once recorded, your best turns on that board); the status line; the help line on board 1 only; the action row (Undo tonal, Hint, Restart); the navigation row (Previous, Next, Today's board); Copy challenge; the daily line; the Reduce motion switch, then Sound, Vibration, Larger text and High contrast; the footer line. Switches sit after the daily line, so Previous, Next and Today's board are never pushed below them. 

- Base unit 4 px. Screen gutter 16 px left and right, 20 px top, 24 px bottom.
- Column separation 12 px; button row separation 8 px; grid gap 4 px.
- Board tile 96 px on the 3×3 grid, 76 px on 4×4 and 64 px on 5×5 (min touch target 48 px; every size exceeds it).
- Every control has a minimum height of 48 px (buttons 54 px). The whole column scrolls at short
  heights, so nothing is cut off at 414×896.

## 4. Components

- **Board cell (pipe tile):** `surface` fill, 1 px `#C9BE9F` border, 12 px corner radius, soft
  2–3 px shadow. END cells use `surface_alt`. Hover lightens the fill by 4 %; pressed darkens it
  by 6 % and draws the 3 px `accent` border; focus draws the 3 px `focus` ring.
- **Button weights.** One filled action at most; the board is the main action until a route is solved.
  - **Primary (Next, only once the route is solved):** `accent` fill, `accent_ink` text. Normal, hover (+4 % light), pressed
    (−6 % dark), focus (3 px ring), disabled falls back to the quiet style.
  - **Tonal (Undo, the one tool with a fill):** `surface_alt` fill, 1 px `ink` border, `ink` text. Hover `#C9BE9F` fill; pressed the same fill with a 3 px `accent` border; disabled `surface` fill with a 1 px `#C9BE9F` border.
  - **Outline (Hint, Restart):** `surface` fill, 2 px `ink` border, `ink` text. Hover `surface_alt`; pressed `surface_alt` with a 3 px `accent` border. Hint is never filled.
  - **Quiet text (Previous, Next before the solve, Today's board in one row; Copy challenge below it):** no fill, no border, `ink_muted` text (5.95:1 on `bg`). Hover fill `surface_alt`; pressed `surface_alt` with a 3 px `accent` border. Still 54 px tall.
- **Header:** kicker, title, rule paragraph, then the puzzle name and one muted meta line (chapter, badges and next goal joined with " • "). The one help line under the board ("Straight tiles have two orientations; corners and ends have four.") shows on the first journey board only. The progress line under the board states the route size ("Orient all N tiles into one route.") and the best turns recorded on that board; the status line gives the match count and any solve message, without repeating the rule or the tap instruction.
- **Reduce-motion control:** a `CheckButton` labelled "Reduce motion", 48 px tall, in the controls
  area below the Undo/Restart row. Its state is saved in `user://settings.json`.
- **Panel / status banner:** status text is plain body text in `ink`; success state adds the
  word "complete" and uses `success`.

## 5. States

- **Idle:** surface fill, neutral border.
- **Selected (last tapped):** 3 px `accent` border; the same tile carries the pop motion.
- **Carries water (connected):** a cream ring round the hub, in addition to the green body, so the route is not shown by colour alone. Idle pipes have no ring.
- **Open end (leak):** a pipe end that faces the board edge, or a neighbour that does not face back, carries a cream cap with a 2 px ink ring (`Rules.leaks()`, drawn by `pipe_tile.gd`). It is a shape, not a colour, and the tile's accessible name adds "open end". A solved board has none.
- **Related / peer:** none in pipe mode (no peer highlighting is shipped).
- **Conflict:** none in pipe mode. Rotation always succeeds, so there is no rejected input to shake.
- **Completed group:** the route is one group; it sweeps as one wave on completion.
- **Solved:** status line states completion; the board sweeps and a restrained celebration plays
  once, then the board rests.

## 6. Motion system

Shared timings from `scripts/motion.gd` (copied unchanged from the shared template).

| Name | Trigger | Duration (ms) | Easing | Property |
|------|---------|--------------:|--------|----------|
| press | tap a tile (before pop) | 90 | back out | `offset_transform_scale` |
| pop | rotate a tile | 180 | back out | `offset_transform_scale` 1.16 / 0.90 → 1 |
| intro | load, restart: board cells in reading order | 220, stagger 16 | back / cubic out | scale, position, `modulate:a` |
| slide | next / previous level | 280 | cubic out | `offset_transform_position`, `modulate:a` |
| sweep | route complete, in water order from the source end (`Rules.route_order()`) | 260 per tile, stagger 35 | sine / back out | scale 1.08, `self_modulate` glow |
| celebrate | route complete | ≤ 1100 (22 pieces) | cubic out | position, rotation, alpha |

Signature moment: the tile squash on each tap (copper, `pop`), and on completion one wave across
the board followed by a short burst of leaf and copper pieces (`celebrate`, palette
`accent`, `success`, `surface`). Pieces never flash and clear themselves within 1.1 s.

Game state updates immediately on every tap; motion only follows.

## 7. Reduced motion

- Every call becomes instant: the final rest state is applied synchronously and no tween is created.
- Celebration pieces are not created at all.
- Nothing flashes at any setting; the sweep glow is a tint change only, and it is removed in
  reduced mode.
- The toggle is visible in the controls area and applies immediately.

## 8. Haptics and sound

Sound and light haptics ship with separate Sound and Vibration switches (see § Sound and haptics). The solve haptic is the strongest; tile turns get only a light tick.

## 9. Accessibility checklist, icon and screenshots

- Accessibility: every tile has an accessible name with row, column and shape; every control is
  focusable with a 3 px ring; text is 16 px minimum; no timers; no color-only cues.
- Icon: deep forest green field, cream tiles, copper pipe, leaf sprigs. The in-game palette uses
  the same greens, cream and copper so the app and icon read as one family.
- Screenshots to capture on real devices: initial board, mid-route with a rotation, the completed
  route with its status line, and the reduce-motion toggle on.

## 10. QA checklist

1. Palette tokens match the table above; every text/background pair is at least 4.5:1.
2. A tap rotates one tile and the pop never leaves a tile off its rest scale.
3. Undo and Restart re-run the intro without blocking input.
4. Next and Previous slide the board and the new level is already applied.
5. Completion shows the status line and the one-time celebration, then the board rests.
6. Reduce motion on: no tweens run after a tap or a level load; the state is saved and restored.
7. At 414×896 and at the 200 % text setting, no control is clipped and the column scrolls.
8. Headless tests pass: rules, progress, scene and motion.

## Sound and haptics

- **Voice:** wooden family, CC0 clips from Kenney's sound library (kenney.nl), filtered and levelled by `tools/store_catalog/sfx.py`; exact clips in `assets/sfx/sources.json`. Mid-range only (high-pass 150 Hz, low-pass 6 kHz), soft attack, quiet peaks; the solve is the loudest moment, the tap the quietest.
- **Events** (fired from `scripts/motion.gd`, so they play even with Reduce motion on):

| Event | Sound | Vibration |
|---|---|---|
| tap | soft wooden tap | 8 ms, light |
| place | low wooden drop | 14 ms |
| error | soft low cue, never a buzzer | two 22 ms pulses |
| row / region / word complete | warm rising tone | two short pulses |
| solved | warm confirmation with a wooden knock | three pulses, the last strongest |
| next / previous level | quiet slide | none |

- **Control:** separate **Sound** and **Vibration** switches sit under Reduce motion and are saved on the device (`user://feedback.json`). Both default on. The game is fully playable muted; on iOS the ring/silent switch is respected.

## Promise

Pipe Garden gives an adult who likes quiet logic a calm greenhouse route to find, one fair answer, no timer and no account, for adults 40+ (primary band to test: 50–64, unverified).

## Core loop

```
read the board: 3 to 5 tiles a side, one source and one end, no other clue
        |
        v
decide: which way must this pipe face to join the route from the source?
        |
        v
act: tap a tile (turns it 90 degrees), or Hint, Undo, Restart
        |
        v
feedback: the tile settles; connected pipes turn green and get a ring;
          the status line counts matching tiles
        |
        v
solve: every tile joins one route from source to end  --> sweep, celebration,
          solve message (hints used, badge line)
        |
        v
next: Next (journey board), or Today's board (one shared board a day)
```

## Level plan

One hundred authored boards, read from `scripts/level_data.gd`. The only rule is one open route through every tile, and it never changes. Each board is square and has one source and one end; the ends may sit on the edge or inside. Board 1 is the core rule on the smallest board: 3×3 with no idea tag. Counts below are read from the data. `tests/test_levels.gd` checks that the reference solution is accepted; the generator checks that every board has exactly one solution.

| Boards | Size | Straights (I) per board | Corners (L) per board | What is new |
| --- | --- | --- | --- | --- |
| 1 | 3×3 | 3 | 4 | The core rule on the smallest board. |
| 2–11 | 4×4 | 4–8 | 6–10 | 4×4 arrives at board 2. |
| 12–100 | 5×5 | 6–15 | 8–17 | 5×5 arrives at board 12. |

- **Idea schedule.** Each idea is a tag computed from the board data by `ideas_in()` in `scripts/level_plan.gd`. `static_tags()` and `dynamic_tags()` in `tools/levelgen/pipe-garden.py` mirror it. Board 1 has no tag.

| Board | Idea introduced | Plain description |
| --- | --- | --- |
| 2 | `size4` | 4×4 boards |
| 12 | `size5` | 5×5 boards |
| 23 | `ends_across` | the two ends sit at least a board side apart |
| 34 | `dense_corners` | corner pieces make up two thirds of the board |
| 45 | `both_ends_inside` | both ends sit away from the edge |
| 56 | `corners_all_wrong` | every corner piece starts in the wrong orientation |
| 67 | `straights_all_wrong` | every straight piece starts in the wrong orientation |
| 78 | `one_tile_right` | exactly one piece starts in its answer orientation |
| 89 | `ends_same_edge` | both ends sit on the same edge of the board |

- **Spacing.** Board 1 to board 2 is 1; every later gap is 10 or 11, so the last idea (board 89) falls inside the final 12 boards. Each board adds at most one tag not seen earlier; the boards between introductions use only ideas already introduced.
- **Introduce → test → combine:** partly met. Each idea is introduced on the board that adds it, reused by later boards, and mixed with earlier ideas (the start ideas interleave with the layout ideas). The schedule does not check each introduction for easiness; the difficulty ramp is checked by the breather rule only.
- **Ideas considered and not shipped.** Dense straights: no 4×4 or 5×5 layout has two thirds straight pieces, so the idea cannot appear. Spiral and doubling-back routes: they need a definition the tag code can test, and none is written. Decoy tiles, T or cross pieces: `rules.gd` requires every tile on the route and has no T or cross piece. 6×6 boards: not built, since the 44 pt tile fit on device is not verified.
- **Difficulty score** (`difficulty()` in `tools/levelgen/pipe-garden.py`, mirrored in `tests/test_breathers.gd`): rotations to solve from the start orientations (fewest turns per tile, summed) + corner (L) tiles on the route + ambiguous tiles (tiles with two or more orientations that keep every port on the board). Route length in tiles is always the board's tile count, so the corner count stands in for route complexity.
- **Breathers:** boards 9, 18, 27, 36, 45, 54, 63, 72, 81, 90 and 99 (every ninth board; the last one is board 99, next to the final board). Each breather scores below the mean of the up to four same-size boards before it and below the board after it. Scores: 9 is 30 (the four before average 32, board 10 scores 37), 18 is 38, 27 is 40, 36 is 42, 45 is 44, 54 is 46, 63 is 47, 72 is 49, 81 is 51, 90 is 53, 99 is 55. Board 1 scores 14, the lowest of the 100.
- **Board numbers moved:** the whole list was regenerated, so every number now points at a different board. Saved progress and per-board hint counts are keyed by number, so a save from the 60-board build points at different boards.
- **Names:** 100 names, all distinct (checked by counting `scripts/level_data.gd`), 8 to 18 characters, drawn from garden and water words (First Bend, Rain Barrel, Still Pond).

## Content runway

Estimates only; no solve time has been measured in play. Estimated minutes per board: 3 for 3×3, 5 for 4×4, 8 for 5×5.

| Board size | Boards | Estimated minutes per board (unmeasured) | Subtotal |
| --- | --- | --- | --- |
| 3×3 | 1 | 3 | 3 min |
| 4×4 | 10 | 5 | 50 min |
| 5×5 | 89 | 8 | 712 min |
| **Total** | **100** | | **765 min ≈ 12.75 hours** |

The checklist target (L7) is about 600 minutes, so the runway overshoots it by about 165 minutes on these estimates. The target would need about 65 4×4 boards, but only 38 symmetry-distinct, uniquely solvable 4×4 layouts exist; with all 38 the lowest possible total is 681 minutes. At 15 minutes a day, the 100 boards last about 51 days. Today's board draws from the same 100, so it adds no new content.

## Content pipeline (L8)

`python3 tools/levelgen/pipe-garden.py --fresh 20261201 --count 20 --out <path outside games/>` makes 20 new boards from another seed. Each has a layout with exactly one solution, a scramble that is not already solved, and a layout that is not a shipped layout under rotation or reflection. It never writes into `games/`. Result on the current generator: `FRESH pipe-garden seed=20261201 made=20 verified=20 shipped_duplicates=0 seconds=118.7`. Fresh boards do not follow the shipped idea schedule or breathers, so those plan-level checks are not run for them; the shipped plan is unchanged (`--write` output is byte-identical).

## Hints, daily board and badges

- **Hints** (`scripts/hints.gd`, `scripts/hint_log.gd`, `scripts/main.gd` `_hint()`): a two-press hint. The first press names the next pipe on the reference route from the source that does not yet match its solution, and pulses that tile; the status line says which way it must face. The second press on the same board turns that pipe into place through `_turn()`, so Undo removes it. Pipes are never marks, so there is no "mistake" hint. Hint is disabled once the board is solved. Reveals are counted per board on this device and shown as "Solved with N hints." Journey hints use the board number as their key; daily hints use `Daily.level_key(today)`.
- **Today's board** (`scripts/daily.gd`, `scripts/main.gd` `_toggle_daily()`): one board per local date, `Daily.index_for(today, 100)`. Pressing it copies the journey state, plays the daily board in that copy, and disables Previous and Next. The saved journey, its position and its unlocked boards are never written while the daily board is open, and `_turn()` restores the journey's unlocked count after every daily move. **Back to my boards** returns to the journey board. The label under the button shows `Daily.status_text`, refreshed on every refresh. A solve calls `Daily.record_solve`; the streak forgives one missed day. Daily progress is kept in memory only: a daily board that is quit before it is solved starts again next time.
- **Badges and next goal** (`scripts/milestones.gd`): each journey solve calls `Milestones.record(board number, 100)` from `_on_solved()`, and a new milestone line is added to the solve message. A line under the heading shows the badges earned and the next goal, joined by "  •  ". Badges come at 10 (First Ten), 25 (Quarter Hundred), 50 (Half Hundred) and at all 100 boards (Every Board). Daily solves do not count toward badges.
- **Undo (G4):** each undo step stores the pipes, the journey's unlocked count and the turn count. Undoing the finishing turn re-locks the next board and disables Next; badges and the best already recorded stay. `tests/test_undo_fuzz.gd` lets random taps finish the board and has a dedicated solve-then-undo case.
- **First-board coach** (`scripts/coach.gd`, saved in `user://coach.json`): one strip above the board, "Step N of 3": (1) "Tap a pipe to turn it." until the first turn; (2) "Green pipes carry water from the end piece. Join them all into one route." until a turn adds connected tiles, or three turns; (3) "Stuck? Hint shows where to look." until Hint or a solve. Solving at step 1 ends it. Once done it never shows again.
- **Turns and best** (`scripts/records.gd`, `user://pipe_records.json`): every press counts as a turn, hint turns included; Restart and loading a board reset the count, Undo puts it back. On solve the status adds "Solved in N turns. The neatest route takes P." (or "…, the neatest route." when N equals P). P is the exact minimum presses from the start orientations. The best per board is kept under the same key as hints (journey index, or the daily key) and shown as "Your best here: N turns." No score, stars or timer.

## Events

The game collects no game-specific event-funnel analytics. Store reports provide installs and crashes; shared first-party telemetry provides monthly active device counts. The events below are named by the checklist (E2); the game does not send any of them.

| Event | Where it happens in code |
| --- | --- |
| First launch | `main.gd` `_ready()`: the save file is absent, so `Progress.load_saved()` returns a fresh state. |
| Level start | `main.gd` `_load_level()`, called on launch, Previous, Next, Today's board and Back to my boards. |
| Level solve | `main.gd` `_turn()` calls `_on_solved()` once, when the board first becomes complete; the solved branch of `_refresh()` shows the message. |
| Level quit | No hook. The app has no quit handler, and Previous and Next change the board without a separate quit event. |
| Hint | `main.gd` `_hint()`, with the `HintLog.step()` result: nudge or reveal. |
| Daily play | `main.gd` `_enter_daily()` (start) and the daily branch of `_on_solved()` (solve, `Daily.record_solve`). |
