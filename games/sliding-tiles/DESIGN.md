# Sliding Tiles: design system v0.2 (warm wood)

## 1. Positioning and emotional promise

A calm wooden sliding-tile puzzle for adults who want a classic board they can read at a glance. Each tile is a physical block that slides into the open gap, and the board answers every move at once without ever hurrying the player. Nothing here claims to train memory or health; the promise is a tidy, honest puzzle.

**Three adjectives:** tactile · warm · unhurried.

**Signature interaction:** the moved tile physically slides into the empty slot (about 140 ms, cubic ease-out). The game state changes first; the slide only follows it. Completed rows light up one at a time, and the solved board gets one restrained burst.

## 2. Colour tokens

Sampled from `icon.png`: walnut background `#3C2418` to `#784E36`, tray `#54361E`, recess `#482A18`, tan tile `#EACCA2`, numerals `#784E2A`.

| Token | Hex | Use |
| --- | --- | --- |
| `bg` | `#3C2418` | Page background and the empty slot (a hole, darker than the tray) |
| `surface` | `#54361E` | Board tray, status surfaces |
| `surface_alt` | `#5C3A22` | Secondary buttons (Undo, Restart, Previous, Reduce motion row) |
| `ink` | `#F6E7C8` | Headings, body text, labels on dark surfaces |
| `ink_muted` | `#D9C3A0` | Captions and secondary explanation |
| `accent` | `#E0A458` | Primary button (Next), movable-tile outline, row sweep glow |
| `accent_ink` | `#3C2418` | Text on `accent` |
| `tile` | `#EACCA2` | Every numbered tile face |
| `tile_ink` | `#784E2A` | Numerals on tiles |
| `edge` | `#7A5238` | Hairline wood edge on every tile and button |
| `focus` | `#FFD27A` | Keyboard focus ring; completed-row glow |
| `success` | `#B5D08A` | Solved state accent (always paired with the words "Solved!") |
| `alert` | `#F2977F` | Violation or conflict accent (always paired with text) |

**WCAG contrast (computed):**

| Pair | Ratio | Requirement |
| --- | --- | --- |
| `ink` on `bg` | 11.79 : 1 | ≥ 4.5 pass |
| `ink` on `surface` | 8.93 : 1 | ≥ 4.5 pass |
| `ink_muted` on `surface` | 6.38 : 1 | ≥ 4.5 pass |
| `accent_ink` on `accent` | 6.60 : 1 | ≥ 4.5 pass |
| `tile_ink` on `tile` | 4.67 : 1 | ≥ 4.5 pass |
| `accent` on `surface` | 5.00 : 1 | ≥ 4.5 pass |
| `alert` on `surface` | 4.94 : 1 | ≥ 4.5 pass |
| `success` on `surface` | 6.42 : 1 | ≥ 4.5 pass |
| `focus` on `surface` | 7.67 : 1 | ≥ 3 : 1 non-text pass |

**State is never colour-only.** A movable tile is marked by a 3 px `accent` outline and a lift shadow, and it is the only tile that responds to a tap. Solved shows the words "All eight tiles are back in order. Solved!". Conflicts show a shake and the existing status text.

## 3. Typography scale

Godot's default face, with the weights the engine gives it.

| Role | Size | Weight | Notes |
| --- | --- | --- | --- |
| Title ("Bring the numbers home.") | 28 px | Bold | Two lines allowed |
| Heading (puzzle name line) | 16 px | Regular | Caps only for the kicker line (16 px) |
| Body | 16 px | Regular | Instructions, status |
| Caption | 16 px | Regular | Footnotes, the privacy line |
| Button label | 17 px | Bold-ish (default) | Min 54 px tall |
| Tile numeral | 25 px | Bold | Tile 96 px square |

## 4. Spacing and layout

