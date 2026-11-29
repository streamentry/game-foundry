# Pipe Garden — visual and motion system v0.2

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

Contrast (WCAG 2.x, computed):

- `ink` on `surface` 11.66:1; `ink` on `bg` 10.67:1; `ink` on `surface_alt` 9.07:1
- `accent_ink` on `accent` 5.28:1
- `ink_muted` on `bg` 5.95:1; on `surface_alt` 5.06:1
- `success` on `surface` 6.02:1; `error` on `surface` 6.14:1
- `focus` on `bg` 10.67:1

State is never color-only. Route completion is stated in words ("All N pipes form one
connected route. Flow complete!"), each tile shows its shape name (END, LINE, BEND) and its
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

- Base unit 4 px. Screen gutter 16 px left and right, 20 px top, 24 px bottom.
- Column separation 12 px; button row separation 8 px; grid gap 4 px.
- Board tile 96 px on the 3×3 grid, 76 px on 4×4 and 64 px on 5×5 (min touch target 48 px; every size exceeds it).
- Every control has a minimum height of 48 px (buttons 54 px). The whole column scrolls at short
  heights, so nothing is cut off at 414×896.

## 4. Components

- **Board cell (pipe tile):** `surface` fill, 1 px `#C9BE9F` border, 12 px corner radius, soft
  2–3 px shadow. END cells use `surface_alt`. Hover lightens the fill by 4 %; pressed darkens it
  by 6 % and draws the 3 px `accent` border; focus draws the 3 px `focus` ring.
- **Primary button (Next):** `accent` fill, `accent_ink` text. Normal, hover (+4 % light), pressed
  (−6 % dark), focus (3 px ring), disabled (text `ink_muted`, fill `surface_alt`, no shadow).
- **Secondary button (Undo, Restart, Previous, Copy challenge):** `surface_alt` fill, `ink` text,
  same state set.
- **Reduce-motion control:** a `CheckButton` labelled "Reduce motion", 48 px tall, in the controls
  area below the Undo/Restart row. Its state is saved in `user://settings.json`.
- **Panel / status banner:** status text is plain body text in `ink`; success state adds the
  word "complete" and uses `success`.

## 5. States

- **Idle:** surface fill, neutral border.
- **Selected (last tapped):** 3 px `accent` border; the same tile carries the pop motion.
- **Carries water (connected):** a cream ring round the hub, in addition to the green body, so the route is not shown by colour alone. Idle pipes have no ring.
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
| sweep | route complete | 260 per tile, stagger 35 | sine / back out | scale 1.08, `self_modulate` glow |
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

- **Voice:** wooden marimba in D major, original sounds synthesized by `tools/store_catalog/sfx.py` (no samples). Mid-range only (about 250 Hz to 4.5 kHz), soft attack, quiet peaks; the solve is the loudest moment, the tap the quietest.
- **Events** (fired from `scripts/motion.gd`, so they play even with Reduce motion on):

| Event | Sound | Vibration |
|---|---|---|
| tap | soft tick | 8 ms, light |
| place | one warm note | 14 ms |
| error | two gentle falling notes, never a buzzer | two 22 ms pulses |
| row / region / word complete | two rising notes | two short pulses |
| solved | rising major arpeggio with a soft tail | three pulses, the last strongest |
| next / previous level | quiet airy sweep | none |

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

Sixty authored boards, read from `scripts/level_data.gd`. The only rule is one open route through every tile, and it never changes. Each board is square and has one source and one end. The tile mix (straight I, corner L) is the only thing that varies besides size. Counts below are read from the data; the generator header says each board has one solution, and `tests/test_levels.gd` checks only that the reference solution is accepted.

| Boards | Size | Straights (I) per board | Corners (L) per board | What is new |
| --- | --- | --- | --- | --- |
| 1–3 | 3×3 | 2–3 | 4–5 | 3×3 first appears at board 1. |
| 4–30 | 4×4 | 2–8 | 6–12 | 4×4 first appears at board 4. |
| 31–60 | 5×5 | 4–15 | 8–19 | 5×5 first appears at board 31. |

- **Introduce → test → combine:** not met. Board 1 (First Bend) already has the source, the end, straights and corners together, so no piece type is introduced alone. The size steps (3, 4, 5) are the only staged change.
- **Difficulty score** (`difficulty()` in `tools/levelgen/pipe-garden.py`, mirrored in `tests/test_breathers.gd`): rotations to solve from the start orientations (fewest turns per tile, summed) + corner (L) tiles on the route + ambiguous tiles (tiles with two or more orientations that keep every port on the board). Route length in tiles is always the board's tile count, so the corner count stands in for route complexity.
- **Breathers:** boards 9, 18, 27, 36, 45 and 54 (QA checklist L6). Order is fixed by `breather_order()` in the generator: bands 3×3, then 4×4, then 5×5. Each band is cut into segments that end at a breather. Inside a segment the boards rise by score, and the segment's easiest board is placed last as the breather. Scores: 9 is 20 (the four before it average 24.75; board 10 scores 27), 18 is 27, 27 is 31, 36 is 38, 45 is 42, 54 is 47. Board 1 scores 13, the lowest of the 60.
- **Board numbers moved:** the reorder changed which board sits at each number, and names and content moved with their boards. Saved progress and per-board hint counts are keyed by number, so an existing save now points at a different board.
- **Names:** 60 names, all distinct (checked by counting `scripts/level_data.gd`), 9 to 18 characters, drawn from garden and water words (First Bend, Rain Barrel, Still Pond).

## Content runway

Estimates only; no solve time has been measured in play. Estimated minutes per board: 3 for 3×3, 5 for 4×4, 8 for 5×5.

| Board size | Boards | Estimated minutes per board (unmeasured) | Subtotal |
| --- | --- | --- | --- |
| 3×3 | 3 | 3 | 9 min |
| 4×4 | 27 | 5 | 135 min |
| 5×5 | 30 | 8 | 240 min |
| **Total** | **60** | | **384 min ≈ 6.4 hours** |

The checklist target (L7) is 10 hours for a player who plays 15 minutes a day, which is 600 minutes. **The runway falls short:** about 216 minutes (3.6 hours) short on these estimates. At 15 minutes a day, the 60 boards last about 26 days. Matching the target at this mix would need about 94 boards. Today's board draws from the same 60, so it adds no new content.

## Hints, daily board and badges

- **Hints** (`scripts/hints.gd`, `scripts/hint_log.gd`, `scripts/main.gd` `_hint()`): a two-press hint. The first press names the next pipe on the reference route from the source that does not yet match its solution, and pulses that tile; the status line says which way it must face. The second press on the same board turns that pipe into place through `_turn()`, so Undo removes it. Pipes are never marks, so there is no "mistake" hint. Hint is disabled once the board is solved. Reveals are counted per board on this device and shown as "Solved with N hints." Journey hints use the board number as their key; daily hints use `Daily.level_key(today)`.
- **Today's board** (`scripts/daily.gd`, `scripts/main.gd` `_toggle_daily()`): one board per local date, `Daily.index_for(today, 60)`. Pressing it copies the journey state, plays the daily board in that copy, and disables Previous and Next. The saved journey, its position and its unlocked boards are never written while the daily board is open, and `_turn()` restores the journey's unlocked count after every daily move. **Back to my boards** returns to the journey board. The label under the button shows `Daily.status_text`, refreshed on every refresh. A solve calls `Daily.record_solve`; the streak forgives one missed day. Daily progress is kept in memory only: a daily board that is quit before it is solved starts again next time.
- **Badges and next goal** (`scripts/milestones.gd`): each journey solve calls `Milestones.record(board number, 60)` from `_on_solved()`, and a new milestone line is added to the solve message. A line under the heading shows the badges earned and the next goal, joined by "  •  ". Badges come at 10 (First Ten), 25 (Quarter Hundred), 50 (Half Hundred) and at all 60 boards (Every Board). Daily solves do not count toward badges.
- **Known gap (G4):** Undo after the move that solves a journey board restores the pipes, but not the unlocked count, so the next board stays unlocked. Undo restores the board in every other case. `tests/test_undo_fuzz.gd` never picks a tap that would finish the board, so its 1,000 taps do not reach this case. Not changed here.

## Events

The game collects no analytics. Measurement uses App Store Connect and Play Console reports. The events below are named by the checklist (E2); the game does not send any of them.

| Event | Where it happens in code |
| --- | --- |
| First launch | `main.gd` `_ready()`: the save file is absent, so `Progress.load_saved()` returns a fresh state. |
| Level start | `main.gd` `_load_level()`, called on launch, Previous, Next, Today's board and Back to my boards. |
| Level solve | `main.gd` `_turn()` calls `_on_solved()` once, when the board first becomes complete; the solved branch of `_refresh()` shows the message. |
| Level quit | No hook. The app has no quit handler, and Previous and Next change the board without a separate quit event. |
| Hint | `main.gd` `_hint()`, with the `HintLog.step()` result: nudge or reveal. |
| Daily play | `main.gd` `_enter_daily()` (start) and the daily branch of `_on_solved()` (solve, `Daily.record_solve`). |
