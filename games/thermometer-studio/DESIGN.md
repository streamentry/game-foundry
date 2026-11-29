# Thermometer Studio — design system (v0.2, icon-matched)

## 1. Positioning and emotional promise

Thermometer Studio is a quiet lab bench for balancing liquid. Each glass tube fills from its round bulb toward its tip, and the row and column totals tell you how much liquid the whole rack holds. The promise: calm, exact reasoning with a warm, tactile result. No timer, no streak, no health or brain-training claim.

**Three adjectives:** laboratory · warm · exact.

**Signature interaction:** the mercury rises inside the glass. A tap starts a 160 ms column of pink liquid from the bulb, so the player sees the fill grow along a continuous tube instead of reading a label.

## 2. Color tokens

The palette is taken from the icon: deep red field, cream glass, rose-pink liquid.

| Token | Hex | Use |
| --- | --- | --- |
| `bg` | `#6B1D2B` | Screen background (deep red, the icon's field family) |
| `surface` | `#FBF4E4` | Glass tube body, status card, secondary buttons (cream, icon thermometers) |
| `surface_alt` | `#F2E3C8` | Empty tube interior, secondary-button pressed state |
| `ink` | `#3A0E18` | Text on cream and on pink; tube outline |
| `ink_muted` | `#6B3F4A` | Secondary help text on cream only |
| `accent` | `#F08CA0` | Mercury (liquid) fill, primary button (rose pink from the icon) |
| `accent_ink` | `#3A0E18` | Text on primary button |
| `success` | `#2E6B4F` | Solved heading on the cream status card |
| `error` | `#9B1C2C` | Conflict message on the cream status card |
| `focus` | `#FFD27A` | Keyboard focus ring (gold, reads on both red and cream) |
| `text_on_bg` | `#FBF4E4` | Headings and counters on the red field |

**Contrast (WCAG 2.x, computed):**

- `ink` on `surface`: **15.26:1** (pass)
- `ink_muted` on `surface`: **7.87:1** (pass)
- `accent_ink` on `accent`: **7.14:1** (pass)
- `error` on `surface`: **7.38:1** (pass)
- `success` on `surface`: **5.75:1** (pass)
- `text_on_bg` on `bg`: **10.44:1** (pass)
- `focus` on `bg`: **8.04:1** (non-text, passes 3:1)

Mercury `accent` on cream `surface` is only 2.14:1, so the glass outline (`ink`, 2 px) carries the boundary and the fill height is the shape cue. Every state is also stated in text: "filled" or "empty" in the cell's accessibility label, "3/3 OK" on matched counters, and the status sentence. Color is never the only signal.

## 3. Typography scale

System font, two weights only (regular and bold where the platform offers them).

| Role | Size (px) | Weight | Notes |
| --- | --- | --- | --- |
| Kicker (eyebrow) | 12 | bold | Uppercase, `accent` on `bg` is not used; cream on red |
| Title | 29 | bold | "Fill from the bulb." |
| Heading (experiment line) | 16 | bold | "EXPERIMENT 1 OF 60 · Copper Glass" |
| Body / rule text | 15 | regular | Intro sentence, status |
| Button label | 16 | bold | Minimum 54 px tall |
| Counter (row/col totals) | 14 | bold | Fits 65 × 65 cell, "3/3 OK" |
| Caption / help | 13–14 | regular | Control hints, muted on cream |

No text inside the tube shapes. The thermometer is drawn, not spelled.

## 4. Spacing and layout

- **Base unit:** 4 px.
- **Screen margins:** 17 px horizontal, 22 px top and bottom; the column scrolls vertically rather than shrinking type.
- **Vertical rhythm:** 11 px between blocks.
- **Board:** 5 × 5 grid of 65 px cells (4 × 4 puzzle plus clue row and column), 4 px gutters. Board width 341 px, centred; fits 414 px width with margins.
- **Touch targets:** cells 65 × 65 px; buttons 54 px tall; all ≥ 48 px.
- **Safe margins:** content respects device insets on the 414 × 896 reference; no critical control sits in a corner.

## 5. Components

**Board cell (hit area).** Transparent `Button`, 65 × 65 px. Normal, hover and pressed styles are all transparent so the drawn tube shows through. Focus: 3 px rounded `focus` ring, radius 10. Accessibility name: "Row, col, tube, bulb or tip, filled or empty".

**Thermometer tube (drawn).** One `Control` per tube spanning its two cells. Drawn as a continuous shape: round bulb (radius 26 px) at the first cell's centre, glass body (half-width 14 px) running to the tip cell's far edge, `ink` outline 2 px, `surface` body in both empty and filled states. Filled liquid is a pink capsule from the bulb to the fill height, with a small highlight dot on the bulb, matching the icon.

**Count label.** Cream text on `bg`, 65 × 65 px, centred. Matched totals read "3/3 OK" in `focus` gold; unmatched read "2/3".

**Primary button ("Next studio").** Fill `accent`, text `accent_ink`, radius 12.
- normal `#F08CA0` · hover `#F7A6B6` · pressed `#E07A90` · focus gold 3 px ring · disabled fill `accent` at 40 % over `bg`, text `ink` at 60 %.

**Secondary button (Undo, Restart, Previous, Copy).** Fill `surface`, text `ink`, radius 12.
- normal `#FBF4E4` · hover `#FFF9EE` · pressed `#F2E3C8` · focus gold 3 px ring · disabled `surface` at 45 %.

**Panels.** One cream status card holds the feedback sentence and progress line (radius 14, shadow size 4 px, `ink` text). The rest of the screen is flat `bg`.

**Status banner.** Cream card, 16 px text. Conflict messages begin "Too much liquid in…" in `error`; solved begins "All thermometers…" in `success`.

## 6. States

| State | Visual | Text equivalent |
| --- | --- | --- |
| Idle | Glass empty (cream body, no liquid) | Cell label "empty" |
| Selected / focused | Gold 3 px ring on the cell | Focus order |
| Filled | Pink liquid rises to segment | Cell label "filled" |
| Related / peer highlight | Not shipped | — |
| Conflict | Tapped tube shakes; status shows "Too much liquid in row N" | Status card |
| Completed group | Matching counter becomes "3/3 OK" and glows once | Counter text |
| Solved | Whole rack sweeps once, a short burst of pieces, status "All thermometers…" | Status card, heading |

## 7. Motion system

Shared module timings (`scripts/motion.gd`, unchanged): press 90 ms, pop 180 ms, shake 260 ms, sweep 35 ms stagger over 260 ms, intro 16 ms stagger over 220 ms, slide 280 ms, celebrate ≤ 1100 ms.

| Name | Trigger | Duration (ms) | Easing | Property |
| --- | --- | --- | --- | --- |
| Press | Tap a cell (on its tube) | 90 | back, ease-out | `offset_transform_scale` 0.92 → 1 |
| Pop | Value placed or removed | 180 | back, ease-out | `offset_transform_scale` squash/stretch → 1 |
| **Mercury rise (signature)** | Fill level changes | 160 | cubic, ease-out | liquid top, tween of fill amount in the tube's own draw |
| Shake | Tap produces "Too much liquid" | 260 | sine, ease-in-out | `offset_transform_position` x, damped |
| Stagger in | Level load or restart | 16 per tube, 220 each | back / cubic | scale, position, alpha |
| Sweep | A row or column newly matches, or solved | 35 stagger, 260 | sine / back | scale and `self_modulate` on the group's counter |
| Slide | Next / previous level | 280 | cubic, ease-out | board position and alpha |
| Celebrate | Solved | ≤ 1100 | cubic, ease-out | 22 small soft pieces, freed afterwards |

Game state always updates immediately; motion only follows. Input is never locked by an animation.

## 8. Reduced motion

Reduced motion is a visible toggle, "Reduce motion", in the controls area, saved to `user://settings.json`.
- Every motion call becomes instant: the final state is applied at once.
- Mercury snaps to its new level with no rise.
- Celebration pieces are not created; the solved state is conveyed by text and the status card.
- No flashing at any setting. Nothing blinks or strobes; the photosensitivity guidance (WCAG 2.3.1) is met by design.

## 9. Haptics, accessibility, icon and screenshots

**Haptics:** none shipped and none planned for v0.2. Any future haptic must be optional and short.

**Accessibility checklist**
- [ ] Every cell has a label with row, column, tube, bulb or tip, and filled or empty.
- [ ] No color-only state: each state has text or shape (fill height, "OK", status sentence).
- [ ] Contrast ratios above are verified for every text pair in the table.
- [ ] Targets ≥ 48 px; the board is reachable by keyboard and gamepad focus.
- [ ] Reduce motion toggle is visible and persists.
- [ ] Layout survives 200 % text scale by scrolling, not clipping (verify on device).

**Icon guidance (already shipped):** three cream glass thermometers, rose-pink bulbs and liquid, deep red gradient field. Keep the same proportions for any store art. Use no copied competitor art, no text on the icon.

**Screenshot guidance:** the 4 × 4 rack with partial fill, a matched counter ("3/3 OK"), a conflict message with the shaking tube, and the solved rack. Capture at 1242 × 2688 and 1290 × 2796.

## 10. QA checklist

1. Board, labels and status fit 414 × 896 with no clipped text.
2. Each tap fills or empties the intended segment; undo and restart restore state.
3. Mercury rises in about 160 ms and ends exactly at its fill level.
4. Reduce motion on: no tween runs, final state is correct immediately (test `tests/test_motion.gd`).
5. Keyboard focus ring is visible on every cell and button in turn.
6. Contrast of status text and counters checked on a real phone in daylight.
7. Solving completes the puzzle state before any celebration starts.

## Sound and haptics

- **Voice:** glass bell in G major, original sounds synthesized by `tools/store_catalog/sfx.py` (no samples). Mid-range only (about 250 Hz to 4.5 kHz), soft attack, quiet peaks; the solve is the loudest moment, the tap the quietest.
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

Calm, exact lab puzzles for adults 40+: fill each glass from its bulb so every row and column total matches, with one fair answer on each of 60 boards (adults 40+; primary band to test: 50–64, unverified).

## Core loop

```
read board  ->  decide  ->  act  ->  feedback  ->  solve  ->  next board
(row and      (which        (tap bulb: fill      (liquid rises,  (status "All
 column        bulb or       first segment;       "2/3" becomes   thermometers...",
 totals,       tip to        tap tip: fill        "3/3 OK",       badge line,
 bulbs,        fill next)    both; tap again      status line)    Next unlocks)
 tips)                       empties)
                 ^                                                  |
                 |_________ Undo, Restart, Hint (nudge, then reveal) _|
                 Today's board runs the same loop on the shared daily board.
```

## Level plan

All 60 boards are 4 × 4 with eight thermometers (16 cells), so difficulty comes from the clues, not the grid. Figures below are counted from `scripts/level_factory.gd`; they are not solver timings.

| Levels | Mean total liquid | Mean full (two-segment) tubes | Mean zero-total lines | Mean full-total lines |
| --- | --- | --- | --- | --- |
| 1–10 | 5.2 | 1.4 | 2.2 | 0.3 |
| 11–20 | 6.5 | 1.9 | 1.4 | 0.2 |
| 21–30 | 8.1 | 3.0 | 1.1 | 0.7 |
| 31–40 | 8.2 | 3.0 | 0.5 | 1.0 |
| 41–50 | 9.9 | 3.6 | 0.2 | 1.9 |
| 51–60 | 10.9 | 4.2 | 0.2 | 1.9 |

The table is for the breather order (L6, below). Its values are block means of the figures above, counted from `scripts/level_factory.gd`.

**Rules and where they first appear.** Bulb-first fill is in every board. A zero-total line (forced empties) first appears at level 2, mixed in with other rules. A full-total line (forced fills) and a full two-segment tube both first appear at level 1, mixed in. Levels 7–10 are the only run where a rule is taught alone: empties are the whole deduction on level 7 (one thermometer to fill, six zero totals) and on levels 8–10 (three thermometers). Full-total lines are never isolated. Combined rules appear from level 2 on, and the mix grows steadily toward level 60. The order is therefore not an introduce, test, combine ladder; see the gap noted below.

**Breathers (L6).** Difficulty is solver effort: the number of nodes `solver_effort()` in `tools/levelgen/thermometer-studio.py` visits over the whole tube space, one node per recursive call, with no early stop (`difficulty()`). `tests/test_breathers.gd` counts the same nodes in GDScript. The board order is a fixed permutation, `breather_order()`, applied by `--write` and by `--reorder`, which reorders the existing FIXTURES without regenerating them. Board 1 is the easiest board (score 25, North Chamber, formerly level 7). The six breathers sit at boards 9, 18, 27, 36, 45 and 54 with scores 58, 79, 97, 115, 133 and 157. Each is below the mean of the four boards before it and below the board after it (for example, board 9 at 58 is below the 280 mean of boards 5–8 and below board 10 at 346). The other boards rise in ascending score order between breathers, so each block is harder than the one before. Ties are broken by board name. Board contents are unchanged; only the order moved.

**Names (L9).** 60 level names, all distinct, each two words (for example "Copper Glass", "Winter Workshop", "North Chamber"). The names carry loose themes (metals, weather, river and garden words), but the data has no pack structure, so the journey does not yet feel like chapters.

The rule-introduction paragraph above describes the order before the L6 reorder, and it has not been re-audited for the new order.

**Gaps to resolve, not changed in this pass:** no isolated introduction for full-total lines, and no themed packs. Reordering or re-authoring levels is a level-design change and needs its own review.

## Content runway

Estimate, not measured: a first solve takes about 4 to 6 minutes, so the 60 boards hold about 4 to 6 hours of new play (60 × 4 to 60 × 6 minutes). The checklist target is 10 hours at 15 minutes a day, which is 600 minutes. **The game falls short:** it reaches roughly 40 to 60 percent of the target. Today's board does not add to this, because it draws from the same 60 boards (stride 37, so the daily cycle repeats every 60 days). A measured median solve time from playtests is needed before the runway is trusted.

## Hints, daily board and badges

**Hints (G8).** The Hint button works in two presses on the same board, managed by `scripts/hint_log.gd`. The first press is a nudge: it points at an overfilled thermometer (a "mistake"), the row or column whose open squares must all fill or all stay empty, a thermometer whose totals leave one fill level, or else the thermometer with the fewest options (`scripts/hints.gd`). Nothing on the board changes. A second press on an unchanged board is a reveal: one thermometer is set to its answer through the normal, undoable move path. Hints are free and unlimited. The count of reveals per level is kept on the device and shown in the solve message ("Solved with 2 hints."); it is never scored. In Today's board the hint key is `Daily.level_key(today)`.

**Today's board (P3).** The button "Today's board" plays `Daily.index_for(Daily.today(), 60)`. Entering it stores the journey level, its progress and the unlocked count in memory, then loads the daily board with blank entries. While it is on screen the saved file keeps the journey position, Previous and Next are off, and a daily move never changes unlocks. The button then reads "Back to my boards" and returns to the saved journey level and its progress. A daily solve calls `Daily.record_solve(today)` and the label under the button shows `Daily.status_text(today)`, for example "Today's board is solved." The daily board's own progress is not saved, so closing the app during it returns the player to the journey; the solve itself is kept.

**Badges and the visible journey (P2, P4).** Each journey solve calls `Milestones.record(str(level_index), 60)`. A newly reached badge (10, 25, 50, or every board) is appended to the solve message. A line under the heading shows `Milestones.badges_text(60)` and `Milestones.next_text(60)` joined by "  •  ", for example "9 more boards to the First Ten badge." A daily solve does not count toward badges.

## Events

The game collects no analytics. Measurement uses App Store Connect and Play Console reports. The events below are named by the checklist (E2); the game does not send any of them.

| Event | Where it happens in code |
| --- | --- |
| First launch | `main.gd` `_ready()`: with no save file, `Progress.load_saved()` returns a fresh state. |
| Level start | `main.gd` `_load_level()`, called on launch, Previous, Next, Today's board and Back to my boards. |
| Level solve | `main.gd` `_set_entry()` calls `_on_solved()` once per solve (journey: `Milestones.record`; daily: `Daily.record_solve`). |
| Level quit | No hook. The app has no quit handler; Previous, Next, Today's board and Back to my boards replace the board without a separate quit event. |
| Hint | `main.gd` `_hint()`, with the `HintLog.step()` result: nudge, reveal or mistake. |
| Daily play | `main.gd` `_enter_daily()` (start) and the daily branch of `_on_solved()` (solve). |
