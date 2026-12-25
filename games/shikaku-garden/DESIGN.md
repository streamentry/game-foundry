# Shikaku Garden — design system (v0.3, motion and accessibility pass)

> **Telemetry:** Configured native releases send minimal first-party usage statistics (such as app opens, sessions and active days) to count monthly active installs (a proxy for MAU). Collection is on by default with a Settings off switch; builds without telemetry configuration, Web exports and forks send nothing. No user content is sent. See [Game Foundry telemetry policy](../../docs/TELEMETRY.md).

## 1. Positioning and emotional promise

A quiet spatial puzzle where each number is given its own rectangular bed in a walled garden.
The promise: the rules are fair, the board is calm, and every accepted bed visibly settles into
place. No timer, no streaks, no health or cognitive-benefit claims, and no "senior" styling.

**Three adjectives:** botanical · methodical · comfortable.
**Signature interaction:** draw a bed from corner to corner while the badge counts its squares
("3 × 2 = 6 ✓"). An accepted bed glows and is planted; a finished garden flowers.

## 2. Color tokens

| Token | Hex | Use |
| --- | --- | --- |
| `bg` | `#F7F7EF` | Page (warm ivory), full-screen backdrop |
| `surface` | `#FFFFFF` | Unfilled board cells |
| `surface_alt` | `#E5EDDC` | Neutral buttons (Undo, Restart, Previous) at rest |
| `surface_alt_hover` | `#D5E1CE` | Neutral button hover |
| `surface_alt_pressed` | `#C4D6BA` | Neutral button pressed (darker than hover) |
| `ink` | `#293C36` | Headline, clue numbers, cell text, status text |
| `ink_muted` | `#54665E` | Instructions, captions, disabled text |
| `accent` | `#277A65` | Primary button, selected first corner, kicker text |
| `accent_ink` | `#FFFFFF` | Text on `accent` |
| `accent_hover` | `#185C4B` | Primary button hover and pressed |
| `success` | `#2D6A4F` | Completion confirmation text (always with words) |
| `error` | `#9E3E40` | Invalid-move status text (always with words) |
| `focus` | `#293C36` | 3 px focus ring on board cells; buttons use `accent` ring |
| `lawn` | `#C7D7B0` | Unclaimed squares: the darker lawn the garden is laid out on |
| `lawn_mown` | `#D4E1C2` | Lighter mown stripe in the lawn texture (4 px bands, built in code) |
| `stone` | `#F4F1E6` | Clue squares: raised stone tiles |
| `stone_rim` | `#8F8A74` | Stone tile outline; the 4 px bottom rim makes the tile look raised |
| `frame` | `#1E3F2E` | The garden border: a 4 px frame around the whole board (same as `hedge_edge`) |
| `grid_stroke` | `#BDCFC1` | 1 px boundary of unclaimed lawn squares |
| `hedge` | `#2F5E45` | Every finished rectangle: one merged hedge block, white numerals |
| `hedge_edge` | `#1E3F2E` | Clipped-hedge outline around each finished rectangle (3 px, rounded at its corners) |
| `bed_1..8` | `#D1E6CA`, `#F0D4AC`, `#D2E3ED`, `#ECD4D8`, `#DCCBEA`, `#F0E6B5`, `#C6E7DF`, `#E2DBCF` | Garden-map thumbnail fills for solved tiles only, in order (`COLORS` in `main.gd`); the board uses `hedge` |
| `glow` | `#FFF1B8` | Sweep tint on an accepted bed (self-modulate, transient); also the focus ring on a hedge square |

**Contrast (WCAG 2.x, computed):**

