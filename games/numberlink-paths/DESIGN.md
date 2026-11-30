# Numberlink Paths — independent game design system (v0.3)

## 1. Positioning & emotional promise

A calm, exact Numberlink where every route has a clear reason to exist. The promise: you see each
pair settle into its path, and the board tells you plainly when something branches. No health,
memory or cognition claims, no timer, no streak, no purchase prompt.

**Three adjectives:** woven · directional · grounded.
**Signature interaction:** a route that closes seals itself with a light wave that runs along the
line from its first endpoint to its second, in path order, in that route's colour.
**Pen palette:** the player picks a numbered pen chip, then paints squares with it.

## 2. Colour tokens

Palette taken from the icon: deep teal ground and an orange route, on paper.

| Token | Hex | Use |
| --- | --- | --- |
| `bg` | `#FAF8F0` | Screen background (paper) |
| `surface` | `#FFFFFF` | Empty cells, high-contrast text on accent |
| `surface_alt` | `#DFEDEA` | The board plate (the gaps between squares) |
| `ink` | `#1D3F46` | Headings, body text, clue captions |
| `ink_muted` | `#4D6670` | Secondary captions (AA on bg and surface_alt) |
| `accent` | `#1E5F68` | Pen 1 (route 1), primary button, eyebrow label |
| `accent_ink` | `#FFFFFF` | Text on accent and on route B |
| `success` | `#2D6A4F` | Solved celebration sparks (text reads "Solved.") |
| `error` | `#A23B2C` | Conflict outline and conflict warning text |
| `focus` | `#A6520E` | Keyboard focus ring (3 px, route B tone) |
| `route_b` | `#A6520E` | Pen 2 (route 2) fill (same as focus) |
| `pen_3` | `#5B3F9E` | Pen 3 fill, white number |
| `pen_4` | `#A8345E` | Pen 4 fill, white number |
| `pen_5` | `#4C6B12` | Pen 5 fill, white number |
| `border` | `#7A9493` | Idle cell and control outline (3.2:1 on white) |

Contrast (WCAG 2.x, computed):
- ink on surface **11.34:1**; ink on bg 10.67:1
- accent_ink on accent **7.26:1**
- accent_ink on route_b **5.48:1**
- error on surface **6.57:1**
- focus on bg **5.15:1**

**Routes are drawn, not filled.** Each route is a thick rounded line through its squares' centres,
in its pen colour. Its two endpoints are filled discs with the pen's number. Pens 2 and 4 are
hollow (a paper-coloured core runs inside the line), so they differ from the solid pens in shape,
not only colour.

State is never colour-only: every pen chip is labelled "Pen N" and a chosen chip carries a
check mark, endpoints carry a "●" marker and their number, hollow lines differ in shape,
conflicts carry a "!" after the number plus a warning sentence (and "branch conflict" in the
accessibility name), and the solved state carries "Solved." (or "Solved with N hints.").

## 3. Typography scale (px, system font, regular weight)

| Role | Size | Notes |
| --- | --- | --- |
| Eyebrow | 12 | Uppercase, accent |
| Title | 28 | Two-line max |
| Heading (puzzle name) | 16 | |
| Body / status | 15 | Line height left at engine default |
| Info / rules note | 14 | |
| Button label | 16 | |
| Cell number | 21 (4×4, 5×5), 16 (6×6, 7×7) | Endpoints add a `●` line under the number |
| Pen chip label | 16 | `Pen N`, one chip per pair |
| Fine print | 13 | |

## 4. Spacing & layout

- Base unit 4 px. Screen gutter 16 px left and right; column rhythm 12 px.
- Grid gap 4 px between cells. Cell side 76 px (4×4), 73 (5×5), 60 (6×6), 51 px (7×7); never below 44 px.
- Pen palette: one centred row of compact chips above the board, 44 px tall, each about 88 px wide.
- Board: a `surface_alt` plate (radius 16, 8 px padding) around the grid, 4 px gap between squares.
- Buttons 54 px tall minimum (above the 48 px target floor). Two-column action rows, 8 px gap.
- Scrolls vertically on short screens; no horizontal scroll. Checked at 414×896.

## 5. Components

