# Thermometer Studio — design system (v0.2, icon-matched)

> **Telemetry:** Configured native releases send minimal first-party usage statistics (such as app opens, sessions and active days) to count monthly active devices (a proxy for MAU). Collection is on by default with a Settings off switch; builds without telemetry configuration, Web exports and forks send nothing. No user content is sent. See [Game Foundry telemetry policy](../../docs/TELEMETRY.md).

## 1. Positioning and emotional promise

Thermometer Studio is a quiet lab bench for balancing liquid. Each glass tube fills from its round bulb toward its tip, and the row and column totals tell you how much liquid the whole rack holds. The promise: calm, exact reasoning with a warm, tactile result. No timer, no streak, no health or brain-training claim.

**Three adjectives:** laboratory · warm · exact.

**Signature interaction:** the mercury rises inside the glass. A tap starts a 160 ms column of pink liquid from the bulb, so the player sees the fill grow along a continuous tube instead of reading a label.

## 2. Color tokens

The palette is taken from the icon: deep red field, cream glass, rose-pink liquid.

| Token | Hex | Use |
| --- | --- | --- |
| `bg` | `#6B1D2B` | Screen background (deep red, the icon's field family) |
| `surface` | `#FBF4E4` | Glass tube body, status card, BALANCED stamp (cream, icon thermometers) |
| `surface_alt` | `#F2E3C8` | Empty tube interior, Undo hover and pressed state |
| `tonal` | `#CFA6AD` | Undo (tonal) fill: a muted rose between `bg` and `surface`, with `ink` text |
| `ink` | `#3A0E18` | Text on cream and on pink; tube outline |
| `ink_muted` | `#6B3F4A` | Secondary help text on cream only |
| `accent` | `#F08CA0` | Mercury (liquid) fill, primary button (rose pink from the icon) |
| `accent_ink` | `#3A0E18` | Text on primary button |
| `success` | `#2E6B4F` | Solved heading on the cream status card, BALANCED stamp text |
| `error` | `#9B1C2C` | Conflict message on the cream status card |
| `focus` | `#FFD27A` | Keyboard focus ring (gold, reads on both red and cream) |
| `text_on_bg` | `#FBF4E4` | Headings and counters on the red field |
| `highlight` | `#FFD6DE` | Bulb glint, the muted meta line (chapter and badge goal) on the burgundy background, and hovered text buttons |
| `text_disabled` | `#AC7E7E` | Disabled text and outline on the red field (cream at 45 % over `bg`); inactive controls are exempt from contrast |

**Contrast (WCAG 2.x, computed):**

- `ink` on `surface`: **15.26:1** (pass)
- `ink_muted` on `surface`: **7.87:1** (pass)
- `accent_ink` on `accent`: **7.14:1** (pass)
- `error` on `surface`: **7.38:1** (pass)
- `success` on `surface`: **5.75:1** (pass)
- `text_on_bg` on `bg`: **10.44:1** (pass)
- `focus` on `bg`: **8.04:1** (non-text, passes 3:1)

Mercury `accent` on cream `surface` is only 2.14:1, so the glass outline (`ink`, 2 px) carries the boundary and the fill height is the shape cue. Every state is also stated in text: "filled" or "empty" in the cell's accessibility label, "3/3 OK" on matched counters, "4/3 +1" when over, and the status sentence. Color is never the only signal.

## 3. Typography scale

System font, two weights only (regular and bold where the platform offers them).

| Role | Size (px) | Weight | Notes |
| --- | --- | --- | --- |
| Kicker (eyebrow) | 12 | bold | Uppercase, `accent` on `bg` is not used; cream on red |
| Title | 29 | bold | "Fill from the bulb." |
| Heading (experiment line) | 16 | bold | "EXPERIMENT 1 OF 100 · Willow Flask" |
| Body / rule text | 15 | regular | Intro sentence, status |
| Button label | 16 | bold | Minimum 54 px tall |
| Counter (row/col totals) | 16 | regular | Fits 65 × 65 cell: "2/3", "3/3 OK", "4/3 +1" |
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

**Screen order (top to bottom).** Kicker, title, one rule sentence, the experiment heading ("EXPERIMENT 1 OF 100 · Willow Flask"), one muted meta line (chapter, badge goal), the board, the status card (progress count, then the error or solved sentence; the message line folds away when empty), a single short help line on board 1 only, the action row (Undo, Hint, Restart), one quiet navigation row (Previous, Next, Today's board), Today's board, Reduce motion with Sound and Vibration, and Copy this challenge. The fill rule is stated once, in the rule sentence under the title; the status line never restates it.

**Board cell (hit area).** Transparent `Button`, 65 × 65 px. Normal, hover and pressed styles are all transparent so the drawn tube shows through. Focus: 3 px rounded `focus` ring, radius 10. Accessibility name: "Row, col, tube, bulb or tip, filled or empty".

**Thermometer tube (drawn).** One `Control` per tube spanning its two cells. Drawn as a continuous shape: round bulb (radius 26 px) at the first cell's centre, glass body (half-width 14 px) running to the tip cell's far edge, `ink` outline 2 px, `surface` body in both empty and filled states. Filled liquid is a pink capsule from the bulb to the fill height, with a small highlight dot on the bulb, matching the icon.

**Count label.** Cream text on `bg`, 65 × 65 px, centred. Unmatched totals read "2/3"; matched read "3/3 OK" in `focus` gold; over target reads "4/3 +1" in cream, so too much liquid is stated in text, not colour. Each counter has a spoken name, for example "Row 2: 4 of 3, 1 too many" (`scripts/main.gd` `_set_counter`).

**Primary button ("Next studio", only after a solve).** The one filled action: fill `accent`, text `accent_ink`, radius 12.
- normal `#F08CA0` · hover `#F7A6B6` · pressed `#E07A90` · focus gold 3 px ring. It is filled only while the board is solved and Next is enabled; otherwise Next is quiet text.

**Tonal button (Undo).** The one tonal utility: `tonal` fill (`#CFA6AD`), 1 px `ink` border, `ink` text (7.73 : 1 on the tonal fill), radius 12. It is heavier than the cream outlines and lighter than the `accent` primary. Hover and pressed `surface_alt`; focus 3 px `ink` ring; disabled `surface_alt` fill with a 1 px `ink_muted` border and `ink_muted` text.

**Outline button (Hint, Restart; order Undo, Hint, Restart).** Transparent fill, 2 px cream (`text_on_bg`) outline, cream text, radius 12, one compact row. Hover: `highlight` text and outline. Disabled: `text_disabled` outline and text. The cream outline is used instead of an `ink` outline because `ink` on the red field would be invisible.

**Quiet navigation (Previous, Next, Today's board in one row; Copy this challenge below).** No fill, no border, cream text; hover `highlight`; disabled `text_disabled` (3.29 : 1 on `bg`, non-text 3:1 met), with no outline, so it reads as unavailable without near-invisibility. Every one is at least 54 px tall. The brief's muted `ink` text is not used here: on the red field `ink` would fail contrast, so the muted state is `text_disabled`.

**Panels.** One cream status card holds the progress line and the feedback sentence (radius 14, shadow size 4 px, `ink` text); the feedback line folds away when empty. The rest of the screen is flat `bg`.

**Status banner.** Cream card, 16 px text. Conflict messages begin "Too much liquid in…" in `error`; solved begins "All thermometers…" in `success`.

## 6. States

| State | Visual | Text equivalent |
| --- | --- | --- |
| Idle | Glass empty (cream body, no liquid) | Cell label "empty" |
| Selected / focused | Gold 3 px ring on the cell | Focus order |
| Filled | Pink liquid rises to segment | Cell label "filled" |
| Related / peer highlight | Not shipped | — |
| Conflict | Tapped tube shakes; status shows "Too much liquid in row N" | Status card |
| Over target | Counter reads current/target plus the excess, "4/3 +1"; colour unchanged | Counter text; spoken "Row 2: 4 of 3, 1 too many" |
| Completed group | Matching counter becomes "3/3 OK" and glows once | Counter text |
| Solved | Whole rack sweeps once, a short burst of pieces, status "All thermometers…", and a cream **BALANCED** stamp (22 px bold `success` on `surface`, 3 px `success` border, rotated −8°) sits on the lower board while the rack stays solved | Stamp text, status card, heading |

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
| Stamp | New solve | 280 (pulse) | sine | `offset_transform_scale` on the BALANCED stamp; the stamp itself is shown or hidden by state in `_refresh()`, so it is there with Reduce motion too |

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
- [ ] No color-only state: each state has text or shape (fill height, "3/3 OK", status sentence).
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

- **Voice:** glass family, CC0 clips from Kenney's sound library (kenney.nl), filtered and levelled by `tools/store_catalog/sfx.py`; exact clips in `assets/sfx/sources.json`. Mid-range only (high-pass 150 Hz, low-pass 6 kHz), soft attack, quiet peaks; the solve is the loudest moment, the tap the quietest.
- **Events** (fired from `scripts/motion.gd`, so they play even with Reduce motion on):

| Event | Sound | Vibration |
|---|---|---|
| tap | light glass tick | 8 ms, light |
| place | small glass ting | 14 ms |
| error | soft low cue, never a buzzer | two 22 ms pulses |
| row / region / word complete | glass ting | two short pulses |
| solved | confirmation with a glass shimmer | three pulses, the last strongest |
| next / previous level | quiet sweep | none |

- **Control:** separate **Sound** and **Vibration** switches sit under Reduce motion and are saved on the device (`user://feedback.json`). Both default on. The game is fully playable muted; on iOS the ring/silent switch is respected.

## Promise

Calm, exact lab puzzles for adults 40+: fill each glass from its bulb so every row and column total matches, with one fair answer on each of 100 boards (adults 40+; primary band to test: 50–64, unverified).

## Core loop

```
read board  ->  decide  ->  act  ->  feedback  ->  solve  ->  next board
(row and      (which        (tap bulb: fill      (liquid rises,  (status "All
 column        bulb or       first segment;       "2/3" becomes   thermometers...",
 totals,       tip to        tap tip: fill        "3/3 OK",       badge line,
 bulbs,        fill next)    both; tap again      status line)    Next unlocks)
 tips)                       empties)
                 ^                                                  |
                 |_________ Undo, Hint, Restart (nudge, then reveal) _|
                 Today's board runs the same loop on the shared daily board.
```

## Level plan

All 100 boards are 4 × 4 with eight thermometers (16 cells), so difficulty comes from the clues, not the grid. The grid, the two-cell tubes and the 0–2 entries are fixed by `scripts/rules.gd`, so the ideas a board can add are layout, density and total patterns, not new rules. Figures are counted from `scripts/level_factory.gd`; they are not solver timings.

**Idea list (L5, G6).** Board 1 has no idea tags: the core rule (bulb-first fill, row and column totals) on the smallest set of clues. Each idea arrives on one board, is then used on the next boards where possible, and later mixes with earlier ideas. Tags are computed from the board data in `scripts/level_plan.gd` (`ideas_in()`, names in `IDEA_NAMES`), and `tests/test_level_plan.gd` checks the schedule.

| Board | New idea | Meaning |
| --- | --- | --- |
| 3 | `zero_line` | a row or column total of 0 (its cells stay empty) |
| 12 | `full_line` | a row or column total of 4 (its cells all fill) |
| 21 | `sparse` | five or fewer filled cells in all |
| 30 | `half_full` | exactly eight filled cells |
| 39 | `many_right` | four or more thermometers with tips pointing right |
| 48 | `many_up` | four or more thermometers with tips pointing up |
| 57 | `dense` | eleven or more filled cells in all |
| 66 | `spread` | row and column totals that differ by four or more |
| 75 | `many_left` | four or more thermometers with tips pointing left |
| 84 | `double_zero` | two empty rows or columns at once |
| 93 | `double_full` | two full rows or columns at once |

Eleven ideas arrive on boards 3 to 93, nine boards apart after the first, and the last one is at board 93 (at or after board 88, as the test requires). Board 3 is the first idea rather than board 10 because few easy boards avoid every idea tag, and the opening and the first breather need easy boards with a tag to pick from. Boards 1 and 2 use only the core rule.

**Rules and where they first appear.** Bulb-first fill is in every board. Each idea is introduced alone on its board (for example the zero-total line on board 3, the full-total line on board 12), and later boards reuse it where the pool allows, then mix it with earlier ideas. The `many_*` tags count tips pointing one way (four or more of the eight thermometers), which changes the picture of the board rather than the rules.

**Opening variety.** The pool takes at most 12 boards from each tube layout, and the generator prefers a board that differs from the previous one in tube layout or in row and column totals.

| Boards | Mean total liquid | Mean zero-total lines | Mean full-total lines |
| --- | --- | --- | --- |
| 1–20 | 6.55 | 0.75 | 0.15 |
| 21–40 | 6.95 | 0.6 | 0.15 |
| 41–60 | 8.6 | 0.3 | 0.6 |
| 61–80 | 9.5 | 0.3 | 0.9 |
| 81–100 | 10.05 | 0.35 | 1.2 |

**Breathers (L6).** Difficulty is solver effort: the number of nodes `solver_effort()` in `tools/levelgen/thermometer-studio.py` visits over the whole tube space, one node per recursive call, with no early stop (`difficulty()`). `tests/test_breathers.gd` counts the same nodes in GDScript. The breathers sit at boards 9, 18, 27, 36, 45, 54, 63, 72, 81, 90 and 99, with scores 328, 415, 481, 649, 805, 1000, 2170, 2092, 2200, 2041 and 3166. Each is below the mean of the four boards before it and below the board after it. Board 1 is among the three easiest (score 292, the easiest board in the list). Between breathers the scores rise: the schedule is built greedily from the pool, choosing the board whose score is nearest a target that uses only ideas already introduced. The target never falls between non-breather boards (it is at least the score of the last non-breather board), so no board is much harder than the five after it: `tests/test_breathers.gd` checks this ramp (no spike, worst ratio 1.01). Boards 57 to 83 therefore hold at 2,480 to 2,770 nodes. The generator writes the boards in that order with `--write`.

**Deduction trace (G3).** `scripts/deduce.gd` solves each board with bound propagation only: every thermometer keeps its possible fill levels, and a level is ruled out when no choice of the other thermometers on a row or column could still meet that line's total. No guessing or backtracking. `tests/test_deduction_trace.gd` checks that all 100 boards reach the stored answer this way and that no step ever rules out the answer, so every board can be finished by reasoning from the totals.

**Names and chapters (L9).** 100 level names, all distinct, each two words (for example "Willow Flask", "Ember Bulb", "Brass Mark"). The names carry loose themes (metals, weather, river and garden words). `scripts/chapters.gd` groups the journey into ten chapters of ten boards, named for one studio day from "Morning Bench" to "Winter Studio"; the chapter line shows under the heading on journey boards, and the last board of each chapter adds "Chapter complete: <name>." to its solve message. Tests: `tests/test_chapters.gd`. Under the chapter line a strip of ten small drawn thermometers (`scripts/chapter_strip.gd`, 28 px tall, not interactive) shows the chapter's boards: rose liquid for solved boards, empty glass for the rest, a gold frame on the current board. A line below reads "4 of 10 solved". Solved boards come from the unlock count (a board below `unlocked − 1` has been solved) plus the current board once complete. The strip and line are hidden on Today's board. Tests: `tests/test_chapter_strip.gd`.

**Gaps to resolve, not changed in this pass:** no themed packs, and the idea list is limited to what the 4 × 4 two-cell rules allow (longer thermometers, other grid sizes and new entry values would need rule changes in `rules.gd` and `main.gd`, and are not in this round).

## Content runway

Estimate, not measured: a first solve takes about 4 to 6 minutes, so the 100 boards hold about 400 to 600 minutes of new play (100 × 4 to 100 × 6 minutes). At the upper estimate, 100 × 6 = 600 minutes, the checklist target. The checklist target is 10 hours at 15 minutes a day, which is 600 minutes. **The game may fall short:** it reaches roughly 67 to 100 percent of the target (400 to 600 of 600 minutes). Today's board does not add to this, because it draws from the same 100 boards (stride 37, so the daily cycle repeats every 100 days). A measured median solve time from playtests is needed before the runway is trusted.

**Content pipeline (L8).** `python3 tools/levelgen/thermometer-studio.py --fresh SEED [--count N] [--out PATH]` makes N new boards (default 20) from another seed with the same pool builder and the same `verify()` uniqueness proof as the shipped boards. It rejects any board equal to a shipped board under the eight symmetries, uses only existing names, and writes nothing under `games/`; `--out` writes JSON only to the path given. The run with seed 7 prints `FRESH thermometer-studio seed=7 made=20 verified=20 shipped_duplicates=0 seconds=19`. Running without `--fresh` writes the same `level_factory.gd` as before.

## Hints, daily board and badges

**Hints (G8).** The Hint button works in two presses on the same board, managed by `scripts/hint_log.gd`. The first press is a nudge: it points at an overfilled thermometer (a "mistake"), the row or column whose open squares must all fill or all stay empty, a thermometer whose totals leave one fill level, or else the thermometer with the fewest options (`scripts/hints.gd`). Nothing on the board changes. A second press on an unchanged board is a reveal: one thermometer is set to its answer through the normal, undoable move path. Hints are free and unlimited. The count of reveals per level is kept on the device and shown in the solve message ("Solved with 2 hints."); it is never scored. In Today's board the hint key is `Daily.level_key(today)`.

**Today's board (P3).** The button "Today's board" plays `Daily.index_for(Daily.today(), 100)`. Entering it stores the journey level, its progress and the unlocked count in memory, then loads the daily board with blank entries. While it is on screen the saved file keeps the journey position, Previous and Next are off, and a daily move never changes unlocks. The button then reads "Back to my boards" and returns to the saved journey level and its progress. A daily solve calls `Daily.record_solve(today)` and the label under the button shows `Daily.status_text(today)`, for example "Today's board is solved." Today's board is saved on the device with its date (`scripts/daily_board.gd`, G7): its entries survive closing the app, and the app reopens it if it was open. Leaving it saves it as closed. A saved board from another date is ignored, and the journey save is never written from the daily copy. The solve itself is kept.

**Badges and the visible journey (P2, P4).** Each journey solve calls `Milestones.record(str(level_index), 100)`. A newly reached badge (10, 25, 50, or every board) is appended to the solve message. A line under the heading shows `Milestones.badges_text(100)` and `Milestones.next_text(100)` joined by "  •  ", for example "9 more boards to the First Ten badge." A daily solve does not count toward badges.

## Events

The game collects no game-specific event-funnel analytics. Store reports provide installs and crashes; shared first-party telemetry provides monthly active device counts. The events below are named by the checklist (E2); the game does not send any of them.

| Event | Where it happens in code |
| --- | --- |
| First launch | `main.gd` `_ready()`: with no save file, `Progress.load_saved()` returns a fresh state. |
| Level start | `main.gd` `_load_level()`, called on launch, Previous, Next, Today's board and Back to my boards. |
| Level solve | `main.gd` `_set_entry()` calls `_on_solved()` once per solve (journey: `Milestones.record`; daily: `Daily.record_solve`). |
| Level quit | No hook. The app has no quit handler; Previous, Next, Today's board and Back to my boards replace the board without a separate quit event. |
| Hint | `main.gd` `_hint()`, with the `HintLog.step()` result: nudge, reveal or mistake. |
| Daily play | `main.gd` `_enter_daily()` (start) and the daily branch of `_on_solved()` (solve). |