- **Base unit:** 4 px. Column rhythm 12 px; horizontal page gutter 16 px; top 20 px, bottom 24 px.
- **Tray:** 12 px inner padding, 16 px corner radius, 8 px shadow lifting it off the page.
- **Grid gaps:** 4 px between tiles (pitch 100 px for the 96 px tile).
- **Touch targets:** all buttons and the Reduce motion switch are at least 48 px tall; tiles are 96 px.
- **Safe margins:** 414 × 896 layout, the content scrolls on short screens, no horizontal scroll.

## 5. Components

- **Tile (movable):** `tile` face, 3 px `accent` outline, 12 px radius, 4 px shadow at offset (0, 2). Hover lightens by 6 %, pressed darkens by 8 % and drops the shadow to 1 px.
- **Tile (not movable):** `tile` face, 1 px `edge` outline, same shadow. Disabled, so it cannot be tapped.
- **Empty slot:** `bg` fill, no shadow, no outline, disabled.
- **Primary button (Next):** `accent` fill, `accent_ink` text. Hover +6 %, pressed −8 % with 1 px shadow, focus 3 px `focus` ring, disabled falls back to the same fill with the disabled text colour.
- **Secondary buttons (Undo, Restart, Previous, Copy challenge):** `surface_alt` fill, `ink` text, 1 px `edge` outline, same hover and pressed rules.
- **Reduce motion switch:** a `CheckButton` in a 48 px row, `ink` text, saved to `user://settings.json`.
- **Panels:** the tray (`surface`) and the status text block with no border.
- **Status banner:** the status line under the board. It holds text only; success and alert colours are reserved for the solved and conflict copy.

## 6. States

- **Idle:** the board at rest, every tile at scale 1.
- **Selected (tap):** a 92 % press dip on the tapped tile.
- **Related / peer:** the tiles beside the empty slot are movable and show the accent outline. Nothing else is highlighted.
- **Conflict:** a tap that is not a legal slide shakes that tile sideways and leaves the state unchanged. A text cue remains on the status line.
- **Completed group:** a row that matches its goal order lights in `focus` for one wave, once, when it becomes correct. Rows that break again do not replay.
- **Solved:** the status line says the puzzle is solved and Next becomes available. All nine cells get the completion wave, and a single small celebration bursts from the tray.

## 7. Motion system

| Name | Trigger | Duration (ms) | Easing | Property |
| --- | --- | --- | --- | --- |
| press | tap a tile | 90 | BACK out | `offset_transform_scale` 0.92 → 1 |
| pop | tile placed in the gap | 180 | BACK out | `offset_transform_scale` overshoot → 1 |
| slide (game-specific) | tile moves into the gap | 140 | CUBIC out | `offset_transform_position` old slot → 0 |
| shake | illegal tap | 260 | SINE in-out | `offset_transform_position` x, damped |
| sweep | a row becomes correct | 35 ms stagger, 260 total | SINE out / BACK out | `offset_transform_scale` 1.08 → 1 and `self_modulate` to `focus` and back |
| intro | level load or restart | 16 ms stagger, 220 total | BACK out | scale 0.86 → 1, fade in, rise 10 px |
| level swap | Next or Previous | 280 | CUBIC out | board slides 48 px and fades in |
| celebrate | solved | ≤ 1100, 22 pieces | CUBIC out | soft `tile`, `accent`, `success` pieces that fade out |

**Signature moment:** the tile slide. Its duration is intentionally shorter than the shared 280 ms slide, so repeated play keeps up. Level swaps keep the shared 280 ms.

## 8. Reduced motion

Turning **Reduce motion** on makes every call instant: the tile lands on its slot at once, the sweep and intro are skipped, and the level swap is an instant change. The celebration is omitted entirely, and no effect flashes. The setting is saved in `user://settings.json` as `{"reduced_motion": bool}` and is read on launch.

## 9. Haptics, accessibility, icon and screenshots

