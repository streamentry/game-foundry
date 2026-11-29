# Shikaku Garden — design system (v0.2, motion and accessibility pass)

## 1. Positioning and emotional promise

A quiet spatial puzzle where each number is given its own rectangular bed in a walled garden.
The promise: the rules are fair, the board is calm, and every accepted bed visibly settles into
place. No timer, no streaks, no health or cognitive-benefit claims, and no "senior" styling.

**Three adjectives:** botanical · methodical · comfortable.
**Signature interaction:** two taps on opposite corners lay a bed. When a bed is accepted, its
cells lift and glow in reading order, like light crossing freshly turned soil.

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
| `grid_stroke` | `#BDCFC1` | 1 px boundary of unfilled cells |
| `glow` | `#FFF1B8` | Sweep tint on an accepted bed (self-modulate, transient) |
| `bed_1..8` | `#D1E6CA`, `#F0D4AC`, `#D2E3ED`, `#ECD4D8`, `#DCCBEA`, `#F0E6B5`, `#C6E7DF`, `#E2DBCF` | Region fills, cycled by placement index |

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
| ink on every bed fill | 7.68–9.30:1 | pass |

State is never color-only: a selected corner is white text on green with a 3 px border; an
accepted bed is announced in text; an invalid move is announced in text beside the board; a
completed garden is a sentence plus the progress line.

## 3. Typography scale (px, system face)

| Role | Size | Weight | Use |
| --- | --- | --- | --- |
| Kicker | 12 | regular, `accent` | "SHIKAKU GARDEN / A QUIET LOGIC PUZZLE" |
| Title | 27 | bold (system) | "Make room for every number." |
| Heading | 16 | regular | Garden name, size |
| Body | 15 | regular | Instructions, status message |
| Button | 16 | medium | All buttons, min height 54 |
| Caption | 13 | regular, `ink_muted` | Footer note |
| Cell digit | 21 (4×4, 5×5) / 19 (6×6, 7×7) | bold | Clue numbers |

## 4. Spacing and layout

- Base unit 4 px. Horizontal margin 18 px, top/bottom 22 px. Vertical rhythm 12 px.
- Grid gap 4 px. Button gap 8 px. Controls stacked full-width below the board.
- Cell size: 70 px (4×4), 61 px (5×5), 52 px (6×6), 50 px (7×7). All ≥ the 48 px minimum touch target. A 7×7 board with 4 px gaps is 374 px wide, which fits a 414 px screen inside the 18 px margins.
- Layout target 414×896 (portrait phone). The board is centred; a vertical scroll absorbs
  compact heights. No horizontal scroll.
- Safe margins: content keeps 18 px from the screen edge.

## 5. Components

- **Board cell:** 7 px corner radius. Unfilled: `surface` fill, 1 px `grid_stroke`. Filled:
  bed colour, 1 px `grid_stroke`. Selected: `accent` fill, `accent_ink` text, 3 px `accent`
  border. Focus: 3 px `focus` ring, inset.
- **Clue cell:** same as board cell; the number is the only text, bold, ink.
- **Primary button (Next garden, Copy this challenge):** `accent` fill, 12 px radius, 2 px
  shadow in `shadow_color` black at 12%. Normal `accent`; hover and pressed `accent_hover`;
  focus 3 px `accent` ring with transparent fill; disabled `surface_alt` fill with `ink_muted`
  text, no shadow.
- **Secondary button (Undo, Restart, Previous):** `surface_alt` fill, 12 px radius, 2 px
  shadow. Normal `surface_alt`; hover `surface_alt_hover`; pressed `surface_alt_pressed`;
  focus 3 px `accent` ring; disabled `surface_alt` at 55% alpha with `ink_muted` text.
- **Reduce motion toggle:** a `CheckButton` labelled "Reduce motion", 48 px minimum height,
  `ink` text, placed under the controls.
- **Status banner:** `ink` text on `bg`, 16 px, one line of current feedback. Errors use the
  words "does not"/"overlaps" so the cue reads without colour.

## 6. States

| State | Visual | Text cue |
| --- | --- | --- |
| Idle | white cell, grid stroke | none |
| Selected (first corner) | `accent` fill, white digit, 3 px border, and a dot after the number (or alone on an empty cell) | "First corner selected…"; accessibility name "selected first corner" |
| Related / peer | no peer highlight in v0.2 (intentionally not added) | — |
| Conflict (invalid bed) | cell shakes; status text names the rule | "That area overlaps…", "Every rectangle needs exactly one number.", etc. |
| Covered bed | bed colour fill, 3 px ink outline on the bed's outer edges (inner edges open), so two neighbouring beds with the same colour still read as two shapes | progress line "N of M squares filled"; accessibility name "covered" |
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
| sweep | accepted bed (cells in reading order, 35 ms stagger) | 260 | sine/back-out | scale 1.08 → 1; `self_modulate` → `glow` → white |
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

## 9. Haptics and accessibility

- **Haptics:** light patterns for tap, place, mistakes and solve, each switchable with Vibration; see § Sound and haptics.
- **Sound:** none shipped.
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
  -> act: tap corner A, then the opposite corner B
  -> feedback: accepted -> bed sweeps, "A good rectangle..."
               rejected -> cells shake, status names the rule (overlap, no number, wrong area)
  -> solve: every number has its bed -> celebration, "Beautifully done", badge line
  -> next: Next garden (journey) or Today's board
