# Sliding Tiles: design system v0.2 (warm wood)

> **Telemetry:** Configured native releases send minimal first-party usage statistics (such as app opens, sessions and active days) to count monthly active devices (a proxy for MAU). Collection is on by default with a Settings off switch; builds without telemetry configuration, Web exports and forks send nothing. No user content is sent. See [Game Foundry telemetry policy](../../docs/TELEMETRY.md).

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
| `surface_alt` | `#5C3A22` | Pressed state of the outline buttons (Hint, Restart) |
| `tonal` | `#6A4628` | Undo: the one soft-filled action below the board (ink text 6.82 : 1) |
| `ink` | `#F6E7C8` | Headings, body text, labels on dark surfaces |
| `ink_muted` | `#D9C3A0` | Captions, meta line, navigation text, secondary button outline |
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
- **Primary button (Next, only once the board is solved):** `accent` fill, `accent_ink` text. Hover +6 %, pressed −8 % with 1 px shadow, focus 3 px `focus` ring, disabled falls back to the same fill with the disabled text colour. Before the solve Next is a navigation button.
- **Undo (tonal):** `tonal` fill, a 1 px `ink_muted` edge, `ink` text, the same size as the others. It is the one soft-filled button under the board.
- **Secondary buttons (Hint, Restart):** no fill at rest, a 2 px `ink_muted` outline, `ink` text, no shadow; hover `surface`, pressed `surface_alt`.
- **Navigation (Previous, Next, Today's board):** a quiet text row, no fill or border, `ink_muted` text, 54 px tall. Copy challenge sits in a second quiet text row under it, never a bordered button.
- **Layout order:** headline and rules once; one meta line (chapter on journey boards, then the badge goal, `ink_muted`); the board, which is the main action (no input pad, so no filled button before a solve); the move count; the tap rule ("Tap only a numbered tile beside the blank…") on every board; the action row (Undo tonal, Hint and Restart outlined); the navigation row; the quiet extras row (Copy challenge); today's status; Reduce motion.
- **Reduce motion switch:** a `CheckButton` in a 48 px row, `ink` text, saved to `user://settings.json`.
- **Panels:** the tray (`surface`) and the status text block with no border.
- **Status banner:** the status line under the board. It holds text only; success and alert colours are reserved for the solved and conflict copy. When nothing is wrong and the puzzle is unsolved it is empty: the move count already says where the board stands.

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
| stamp | solved | 220 | BACK out | IN ORDER stamp `scale` 1.25 → 1 (instant with Reduce motion) |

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
7. Headless tests pass: every `tests/test_*.gd` (27 files as of run 20261206-1803).

## Sound and haptics

- **Voice:** studio family, CC0 clips from Kenney's sound library (kenney.nl), filtered and levelled by `tools/store_catalog/sfx.py`; exact clips in `assets/sfx/sources.json`. Mid-range only (high-pass 150 Hz, low-pass 6 kHz), soft attack, quiet peaks; the solve is the loudest moment, the tap the quietest.
- **Events** (fired from `scripts/motion.gd`, so they play even with Reduce motion on):

| Event | Sound | Vibration |
|---|---|---|
| tap | soft click | 8 ms, light |
| place | light select tone | 14 ms |
| error | soft low cue, never a buzzer | two 22 ms pulses |
| row / region / word complete | rising two-tone | two short pulses |
| solved | confirmation with a glass ting | three pulses, the last strongest |
| next / previous level | quiet switch | none |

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

180 authored 3×3 starts, read from `scripts/level_factory.gd`. The board size and the rule never change: slide an orthogonal neighbour into the gap. What a board can add is one of the sixteen ideas below. Board 1 uses none of them.

**Ideas (16).** Eight depth steps: the shortest solution is 12, 14, …, 26 moves or more. Eight start structures: the gap starts on a middle edge or in the centre; an outer row or column is already in order; exactly 3, 4 or 5 squares are out of place (the gap counts); a tile already in its place has to leave it and come back on the shortest route; the solution is at least 10 moves longer than the tiles' distances. `scripts/level_plan.gd` (`ideas_in`) computes these tags from the board data only (start, stored minimum and reference moves). `tools/levelgen/sliding-tiles.py` (`idea_tags`) computes the same tags, and `tests/test_level_plan.gd` checks the schedule.

**Idea schedule (board → idea introduced).** Each board adds at most one idea not seen earlier. Ideas arrive every 10–12 boards; the last one is at board 175, at or after N − 12 = 168.

| Board | New idea | Board | New idea |
| --- | --- | --- | --- |
| 10 | 12+ moves | 98 | 18+ moves |
| 21 | gap on a middle edge | 109 | long way round (10+ moves beyond the tile distances) |
| 32 | 14+ moves | 120 | 20+ moves |
| 43 | gap in the centre | 131 | 22+ moves |
| 55 | a tile must leave its place and come back | 142 | exactly four squares out of place |
| 65 | 16+ moves | 154 | 24+ moves |
| 76 | exactly three squares out of place | 164 | exactly five squares out of place |
| 87 | an outer row or column already in order | 175 | 26+ moves |

**Breathers (QA checklist L6).** Boards 9, 18, 27, …, 171 and 179 are breathers. Each scores strictly below the mean of the four boards before it and below the board after it. Margins below the mean of the four boards before are 5 moves (4.75 to 5.25 on some boards), 6 at board 18, and 2 at board 9, where the opening has only 6- and 8-move boards. Breather depths run from 6 to 21. `tests/test_breathers.gd` checks board 1 among the three easiest and a breather in every window, including 178–180.

- **Gentle rise.** Between introductions, a board may only reach the highest depth already introduced plus one move. The depth ramp follows the depth steps: 6–8 moves at the start, then 12–13 (from board 10), 14–15 (32), 16–17 (65), 18–19 (98), 20–21 (120), 22–23 (131), 24–25 (154), and 26 from board 175.
- **Honest limits.** The three-, four- and five-square ideas come from far fewer starts than the depth steps (three squares out: 136 reachable starts in all, four: 450, five: 2,884), so their boards are chosen from small pools. The ideas describe start structure, not new rules. 4×4 boards are not in this round: the rules, the layout and the hint solver are written for nine cells and a 3×3 goal, and the 44 pt largest-board check is therefore not applicable.
- **Names:** 180 names, each distinct (checked in `tests/test_levels.gd`), built from everyday places, plants and objects (Harbor, Willow, Lantern, Hedge).
- **Duplicates (L3):** `tests/test_level_symmetry.gd` finds 180 distinct starts and 180 distinct keys. The generator checks a stricter test: no two starts are the same under the eight rotations and reflections of the grid.

## Content runway

Estimates only; no solve time has been measured in play.

| Depth band | Boards | Estimated minutes per board (unmeasured) | Subtotal |
| --- | --- | --- | --- |
| 4–14 moves | 50 | 2 | 100 min |
| 15–20 moves | 76 | 3 | 228 min |
| 21–26 moves | 54 | 4 | 216 min |
| **Total** | **180** | | **544 min ≈ 9.1 hours** |

The checklist target (L7) is about 600 minutes. **The runway falls short by about 56 minutes (9%).** Reaching 600 at these estimates needs about 20 more boards at 21 moves or more, which breaks the gentle rise, so it is left to a later round. At 15 minutes a day, the 180 boards last about 36 days. Today's board draws from the same 180, so it adds no new content.

## Hints, daily board and badges

- **Hints** (`scripts/hints.gd`, `scripts/hint_log.gd`): a two-press hint. The first press names the next tile to slide and pulses its area; the board does not change. A second press on the same board slides that tile through the normal move path, so Undo removes it. The tile is the first slide on a shortest route (IDA* with Manhattan distance and linear conflict). The puzzle has no wrong marks, so there is no mistake step. Hint is disabled once the board is solved. Reveals are counted per board on this device and shown as "Solved with N hints." Journey hints use the board number as their key; daily hints use `Daily.level_key(today)`.
- **Today's board** (`scripts/daily.gd`, `scripts/main.gd` `_toggle_daily`): one board per local date, `Daily.index_for(today, 180)`. Pressing it copies the journey state aside and plays the daily board in that copy. Previous and Next are disabled. The journey is not written while the daily board is open, so its position and unlocked boards never move. **Back to my boards** returns to the journey board. The label under the button shows `Daily.status_text`, refreshed on every change. A daily solve calls `Daily.record_solve`; the streak forgives one missed day.
- **Tiles home** (`Rules.home_slots`, `Rules.tiles_home`): a numbered tile in its goal slot carries a 4 px engraved underline (a shape cue, `tile_ink` on non-movable tiles, `accent` on movable ones), its spoken name ends in "home", and the line under the board reads "Tiles home: N of 8". The count can fall on a shortest route, since a home tile sometimes has to leave and come back; it is orientation, not a score. `tests/test_tiles_home.gd`.
- **Move count** (`main.gd` `moves`): counts slides on the board, independent of the 60-entry Undo history, so it stays right on long boards. Undo lowers it, Restart and a board change reset it. `tests/test_move_count.gd`.
- **Personal best** (`scripts/best_moves.gd`, `user://best_moves.json`, on this device only): a solve adds "Solved in N moves. You found the shortest route." when N equals the verified minimum, otherwise "Solved in N moves. Your best: B. Shortest route: M." Nothing is recorded for a board resumed mid-solve after relaunch (the slide count of the earlier session is not kept). Journey keys are board indices; daily keys are `Daily.level_key`. A corrupt file reads as empty. `tests/test_best_moves.gd`.
- **IN ORDER stamp:** on a solved board a stamp (`accent` plate, `accent_ink` 22 px text, 3 px `edge` border, tilted −6°) appears in a row under the tray. It enters at scale 1.25 → 1 over 220 ms BACK out; with Reduce motion it appears at rest. It ignores taps and hides on Undo, Restart and board change. Showing the row moves the status text and buttons down by about 40 px. `tests/test_solve_stamp.gd`.
- **Badges and next goal** (`scripts/milestones.gd`): each journey solve calls `Milestones.record(board number, 180)`, and a new milestone line is added to the solve message. A label under the heading shows the badges earned and the next goal, joined by "  •  ". Badges come at 10 (First Ten), 25 (Quarter Hundred), 50 (Half Hundred) and at all 180 boards (Every Board). Daily solves do not count toward badges. A solve is recorded when it happens; undoing the move afterwards does not take the badge, the unlocked board or the streak back.

## Content pipeline (L8)

`python3 tools/levelgen/sliding-tiles.py --fresh SEED [--count 20]` makes new boards from SEED in the shipped depth band (12 to 26 moves) and runs the same checks as shipped boards: a permutation, exact shortest depth by an independent search, a legal reference solution, no symmetric duplicate of any shipped board, and unique names. It never writes into `games/`; `--out PATH` writes the boards as JSON to a path you give. Result line, seed 20261201: `FRESH sliding-tiles seed=20261201 made=20 verified=20 shipped_duplicates=0 seconds=0.6`. Names and starts come from the existing word pools, so no new hand-written content is needed.

## Events

The game collects no game-specific event-funnel analytics. Store reports provide installs and crashes; shared first-party telemetry provides monthly active device counts. The events below are named by the checklist (E2); the game does not send any of them.

| Event | Where it happens in code |
| --- | --- |
| First launch | `main.gd` `_ready()`: the save file is absent, so `Progress.load_saved()` returns a fresh state. |
| Level start | `main.gd` `_load_level()`, called on launch, Previous, Next, Today's board and Back to my boards. |
| Level solve | `main.gd` `_tap()` when the move completes the board, which calls `_on_solved()` once per solve; the solved branch of `_refresh()` shows the message. |
| Level quit | No hook. The app has no quit handler, and Previous and Next change the board without a separate quit event. |
| Hint | `main.gd` `_hint()`, with the `HintLog.step()` result: nudge or reveal. |
| Daily play | `main.gd` `_enter_daily()` (start) and `_on_solved()` in the daily session (solve, `Daily.record_solve`). |