- **Board cell (empty):** white surface, 1 px `border`, radius 12, no label. Pressed darkens 8 %.
- **Pen chip:** 44 px tall pill. Unchosen: white, 2 px outline in its pen colour, `ink` label.
  Chosen: filled with its pen colour, 2 px `ink` outline, white label with a leading check mark
  (`✓ Pen N`). Chips are reachable by keyboard and carry accessibility names with their state.
- **Route square (painted):** keeps the white tile (`surface`, 1 px `border`), so a painted square
  never reads as a hole in the plate. The route is drawn through the cell centres: a round join
  (a disc of the pen colour) at each painted centre and a line to each same-pen neighbour. The line
  is `pen` colour, 8 to 16 px wide with the square size; hollow pens add a white (tile) core at 40 %
  of the width.
- **Endpoint:** a disc filled with its pen colour, a white number and a `●` line. The route
  line starts at the disc's edge.
- **Conflict cell:** no fill, a 3 px `error` outline, and a `!` after the number or on its own
  (the `!` has a `surface_alt` outline so the route line never hides it).
- **Cell text:** a child label drawn above the route lines; its accessibility name lives on the cell.
- **Focus:** 3 px `focus` outline on any control, radius 12. A selected square is ringed in neutral `ink`
  (3 px), never in a pen colour, so the ring does not look like Pen 2 while Pen 1 is active.
- **Primary group:** the pen chips are the one tool choice. They sit above the board and are the only
  filled controls on screen with the board. No button is filled `accent` any more.
- **Utility row, in this order: Undo, Hint, Restart.** Undo is the one tonal button: `surface_alt` fill,
  1 px `ink` outline, `ink` label; hover and pressed darken the fill slightly; disabled keeps the fill with a
  1 px `border` outline and `ink_muted` label. Hint and Restart are outlines of the same size: paper fill,
  2 px `ink` outline, `ink` label; hover `surface`, pressed `surface_alt`, disabled 1 px `border` outline; focus ring.