- **Haptics:** light patterns for tap, place, mistakes and solve, each switchable with Vibration; see § Sound and haptics.
- **Accessibility checklist:** every tile has an accessibility name with its row, column and value; the empty slot is named "empty"; Undo and Restart remain visible; focus ring on every control; tapping only works on movable tiles; no timer.
- **Icon and screenshots:** keep the walnut background and the tan numbered tiles. Do not add new trade dress. Screenshots show the initial board, a legal intermediate move, the shake on an illegal tap, and the solved state.

## 10. QA checklist

1. Each tap moves exactly one tile into the gap, and the slide starts from the old slot and lands on the new one within 140 ms.
2. Reduce motion on: no tween runs on the moved tile after a tap, and the setting survives a relaunch.
3. The completed-row wave plays once per row, and the solved celebration runs once.
4. Every tile numeral is `tile_ink` on `tile` and passes 4.5:1; every label passes 4.5:1 on its surface.
5. Layout holds at 414 × 896 with no clipped labels, and the tray fits without horizontal scroll.
6. Undo and Restart reverse the slide visually and in state.
7. Headless tests pass: `test_rules`, `test_progress`, `test_scene`, `test_motion`.

## Sound and haptics

- **Voice:** soft piano in G major, original sounds synthesized by `tools/store_catalog/sfx.py` (no samples). Mid-range only (about 250 Hz to 4.5 kHz), soft attack, quiet peaks; the solve is the loudest moment, the tap the quietest.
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

Sliding Tiles gives an adult a calm, honest wooden puzzle with one rule, no timer and one fair answer per board, for adults 40+ (primary band to test: 50–64, unverified).

## Core loop

```
read the board (tiles 1–8, the gap, the tiles beside it that can slide)
        |
        v
decide: tap a numbered tile beside the gap  --->  Hint (first press) names
        |                                          the next tile to slide
        v
act: tap the tile; Undo, Restart, or Hint again (second press slides it)
        |
        v
feedback: the tile slides into the gap (140 ms, or at once with Reduce motion);
          the status line shows the move count and the verified minimum
        |
        v
solve: 1–8 in order, gap bottom right  --->  "All eight tiles are back in
        |                                    order. Solved!", a sweep, a burst
        v
next: Next board (journey), or Today's board (one shared board a day)
```

## Level plan

Sixty authored 3×3 starts, read from `scripts/level_factory.gd`. The board size never changes, and there is only one rule (slide an orthogonal neighbour into the gap), so no twist arrives alone or combined. The only thing that changes across the order is the verified shortest solution depth.

Play order is set by `breather_order()` in `tools/levelgen/sliding-tiles.py`. The score of a board is its stored shortest solution depth (the hint test checks it against the solver).

| Boards | Shortest solution (moves) | What changes |
| --- | --- | --- |
| 1–8 | 4, 8, 12, 15, 15, 15, 16, 16 | Opening: board 1 (First Shift, 4 moves) is the easiest. Steps of four moves, then three, reach 15. |
| 9, 18, 27, 36, 45, 54 | 6, 10, 14, 15, 15, 16 | Breathers. Each is about 6 to 10 moves below the mean of the four boards before it, and below the board after it. |
| Other boards (10–59, excluding breathers) | 15 to 27, ascending | Plateaus of four or five boards at each depth, rising one move per step. |
| 60 | 28 | Longest board, Silver Lantern. |

- **Introduce → test → combine:** not applicable. The rule is the same from board 1; the only step is depth.
- **Breathers (QA checklist L6):** boards 9, 18, 27, 36, 45 and 54 are breathers. `tests/test_breathers.gd` checks that board 1 is among the 3 easiest and that a breather sits in each window 8–10, 17–19, 26–28, 35–37, 44–46 and 53–55. A breather scores below the mean of the four boards before it and below the board after it. The score is the stored depth, so `breather_order()` never changes a board's content.
  - Trade-off: no step of the non-breather order is more than four moves (the opening steps are 4, 4, 3). A step of two or less at every position was not possible: the best breather margin was −0.5 moves under that cap. Four moves gives a margin of 5.75.
  - The breather margin is about 6 to 10 moves (see the table above), so breathers are clearly easier than the boards around them.