```

Undo and Restart work at any point. Undo returns the exact previous state: the board, a pending
first corner, and the unlocked-garden count (up to 64 steps per garden). Restart clears the
undo history. A rejected second tap changes nothing.

## Level plan

Source: `scripts/level_factory.gd`, 60 gardens, 60 distinct names (9–15 characters each), sides
4 to 7. No two gardens are the same under rotation or reflection (`tests/test_level_symmetry.gd`).

| Gardens | Board | Numbers | Largest number | Role |
| --- | --- | --- | --- | --- |
| 1–2 | 4×4 | 4–5 | 4–6 | Learn the two-corner tap |
| 3–14 | 5×5 | 5–7 | 6–12 | First ramp; breather at garden 9 |
| 15–30 | 6×6 | 6–9 | 8–15 | Middle to hard; breathers at 18 and 27 |
| 31–60 | 7×7 | 8–12 | 6–14 | Final band; breathers at 36, 45 and 54 |

- **Rules.** There is one rule set and no separate mechanic is introduced alone and then combined.
  Every garden uses the same rules; the progression is board size, the number of numbers, and the
  size of the largest number. Numbers of 12 and up first appear at garden 9, and 15 at garden 19.
- **Order.** Board sizes ascend in bands: 4×4 (gardens 1–2), 5×5 (3–14), 6×6 (15–30), 7×7 (31–60).
  Before this order the 6×6 gardens 7–8 came before the 5×5 block 9–16; they now come after it.
  The 60 boards are the same; only their positions changed (names and contents travel with them).
- **Breathers.** Gardens 9, 18, 27, 36, 45 and 54 are breathers, one in every size band window
  8–10, 17–19, 26–28, 35–37, 44–46 and 53–55. A breather is the easiest board in its size band by
  solver effort, so it is below the mean of the up to four same-band gardens before it and below the
  next garden. Garden 18 compares with three gardens (the 6×6 band has three before it in its window),
  and the other breathers compare with four. Difficulty score: the number of rectangle placements a
  full exact-cover search tries, choosing the open number with the fewest legal rectangles, ties to
  the lower number (`difficulty()` in `tools/levelgen/shikaku-garden.py`, counted again in
  `tests/test_breathers.gd`). Scores run from 4 to 28 across the 60 gardens. Breathers (score, then the
  mean of the same-band gardens before it, then the next garden's score): garden 9 (5, 5.25, 6),
  18 (6, 7.00, 8), 27 (7, 9.25, 10), 36 (8, 9.50, 10), 45 (9, 11.25, 12), 54 (9, 14.00, 15).
- **Gap to fix in content, not in play.** If the 40+ playtest finds the 17–30 band too steep, check
  the breathers at garden 18 and 27 first. Add a breather with fewer numbers rather than changing these
  levels.

## Content runway

Estimates are **unmeasured**; they are a planning guess per board size: 4×4 about 3 min, 5×5 about
3 min, 6×6 about 5 min, 7×7 about 8 min.

- 2 × 3 + 12 × 3 + 16 × 5 + 30 × 8 = 362 min, about **6.0 hours** for 60 gardens.
- The checklist target is 10 hours at 15 min per day. At the current average of about 6 min per
  garden, 10 hours needs about 100 gardens, so **the runway falls short by about 4 hours (40 more
  gardens)**. Solving and playtesting will show whether the estimates hold.

## Hints, daily board and badges

- **Hint** (`scripts/hints.gd`, `scripts/hint_log.gd`). Two presses per step. The first press nudges
  without changing the board: a wrong bed is pointed out, otherwise the number with the fewest beds
  that can still fit is named and its area highlighted. The second press reveals that one bed through
  the same placement path as a tap, so Undo takes it back. Hints are free and unlimited. Reveals are
  counted per garden and shown as "Solved with N hints." Nothing is scored or penalised.
- **Today's board.** `Daily.index_for(today, 60)` picks one garden for everyone on that date. Pressing
  **Today's board** saves the journey in `journey_state` and plays a copy of the state. Nothing is
  written to the journey while the daily board is open, and placing rectangles does not unlock
  gardens. **Back to my boards** returns to the journey garden. A daily solve calls
  `Daily.record_solve`, which feeds the streak (one missed day is forgiven). The label shows
  `Daily.status_text`. Hints on the daily board use the key `daily-YYYY-MM-DD`.
- **Badges.** Each journey solve calls `Milestones.record` with the garden index. Badges come at 10,
  25 and 50 solved gardens and at all 60 ("Every Board"). The line under the heading joins
  `badges_text` and `next_text` with "  •  ", and refreshes on every solve and garden change. A new
  badge adds one line to the solve message.

## Events

Measured by store reports only. The game sends no analytics events and makes no network calls
(the web share link is text, not a request). Store measurement uses App Store Connect and Play
Console reports.

| Event | Where in code | Notes |
| --- | --- | --- |
| First launch | `main.gd` `_ready()` with no `user://shikaku_garden_v1.json` | Fresh save created on first change |
| Level start | `main.gd` `_load_puzzle()` (called from `_ready`, `_next`, `_previous`, `_enter_daily`, `_leave_daily`) | Journey or daily board |
| Level solve | `main.gd` `_place()`, then `_on_solved()` when the board first becomes complete | Journey: `Milestones.record`; daily: `Daily.record_solve` |
| Level quit | No handler. `_save()` runs after every change, so progress survives an exit | Not measured in-app |
| Hint | `main.gd` `_hint()` via `HintLog.step` returning "nudge" or "reveal" | Reveals counted per garden |
| Daily play | `main.gd` `_enter_daily()` (Today's board press) | Solve recorded in `_on_solved()` |

## Sound and haptics

- **Voice:** wooden marimba in A major, original sounds synthesized by `tools/store_catalog/sfx.py` (no samples). Mid-range only (about 250 Hz to 4.5 kHz), soft attack, quiet peaks; the solve is the loudest moment, the tap the quietest.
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