- **Quiet buttons (Previous, Next puzzle, Today's board, Copy this challenge):** no fill, no border,
  `ink_muted` label (4.5:1 or better on paper), 54 px tall, focus ring.
- **Reduce-motion switch:** a `CheckButton` labelled "Reduce motion", 54 px tall, in the controls.
- **Panels:** no card panels; text sits on paper. **Status banner:** the status line, 16 px.
  Silent while the board is open (the "n of m cells decided" line above it carries the count);
  `error` and the branch message while a route branches; the solved message when every pair is joined.
- **Header:** the eyebrow, the title and one rules paragraph; then the heading, one muted meta line
  (chapter and badge goal on a journey board, badge goal alone on today's board). The how-to line
  "Choose a pen, then tap squares to paint them." shows on the first journey board only.
  Under the board there is one status line in total: the "n of m cells decided" count, then the status line
  (empty when nothing needs saying). The pen-selected line was removed: the chosen chip already says it.

## 6. States

- **Idle:** empty cell, `border` outline.
- **Selected:** the chosen pen's chip is filled and carries a check mark; the tapped square presses
  in before its line is drawn.
- **Related / peer highlight:** none; the two routes are distinguished by letters and colour.
- **Conflict:** the square whose route degree exceeds its allowance gets the 3 px `error` outline, a `!` after its
  number, and the status line turns `error`. Pure rule check (`Rules.branches_at`), no input is blocked.
- **Completed group (a route closed):** the route's cells sweep in path order.
- **Solved:** every cell sweeps, then a celebration of 22 soft pieces from the board centre.

## 7. Motion system

Shared timings from the motion module. The signature moment is the route seal.

| Name | Trigger | Duration (ms) | Easing | Property |
| --- | --- | --- | --- | --- |
| press | tap a blank cell | 90 | back, ease-out | scale 0.92 → 1 |
| pop | a mark is placed | 180 | back, ease-out | scale overshoot to 1.16 × 0.90, settles at 1 |
| shake | placed cell branches | 260 | sine, ease-in-out | position x, ±7 px damped |
| stagger_in | level load, restart | 16 ms per cell (max 420) + 220 | back / cubic | scale 0.86 → 1, y +10 → 0, alpha 0 → 1 |
| sweep (route seal) | route closes | 35 ms per cell + 260 | sine / back | scale 1.08 → 1, self-modulate glow → white, cells in path order |
| sweep (solved) | board solved | 35 ms per cell + 260 | sine / back | same, all cells in reading order |
| slide_swap | next / previous | 280 | cubic, ease-out | board x ±48 px, alpha 0 → 1 |
| celebrate | board solved | ≤ 1100 | cubic, ease-out | 22 pieces, position, rotation, alpha |

Game state updates first; every animation only follows it.

## 8. Reduced motion

With "Reduce motion" on, every call above applies its final state at once: no tweens, no shake, no
sweep glow, and no celebration pieces. Nothing flashes at any setting. The setting is saved to
`user://settings.json` as `{"reduced_motion": bool}`, separate from progress.

## 9. Haptics, accessibility, icon & screenshots

- **Haptics:** light patterns for tap, place, mistakes and solve, each switchable with Vibration; see § Sound and haptics.
- **Accessibility checklist:** 54 px targets; each cell has a row/column accessibility label with
  its fixed/editable state; colour is always paired with a number, outline or sentence; focus ring
  on every control; reduce-motion switch; no timer. Still unverified: VoiceOver/TalkBack and 200 %
  text on real devices.
- **Icon:** teal ground, orange route, cream route (the existing icon, unchanged). Palette chosen to
  match its family of hues.
- **Screenshots:** the board at rest with paper background; a midway board with routes A and B; a
  branch conflict showing the error outline and sentence; and a completed partition.

## 10. QA checklist

1. `test_rules`, `test_levels`, `test_progress`, `test_scene`, `test_motion`, `test_safe_area` all exit 0 with no `ERROR:` output.
2. Reduce motion on: placing a mark leaves no tween on the cell.
3. Reduce motion off: a mark overshoots and settles at scale 1 within 0.6 s.
4. A branch shows the error outline and the warning sentence together.
5. Closing a route sweeps its cells in path order, not reading order.
8. Pen chips are at least 44 px tall and their text at least 16 px; a 7×7 caption fits its 51 px cell.
6. Next / previous slide the board; the level state is correct before the slide ends.
7. Screenshots at 414×896 show no clipped text and no overlap; the reduce-motion switch is reachable
   by scrolling.

## Sound and haptics

- **Voice:** kalimba in C major, original sounds synthesized by `tools/store_catalog/sfx.py` (no samples). Mid-range only (about 250 Hz to 4.5 kHz), soft attack, quiet peaks; the solve is the loudest moment, the tap the quietest.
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

Numberlink Paths gives an adult who enjoys quiet logic a clear route puzzle with one fair answer, no timer and no hidden solution, for adults 40+ (primary band to test: 50–64, unverified).

## Core loop

```
read the board: 4 to 7 squares a side, numbered endpoints mark each pair
        |
        v
decide: which route joins this pair without branching, touching itself or another route?
        |
        v
act: choose a pen chip, tap a square to paint it (same pen again clears it), or Hint, Undo, Restart
        |
        v
feedback: a branching square shows "!" and a red outline and the status line names the branch;
          a route that closes sweeps its cells in path order; a placed mark pops
        |
        v
solve: every pair joined, every square covered  -->  sweep, celebration, badge or streak line
        |
        v
next: Next puzzle (journey), or Today's board (one shared board a day)
```

## Level plan

One hundred and ten authored boards, read from `scripts/level_factory.gd`: the two kept 4×4 originals and 108 generated boards. The rules never change: one route per pair, every square covered, no branches, no route touching itself, and routes never sharing squares. Each board has exactly one solution (checked by `tests/test_levels.gd` and by the generator in `tools/levelgen/numberlink-paths.py`).

**Ideas.** An idea is a board feature computed from the board data (endpoints, size and the reference solution) by `ideas_in()` in `scripts/level_plan.gd`, which mirrors `idea_tags()` in the generator. `tests/test_level_plan.gd` walks the boards in order and prints the schedule.

| Board | New idea | What it adds |
| --- | --- | --- |
| 1 | core | 4×4, two pairs, a route end on a corner (core: both kept originals have corner ends) |
| 2 | touch | ends of two different routes side by side (kept original Garden Crossing) |
| 3 | third pair | the first three-pair board, on 4×4 |
| 8 | 5×5 board | board size steps up alone |
| 19 | fourth pair | pair count steps up alone (5×5) |
| 30 | same side | a pair with both ends on one outer side (5×5 and larger) |
| 41 | centre | a route end in the middle of a 5×5 or larger board |
| 52 | hug | a route covers a whole outer side and both its ends lie on that side |
| 63 | 6×6 board | board size steps up alone |
| 74 | long | a route of at least three squares per side |
| 86 | fifth pair | pair count steps up alone (6×6) |
| 98 | 7×7 board | board size steps up alone; the last new idea, board 98 = N − 12 |

- **Gaps:** 1, 5, 11, 11, 11, 11, 11, 11, 12, 12 boards between introductions. Every introduced idea appears again on the next two boards. Ideas 2 and 3 come close together because the two kept 4×4 boards leave no room for a 4×4 two-pair board after board 2, and no other 4×4 board is harder than board 1 (see breathers).
- **Ladder (steps by size, then pair count; each step changes one thing):** 4×4 three pairs (boards 3–7), 5×5 three pairs (8–18), 5×5 four pairs (19–62), 6×6 four pairs (63–85), 6×6 five pairs (86–97), 7×7 four pairs (98–105), 7×7 five pairs (106–110). The 4×4 four-pair and 5×5 five-pair steps are not used: no 4×4 four-pair board is harder than board 1, and the 5×5 five-pair boards are not needed for the schedule. The 6×6 boards start at four pairs, not three: every 6×6 three-pair board scores at least about 1,950, more than 1.25 × any 6×6 five-pair board that could follow it, so the last three-pair board was always a ramp spike (QA L4).
- **Breathers:** boards 9, 17, 27, 36, 45, 54, 64, 72, 81, 90, 99 and 108. Each scores below the mean of the up to four earlier boards in its step and below the board after it (solver effort, see below). Scores: 9 = 147 (5×5/3, after 197), 17 = 194, 27 = 66, 36 = 66, 45 = 65, 54 = 72 (5×5/4), 64 = 394, 72 = 409, 81 = 414 (6×6/4), 90 = 153 (6×6/5), 99 = 15290, 108 = 2800 (7×7).
- **Smooth ramp (QA L4):** no board scores more than max(1.25 × next, next + 1), where next is the hardest of the five boards after it (`tests/test_breathers.gd`; worst ratio 1.24, no spikes). More pairs on the same size means less solver effort, so each pair step up is a step down in effort. The generator handles it in two ways: each step walks a set part of its pool (`STEP_SPAN`: a step before a pair step ends among its easier boards, the step after starts among its harder ones), and `repair_ramp()` swaps a spike for an easier unused board, re-orders boards inside a step (never moving a breather or an introduction board), or raises a board among the next five. Steps: 5×5/3 boards 8–18 score 147–264 and board 19 (163) bridges into 5×5/4 (136–333); 6×6/4 scores 394–1092 and 6×6/5 starts at 803; 7×7/4 scores 15290–29184 and 7×7/5 starts at 18384.
- **Board 1 among the three easiest:** board 1 scores 64 (the solver effort of Two Trails). The generator only accepts boards from later steps that score above 64, which is why the 4×4 four-pair step is not used.
- **Difficulty score:** solver effort, the number of search nodes of the exhaustive route solver (`difficulty()` in `tools/levelgen/numberlink-paths.py`; `tests/test_breathers.gd` counts the same nodes). Every board has one solution, so the count is the whole search tree. A breather is compared only with boards in the same step (same size and pair count).
- **Names:** 110 names, all distinct (checked by the generator and by `tests/test_levels.gd`), built from path, place and weather words (Two Trails, Quiet Bridge, Winter Hedge).

## Content runway

Estimates only; no solve time has been measured in play. Estimated minutes per board: 4×4 2 min, 5×5 4 min, 6×6 6 min, 7×7 8 min.

| Board size | Boards | Estimated minutes per board (unmeasured) | Subtotal |
| --- | --- | --- | --- |
| 4×4 | 7 | 2 | 14 min |
| 5×5 | 55 | 4 | 220 min |
| 6×6 | 35 | 6 | 210 min |
| 7×7 | 13 | 8 | 104 min |
| **Total** | **110** | | **548 min ≈ 9.1 hours** |

The checklist target (L7) is 10 hours for a player who plays 15 minutes a day, which is 600 minutes. **The runway falls short:** about 52 minutes (0.9 hours) short on these estimates. At 15 minutes a day, the 110 boards last about 37 days. Reaching 600 minutes would need about 7 more 7×7 boards at 8 minutes each, which would also change the schedule. Today's board draws from the same 110, so it adds no new content.

## Content pipeline (L8)

`python3 tools/levelgen/numberlink-paths.py --fresh 20261202 --count 20` makes up to 20 new boards from a seed the shipped set does not use. Each board passes the same exhaustive solver checks as the shipped boards (exactly one solution, equal to the stored colouring) and any board equal to a shipped one up to symmetry is rejected. Nothing is written to `games/` (`--out PATH` writes JSON to a path you give). Result line: `FRESH numberlink-paths seed=20261202 made=20 verified=20 shipped_duplicates=0 seconds=40.8`. The generator exits 0 only when made = verified = count. The 4×4 three-pair step has no unused boards left after the shipped set, so fresh boards come from the 5×5 to 7×7 steps; names come from the existing word lists.

## Hints, daily board and badges

- **Hints** (`scripts/hints.gd`, `scripts/hint_log.gd`): a two-press hint. The first press changes nothing on the board. A wrong pen on a square is pointed out first; otherwise the route end with the fewest open neighbours is highlighted and named, with the number of open squares. The second press on the same board paints that one square through `_set_entry`, so Undo removes it. Hint is disabled once the board is solved. Reveals are counted per board on this device and shown as "Solved with N hints." Journey hints use the board number as their key; daily hints use `Daily.level_key(today)`.
- **Today's board** (`scripts/daily.gd`, `scripts/main.gd` `_toggle_daily`): one board per local date, `Daily.index_for(today, 110)`. Pressing it copies the journey state and plays the daily board in that copy, with Previous and Next disabled. The saved journey, its position and its unlocked boards are never written while the daily board is open (`_save` writes the journey copy). **Back to my boards** returns to the journey board. The label under the button shows `Daily.status_text`, refreshed after each solve. A solve calls `Daily.record_solve` once; the streak forgives one missed day.
- **Badges and next goal** (`scripts/milestones.gd`): each journey solve calls `Milestones.record(board number, 110)`, and a new milestone line is added to the solve message. A line under the heading shows the badges earned and the next goal, joined by "  •  ". Badges come at 10 (First Ten), 25 (Quarter Hundred), 50 (Half Hundred), 100 (Full Hundred) and at all 110 boards (Every Board). Daily solves do not count toward badges.
- **Solves are recorded once.** A solve counts when it happens. Undo afterwards restores the board but does not remove the solve, its badge count, or the daily streak.
- **Known gap (G4):** Undo after the move that solves a journey board restores the board, but not the unlocked count, so the next board stays unlocked; the badge count also stays. Undo restores the board in every other case. `tests/test_undo_fuzz.gd` keeps at least two squares empty before every move, so its 1,000 moves never complete a board and do not reach this case. Not changed here.

## Events

The game collects no analytics. Measurement uses App Store Connect and Play Console reports. The events below are named by the checklist (E2); the game does not send any of them.

| Event | Where it happens in code |
| --- | --- |
| First launch | `main.gd` `_ready()`: the save file is absent, so `Progress.load_saved()` returns a fresh state. |
| Level start | `main.gd` `_load_level()`, called on launch, Previous, Next, Today's board and Back to my boards. |
| Level solve | `main.gd` `_set_entry()` calls `_on_solved()` on the move that completes the board; the solved branch of `_refresh()` shows the message. |
| Level quit | No hook. The app has no quit handler, and Previous and Next change the board without a separate quit event. |
| Hint | `main.gd` `_hint()`, with the `HintLog.step()` result: nudge, reveal or mistake. |
| Daily play | `main.gd` `_enter_daily()` (start) and the daily branch of `_on_solved()` (solve, `Daily.record_solve`). |