- **Names:** 60 names, each distinct (checked in `tests/test_levels.gd`), 9 to 18 characters, built from everyday places, plants and objects (Harbor, Willow, Lantern, Hedge). The names are longer than the 8–14 characters the other games aim for. The data has no named packs.
- **Duplicates (L3):** `tests/test_level_symmetry.gd` finds 60 distinct starts and 60 distinct keys. The key takes the start and the goal through all eight rotations and reflections together. Only the identity fixes the goal, so a mirrored start is a different puzzle. Tile numbers are not interchangeable, so no relabelling is applied. No duplicate pairs were found.

## Content runway

Estimates only; no solve time has been measured in play.

| Depth band | Boards | Estimated minutes per board (unmeasured) | Subtotal |
| --- | --- | --- | --- |
| 4–14 | 6 | 2 | 12 min |
| 15–20 | 25 | 3 | 75 min |
| 21–28 | 29 | 4 | 116 min |
| **Total** | **60** | | **203 min ≈ 3.4 hours** |

The checklist target (L7) is 10 hours for a player who plays 15 minutes a day, which is 600 minutes. **The runway falls short:** about 400 minutes (6.6 hours) short on these estimates. At 15 minutes a day, the 60 boards last about 14 days. Matching the target at this average (about 3.4 minutes per board) would need about 177 boards. Today's board draws from the same 60, so it adds no new content.

## Hints, daily board and badges

- **Hints** (`scripts/hints.gd`, `scripts/hint_log.gd`): a two-press hint. The first press names the next tile to slide and pulses its area; the board does not change. A second press on the same board slides that tile through the normal move path, so Undo removes it. The tile is the first slide on a shortest route (IDA* with Manhattan distance and linear conflict). The puzzle has no wrong marks, so there is no mistake step. Hint is disabled once the board is solved. Reveals are counted per board on this device and shown as "Solved with N hints." Journey hints use the board number as their key; daily hints use `Daily.level_key(today)`.
- **Today's board** (`scripts/daily.gd`, `scripts/main.gd` `_toggle_daily`): one board per local date, `Daily.index_for(today, 60)`. Pressing it copies the journey state aside and plays the daily board in that copy. Previous and Next are disabled. The journey is not written while the daily board is open, so its position and unlocked boards never move. **Back to my boards** returns to the journey board. The label under the button shows `Daily.status_text`, refreshed on every change. A daily solve calls `Daily.record_solve`; the streak forgives one missed day.
- **Badges and next goal** (`scripts/milestones.gd`): each journey solve calls `Milestones.record(board number, 60)`, and a new milestone line is added to the solve message. A label under the heading shows the badges earned and the next goal, joined by "  •  ". Badges come at 10 (First Ten), 25 (Quarter Hundred), 50 (Half Hundred) and at all 60 boards (Every Board). Daily solves do not count toward badges. A solve is recorded when it happens; undoing the move afterwards does not take the badge, the unlocked board or the streak back.

## Events

The game collects no analytics. Measurement uses App Store Connect and Play Console reports. The events below are named by the checklist (E2); the game does not send any of them.

| Event | Where it happens in code |
| --- | --- |
| First launch | `main.gd` `_ready()`: the save file is absent, so `Progress.load_saved()` returns a fresh state. |
| Level start | `main.gd` `_load_level()`, called on launch, Previous, Next, Today's board and Back to my boards. |
| Level solve | `main.gd` `_tap()` when the move completes the board, which calls `_on_solved()` once per solve; the solved branch of `_refresh()` shows the message. |
| Level quit | No hook. The app has no quit handler, and Previous and Next change the board without a separate quit event. |
| Hint | `main.gd` `_hint()`, with the `HintLog.step()` result: nudge or reveal. |
| Daily play | `main.gd` `_enter_daily()` (start) and `_on_solved()` in the daily session (solve, `Daily.record_solve`). |