| Pair | Ratio | Result |
| --- | --- | --- |
| ink on surface | 11.71:1 | pass |
| ink on bg | 10.87:1 | pass |
| ink_muted on bg | 5.67:1 | pass |
| ink_muted on surface_alt | 5.08:1 | pass |
| accent_ink on accent | 5.17:1 | pass |
| accent_ink on accent_hover | 7.86:1 | pass |
| error on surface | 6.53:1 | pass |
| success on surface | 6.39:1 | pass |
| white on hedge | 7.5:1 | pass |
| ink on lawn | 7.7:1 | pass |
| ink on stone | 10.3:1 | pass |
| ink on lawn_mown | 8.5:1 | pass |
| glow focus ring on hedge | 6.6:1 | pass (non-text, 3:1 needed) |

State is never color-only: a selected corner is white text on green with a 3 px border; an
accepted bed is announced in text; an invalid move is announced in text beside the board; a
completed garden is a sentence plus the progress line.

## 3. Typography scale (px, system face)

Sizes are the values set in `scripts/main.gd`. The font is the system sans-serif from
`theme/system_sans.tres`; no bold or medium weight is applied anywhere, so every role is regular.
No player text is below 16 px (`tests/test_text_size.gd`, `tests/test_design_tokens.gd`).
Larger text (§ Display options) scales these sizes up by a quarter.

| Role | Size | Weight | Use |
| --- | --- | --- | --- |
| Title | 27 | regular | Sheet and page titles: "How to play", "Garden map" |
| Heading | 18 | regular | Two lines over the board: the garden's number, then its name and size |
| Body | 16 | regular | Instructions, status message, progress line, daily line |
| Caption | 16 | regular, `ink_muted` | Today's board status line; garden map instructions |
| Button | 16 | regular | All buttons, min height 54; Reduce motion switch; Sound, Vibration and display switches copy it, so also 16 px |
| Cell digit | 21 (4×4, 5×5) / 19 (6×6, 7×7) | regular | Clue numbers |

## 4. Spacing and layout

- Base unit 4 px. Horizontal margin 18 px, top/bottom 22 px. Vertical rhythm 12 px.
- Grid gap 0 px: squares touch so a finished rectangle reads as one block. Button gap 8 px. Controls stacked full-width below the board.
- Cell size: 70 px (4×4), 61 px (5×5), 52 px (6×6), 48 px (7×7), or less where the screen is narrower (47 px for 7×7 at 375 px), so the whole board always shows. The board sits in a 4 px garden frame. All ≥ the 48 px minimum touch target. A 7×7 board with 4 px gaps is 374 px wide, which fits a 414 px screen inside the 18 px margins.
- Layout target 414×896 (portrait phone). The board is centred; a vertical scroll absorbs
  compact heights. No horizontal scroll.
- Safe margins: content keeps 18 px from the screen edge.

## 5. Components

- **Board cell:** 7 px corner radius. Unclaimed: `lawn` fill with `lawn_mown` stripes and a 1 px `grid_stroke` edge (drawn in the texture), square corners. Covered: `hedge` fill with white numerals; inner edges have no stroke, outer edges a 3 px `hedge_edge` outline rounded at the rectangle's corners, so each rectangle is one block. Focus ring: 3 px `glow` on a covered square, `ink` on lawn. Selected: `accent` fill, `accent_ink` text, 3 px `accent`
  border. Focus: 3 px `focus` ring, inset.
- **Clue cell:** a raised `stone` tile with a 4 px `stone_rim` bottom edge; the number is the only text, bold, ink. Covered clue squares take the `hedge` treatment with white numerals.
- **Button weights.** Nothing is filled while playing; the board is the action. The garden map is a separate page: its current tile is the one filled green action, and Close is outline.
  - **Tonal (Undo, the one tool with a fill):** `surface_alt` fill, 1 px `ink` border, `ink` text (9.74:1 on `surface_alt`, 7.62:1 when pressed). Hover `surface_alt_hover`; pressed `surface_alt_pressed`; disabled `surface_alt` at 55% alpha with a 1 px `ink_muted` border.
  - **Outline (Hint, Restart):** `bg` fill, 2 px `ink` border, `ink` text. Hover `surface_alt_hover`; pressed `surface_alt_pressed`. Hint is never filled.
  - **Primary (Next garden, only once a garden is solved):** `accent` fill, `accent_ink` text, 12 px radius, 2 px shadow in black at 12%. Hover and pressed `accent_hover`; focus 3 px `accent` ring with transparent fill; disabled falls back to the quiet style.
  - **Quiet text (Previous, Next before the solve, Garden map, Today's board in one row that wraps; Copy this challenge in a second quiet row below it):** no fill, no border, `ink_muted` text (5.08:1 on `surface_alt`, higher on `bg`). Hover `surface_alt`; pressed `surface_alt_pressed`. Still 54 px tall. The navigation row wraps rather than squeezing its labels.
- **Reduce motion toggle:** a `CheckButton` labelled "Reduce motion", 48 px minimum height,
  `ink` text, placed under the controls.
- **Status banner:** `ink` text on `bg`, 16 px, one line of current feedback. Errors use the
  words "does not"/"overlaps" so the cue reads without colour. A candidate rectangle that covers no number yet ("That area has no number yet. Stretch it to cover one.") is a neutral hint in `ink`, with no shake; only a real break (two numbers, a wrong area, an overlap or a misfit) is `error` red and shakes the cell.
- **Header:** the garden heading and "?" (54 px). Nothing else sits above the board. The chapter, the badges and the next goal are on the garden map.
- **Lines under the board:** the progress count, then the status line. The status line is empty unless it has a message (a selection, an error, a hint or a solve); it does not restate the rules. There is no footer note.

## 6. States

| State | Visual | Text cue |
| --- | --- | --- |
| Idle | white cell, grid stroke | none |
| Selected (first corner) | `accent` fill, white digit, 3 px border, and a dot after the number (or alone on an empty cell) | "First corner selected…"; accessibility name "selected first corner" |
| Related / peer | no peer highlight in v0.2 (intentionally not added) | — |
| Conflict (invalid bed) | cell shakes; status text names the rule | "That area overlaps…", "That rectangle covers 6 squares, but its number is 4.", etc. A candidate with no number yet shows neutral ink text, "That area has no number yet. Stretch it to cover one.", and does not shake |
| Covered bed | one merged `hedge` block with a 3 px `hedge_edge` outline around the whole rectangle (inner edges open); every bed has the same green, so the outline is what separates two neighbouring beds | progress line "N of M squares filled"; accessibility name "covered" |
| Completed bed | sweep glow across the bed's cells | "A good rectangle…" |
| Solved garden | sweep across all cells, celebration burst, status line | "Beautifully done. Every square is covered." |

## 7. Motion system

Shared timings come from `scripts/motion.gd`. Only visual offsets and modulate are animated; the
game state updates before any motion starts.

| Name | Trigger | Duration ms | Easing | Property |
| --- | --- | --- | --- | --- |
| press | select a corner | 90 | back-out | `offset_transform_scale` 0.92 → 1 |
| pop | undo removes a bed (its cells) | 180 | back-out | `offset_transform_scale` overshoot → 1 |
| shake | invalid rectangle | 260 | sine in-out | `offset_transform_position` x, damped |
| settle | a new bed on the journey | 450 | linear | `glow` tint over the bed fades out |
| sweep | accepted bed (cells in reading order, 35 ms stagger; now under the planted bed) | 260 | sine/back-out | scale 1.08 → 1; `self_modulate` → `glow` → white |
| intro | level load and restart (16 ms stagger, capped at 420) | 220 | back/cubic out | scale, position, alpha |
| slide | next/previous garden | 280 | cubic out | board `offset_transform_position` x ±48, alpha |
| celebrate | garden solved | ≤ 1100 | cubic out | ≤ 22 soft tiles, freed after |

**Game-specific signature:** the sweep. The accepted bed's cells rise and glow in reading order,
so the player sees exactly which rectangle the rules took. The solved garden repeats it across the
full board, then the restrained celebration plays.

## 8. Reduced motion

When "Reduce motion" is on (persisted in `user://settings.json` as `{"reduced_motion": bool}`):
every call in `motion.gd` applies its final state synchronously; intro, slide and sweep are
instant; the celebration is omitted entirely; no flashing or tint pulses are used. The setting
is read on launch and applied the moment the toggle changes.

**Display options.** "Larger text" (every text size × 1.25) and "High contrast" (white or
near-black text, whichever is stronger) come from `scripts/display.gd` and are saved in
`user://display.json`. They sit beside Reduce motion, Sound and Vibration, and both default off.
Neither changes the motion rules above.

## 9. Haptics and accessibility

- **Haptics:** light patterns for tap, place, mistakes and solve, each switchable with Vibration; see § Sound and haptics.
- **Sound:** shipped as soft wooden clips with a Sound switch; see § Sound and haptics.
- **Accessibility checklist:**
  - touch targets ≥ 48 px; two-tap corners instead of drag precision;
  - every cell has an accessibility name: row, column, clue, covered/uncovered;
  - status and errors are text, not colour only;
  - reduced motion toggle visible and persistent;
  - text stays legible at 414×896 and with larger system fonts (buttons wrap rather than clip);
  - real VoiceOver and TalkBack testing and a target-age (40+) playtest remain **unverified**.

## 10. Icon and screenshots

- **Icon:** deep-green garden boundary with three pastel beds and one dark-green number in each.
  The in-game palette uses the same family: greens, warm yellow and cream on ivory. Keep the icon
  unchanged (it is not edited by this pass).
- **Screenshots (future, real device):** an untouched 4×4 garden; first correct bed; a 6×6
  intermediate board; a completed garden; the controls on a narrow phone.

## 11. QA checklist

1. Every shipped garden solves with the reference solution; `test_rules.gd` and `test_scene.gd` pass.
2. Reduced motion on: placing, undoing and changing garden create no tweens (`Motion.running == 0`).
3. Reduced motion off: a placed bed returns to rest within 0.6 s; no cell is left scaled or shifted.
4. Button focus ring is visible with a gamepad or keyboard; no hover-only state.
5. The 414×896 layout has no clipped text and no horizontal scroll; the 7×7 board fits.
6. Contrast of every text token pair stays ≥ 4.5:1 after any colour change.
7. Motion never exceeds three flashes per second and never animates layout-bound properties.
8. Each palette token above is the only colour source; no inline colours are added outside tokens.

## Promise

Adults 40+ get a quiet logic puzzle in which every number earns its own rectangular bed: the
rules are fair, there is no clock, and the board always says why a move is not allowed.
Primary band to test: 50–64, unverified.

## Core loop

```
read garden (size, numbers, beds already placed)
  -> decide which number to close next (Hint shows where to look)
  -> act: drag from corner to corner, or tap two opposite corners
  -> feedback: accepted -> bed sweeps, "A good rectangle..."
               rejected -> cells shake, status names the rule (overlap, no number, wrong area)
  -> solve: every number has its bed -> celebration, "Beautifully done", badge line
  -> next: Next garden (journey) or Today's board
```

Undo and Restart work at any point. Undo returns the exact previous state: the board, a pending
first corner, and the unlocked-garden count (up to 64 steps per garden). Restart clears the
undo history. A rejected second tap changes nothing.

## Level plan

Source: `scripts/level_factory.gd`, 100 gardens with 100 distinct names (9 to 15 characters), sides
4 to 7, written by `tools/levelgen/shikaku-garden.py --write`. No two gardens are the same under
rotation or reflection (`tests/test_level_symmetry.gd`). Each garden's ideas are computed from its
size and clues by `ideas_in()` in `scripts/level_plan.gd` (mirrored by `tags_of()` in the generator)
and checked by `tests/test_level_plan.gd`.

- **Core (garden 1).** Each rectangle holds one number, and its area equals that number. Garden 1 is
  4x4 with numbers 2 and 6 only, and uses no other idea.
- **Idea schedule.** A garden uses only the ideas introduced so far; each new idea is introduced
  once, then reused on the next boards, then mixed with earlier ideas.

| Garden | Idea introduced | What the player meets |
| --- | --- | --- |
| 1 | core | 4x4 with numbers 2 and 6 |
| 2 | strip | a number of 3, 5 or 7: only a straight strip covers it |
| 10 | 5x5 | the first 5x5 garden |
| 19 | 6x6 | the first 6x6 garden |
| 28 | square | a square number: 4, 9, 16, 25, 36 or 49 |
| 37 | large | a number of 8 or more |
| 46 | 7x7 | the first 7x7 garden |
| 55 | corner | a number on a corner square |
| 66 | only one | a number with exactly one rectangle it can take |
| 77 | elimination | a rectangle forced once other numbers' rectangles are ruled out |
| 88 | many | ten or more numbers on one garden |

  The gaps between introductions are 8, 9, 9, 9, 9, 9, 9, 11, 11 and 11 gardens; the last idea
  arrives at garden 88 (at or after N - 12 = 88). The strip idea comes before 5x5 because every
  5x5 and 7x7 garden needs an odd area, which is a strip, square or large number. The size ideas
  come early so that most gardens are 6x6 or 7x7 (the runway below).
- **Breathers.** Gardens 8, 17, 27, 36, 44, 54, 63, 72, 81, 90 and 99 (one in each window 9k-1 to
  9k+1; a breather is never the last garden of its band, so 18 and 45 are not used). Each is below the mean of the up to four same-band gardens before it and below the next
  garden. Difficulty score: the number of rectangle placements a full exact-cover search tries,
  choosing the open number with the fewest legal rectangles, ties to the lower number (`difficulty()`
  in `tools/levelgen/shikaku-garden.py`, counted again in `tests/test_breathers.gd`). Breathers score
  5 to 9; the mean of the four same-band gardens before them runs from 6.25 to 15.5.
- **Band order.** Sizes ascend: 4x4 gardens 1 to 9, 5x5 gardens 10 to 18, 6x6 gardens 19 to 45,
  7x7 gardens 46 to 100. A breather is never the last garden of its band.
- **Gap to fix in content, not in play.** If the 40+ playtest finds the 17 to 30 band too steep, check
  the breathers at gardens 17 and 27 first, then add a breather with fewer numbers rather than changing
  these levels.

## Content runway

Estimates are **unmeasured**; they are a planning guess per board size: 4x4 about 3 min, 5x5 about
3 min, 6x6 about 5 min, 7x7 about 8 min.

- 9 x 3 + 9 x 3 + 27 x 5 + 55 x 8 = 629 min, about **10.5 hours** for 100 gardens. This meets
  the target of about 600 min.
  Solving and playtesting will show whether the estimates hold.

## Garden map, hint reasons and rule messages (2026-12-06)

- **Garden map** (`scripts/garden_map.gd`, overlay in `main.gd`). A "Garden map" button in the navigation row opens a chapter page of ten tiles: Solved, Here, Open or Locked (a word on every tile, never colour alone). Tapping an unlocked tile jumps there; tapping the garden already on the board only closes the map; Close and chapter browsing never change the save. Disabled on today's board. Solved tiles carry a miniature of that garden's finished beds (`scripts/garden_thumb.gd`); open, current and locked tiles show no solution.
- **Hint reasons** (`scripts/hints.gd`). Each reveal hint carries `reason`: `forced` (placed beds leave one place), `only_one` (one rectangle ever fits), `strip` (area 3, 5 or 7 is a straight strip) or `fewest`. The nudge names the number and the reason, never the corners. `tests/test_hint_reasons.gd` plays all 100 gardens by hints alone: 795 steps = 586 forced, 66 only_one, 30 strip, 113 fewest.
- **Rule messages** (`scripts/rectangle_rules.gd`). Rejections say the exact mismatch: no number, N numbers, or "covers N squares, but its number is M".

## Hints, daily board and badges

- **Hint** (`scripts/hints.gd`, `scripts/hint_log.gd`). Two presses per step. The first press nudges
  without changing the board: a wrong bed is pointed out, otherwise the number with the fewest beds
  that can still fit is named and its area highlighted. The second press reveals that one bed through
  the same placement path as a tap, so Undo takes it back. Hints are free and unlimited. Reveals are
  counted per garden and shown as "Solved with N hints." Nothing is scored or penalised.
- **Today's board.** `Daily.index_for(today, COUNT)` (100) picks one garden for everyone on that date. Pressing
  **Today's board** saves the journey in `journey_state` and plays a copy of the state. Nothing is
  written to the journey while the daily board is open, and placing rectangles does not unlock
  gardens. **Back to my boards** returns to the journey garden. A daily solve calls
  `Daily.record_solve`, which feeds the streak (one missed day is forgiven). The label shows
  `Daily.status_text`. Hints on the daily board use the key `daily-YYYY-MM-DD`.
- **Badges.** Each journey solve calls `Milestones.record` with the garden index. Badges come at 10,
  25 and 50 solved gardens and at all 100 ("Every Board"). The line under the garden map joins
  `badges_text` and `next_text` with "  •  ", and refreshes on every solve and garden change. A new
  badge adds one line to the solve message.

## Events

Store reports provide platform totals; shared first-party telemetry provides monthly active install counts. The game sends no detailed gameplay events and makes no gameplay network calls
(the web share link is text, not a request).

| Event | Where in code | Notes |
| --- | --- | --- |
| First launch | `main.gd` `_ready()` with no `user://shikaku_garden_v1.json` | Fresh save created on first change |
| Level start | `main.gd` `_load_puzzle()` (called from `_ready`, `_next`, `_previous`, `_enter_daily`, `_leave_daily`) | Journey or daily board |
| Level solve | `main.gd` `_place()`, then `_on_solved()` when the board first becomes complete | Journey: `Milestones.record`; daily: `Daily.record_solve` |
| Level quit | No handler. `_save()` runs after every change, so progress survives an exit | Not measured in-app |
| Hint | `main.gd` `_hint()` via `HintLog.step` returning "nudge" or "reveal" | Reveals counted per garden |
| Daily play | `main.gd` `_enter_daily()` (Today's board press) | Solve recorded in `_on_solved()` |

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

## Content pipeline (L8)

`python3 tools/levelgen/shikaku-garden.py --fresh 777 --count 20` makes 20 new boards from seed 777 with the
generator's own pools and checks (exactly one solution by exhaustive search, no single-square rectangles,
no symmetry duplicates). Boards equal to a shipped board are rejected, nothing is
written under `games/`, and `--out PATH` writes JSON only to a path the caller gives. The fresh boards take
names from the 17 spare entries of `NAME_POOL`; boards past those carry no name. The last line of the run is
`FRESH shikaku-garden seed=777 made=20 verified=20 shipped_duplicates=0 seconds=96.6`; the exit code is 0 only
when made == verified == count. The default run (no `--fresh`) still writes the same `level_factory.gd`.

## Big gardens (2026-12-25)

**Why:** Apple rejected 1.0.0 under guideline 4.2 (not enough content and features). The desk audit of 2026-12-01 found that players of the leading apps complain, after ads, about repeated levels and boards with no logical path.

- **Signature moment:** a finished rectangle becomes a planted bed with sprouts. When the last one is laid, the whole garden flowers in a wave from the top left (1.1 s; at once with Reduce motion).
- **Signature interaction:** the badge beside the drag counts the squares ("3 × 2 = 6") and gains a tick when the rectangle fits, so nobody has to count squares.
- **Unconventional choice:** the levels are named for the reasoning they need, not for size or time, and a hint states that reasoning first. The board accepts any legal rectangle, right or wrong, so trying until something sticks does not solve it.
- **Fit:** never more than nine columns, so squares stay at least 44 px at the 414 px design width. Larger gardens grow taller, not smaller.
- **Colours:** the bed fills of the garden map, each with one flower colour. Numbers always sit on a pale stone, so they never depend on the bed colour. Flowers are decoration and carry no meaning.
- **Text while playing:** 14 words at most, not counting the status line; rules, key and "Why the last hint works" are behind "?".

## One way to play (2026-12-26)

**Why:** the journey is the first thing a player (and Apple's reviewer) sees, and it was the oldest screen: four blocks of text pushed a 7×7 board off a small phone, there was no "?", and it had none of the play of Big gardens.

- **Board first.** Heading, "?", board, progress, status, tools. All of it fits 375×667 without scrolling, on the first and the last garden (`tests/test_help_sheet.gd`). The first view has 22 words, 56 before (labels, without buttons and the status line; budget 24). Three lines are kept for the status, so a message never moves the tools.
- **"?"** opens the sheet of Big gardens, without the line on its three levels, and with "Why the last hint works" for the journey's own hints. Until the first move on garden 1 the status line says how to draw.
- **The same hand.** `scripts/garden_touch.gd` lies over the squares: drag with the counting badge, a tap lifts a bed, a bed laid over others replaces them (one Undo step), two taps on corners still work, and a rejected rectangle changes nothing. The buttons underneath stay for the keyboard and for screen readers; the layer has no name and draws the focus ring for them. This replaces the plain hedge blocks described in sections 5 and 6, which stay underneath.
- **Beds** are planted with sprouts and flower when the garden is finished (1.1 s from the top left; at once with Reduce motion). A new bed glows for 0.45 s. Two beds that touch never share a colour (`bed_paints`).
- **Hints** stay on the board: the number is circled, or the squares of a wrong bed are marked, until the next move.
- **Garden map.** "Solved" comes from the list of finished gardens as well as from the unlock count, so garden 100 keeps it. The tile's words sit below its picture; before, they lay over the chapter buttons and hid the picture, and a tap on the picture did nothing.
- **Pages follow a finger that starts on a button** (`scripts/touch_scroll.gd`).

## Languages (2026-12-25)

- **47 languages:** English and 46 machine drafts, every one marked **native review pending**. They cover the App Store's listing languages. The player's choice (button "Language", above the switches) applies at once and keeps the open board, its Undo steps and a waiting corner; "Device language" is the default.
- **The garden never turns round.** Arabic, Hebrew and Urdu pages run right to left, but column 1 of every board stays on the left, because hints and screen readers name rows and columns.
- **No word breaks in the middle.** A button is never narrower than its longest word; rows wrap, and the garden map drops from four columns to three or two. This also fixed "Previous" in English with Larger text.
- **Garden names** ("Hedge corner") stay English word pictures and are left out of the heading in other languages. Chapter names are translated.
- **Fonts:** the device's own sans-serif, with explicit fallbacks. Chinese comes from bundled Noto Sans SC/TC subsets (SIL OFL). If a script cannot be drawn, the game shows English, not boxes.

## Review request (2026-12-25)

The store's own prompt, by the rules in `scripts/foundry/review_gate.gd`: gardens finished on three different days, once per release (`RELEASE` in `main.gd`, raise it with every store build), and 120 days apart. Every finished garden counts, on the journey, today's board or a big garden, from one budget. It is asked at a pause only: four quiet seconds after a finish, opening the garden map from a finished garden, or coming back from a finished big garden. Any tap or key ends the four seconds. Never at launch and never over a board in play on the same screen. The prompt itself has not been seen on a phone.
