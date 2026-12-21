# Kropki Pairs — design spec (v0.2, upgrade)

> **Telemetry:** Configured native releases send minimal first-party usage statistics (such as app opens, sessions and active days) to count monthly active installs (a proxy for MAU). Collection is on by default with a Settings off switch; builds without telemetry configuration, Web exports and forks send nothing. No user content is sent. See [Game Foundry telemetry policy](../../docs/TELEMETRY.md).

## Promise

Kropki Pairs gives a calm 4×4 logic board to a player who likes exact rules: every dot is one
checkable sentence about two neighbouring squares, and the game shows where to look before it
fills anything in. Audience: adults 40+; primary band to test: 50–64, unverified.

## 1. Positioning and emotional promise

Kropki Pairs is a quiet logic board for a player who likes exact rules. Each dot is a small
sentence about two neighbouring squares, and a solved row feels like a sentence that finally
reads right. It makes no health, memory or cognitive claims and has no timer. Its only streak is the forgiving
streak for today's board (see Hints, daily board and badges).

**Three adjectives:** exact · calm · legible.

**Signature interaction:** a digit placed in a square gives a short squash-and-settle, and a row
or column that becomes a valid full Latin line is "sealed" by a gold light that travels across
its four squares in reading order. The seal is the only celebratory cue until the solve.

## 2. Color tokens

Taken from the icon: navy ground `#242949`, slate tiles `#4D547F`, gold dots `#EABB3A`. The screen is a
dark navy board room: slate tiles carry cream numbers, givens are a lighter tile with a heavy navy frame
and a bold numeral, and the dots are gold: a hollow ring ("hollow dot", consecutive) or a solid disc ("solid dot", double). The words match the drawing.

| Token | Hex | Use |
| --- | --- | --- |
| `navy` | `#242949` | Page background (icon navy); text on light tiles and on gold buttons |
| `ink` | `#FFF8E7` | Text on navy and slate (cream), selected-cell status |
| `ink_muted` | `#B9C0DA` | Captions and helper text on navy |
| `tile` | `#4D547F` | Editable cells, secondary buttons (icon slate) |
| `tile_edge` | `#6E77A3` | 1 px edge of editable cells and secondary buttons |
| `given` | `#E3E7F2` | Given (fixed) tiles: lighter, with a 3 px `navy` frame and bold numeral |
| `accent` | `#EABB3A` | Primary buttons (navy text), kicker, selected-cell border |
| `gold` | `#EABB3A` | Dot fill (double), hollow dot ring (consecutive), seal glow |
| `focus` | `#FFF8E7` | 3 px focus ring (cream, 7:1 on navy) |
| `success` | `#7FD1B0` | "Sealed" and "Solved" status text and satisfied dot ring (always with words) |
| `error` | `#F08A84` | Rule-conflict status text and violated dashed dot ring (always with words and shake) |
| `dot_cream` | `#FFF8E7` | Hollow dot ring stroke centre (page shows through); same as `ink` |

**Contrast (WCAG 2.2, computed):**

- `ink` on `navy` about 13.2:1; `ink` on `tile` about 6.6:1 (both ≥ 4.5:1)
- `ink_muted` on `navy` about 7.7:1
- `navy` on `accent` about 7.8:1 (primary button text)
- `navy` on `given` about 11.5:1
- `success` on `navy` about 7.2:1; `error` on `navy` about 6.1:1
- `focus` on `navy` about 13.2:1 (non-text, ≥ 3:1)

**State is never color-only.** Conflict = red text "Repeated number..." + shake + outline.
Sealed = gold glow + the word "sealed" in the status line. Given = light `given` tile with a heavy
navy frame and a bold numeral; the digit is never editable (disabled), and the screen reader says "fixed". A dot's ring is solid light green
when its rule holds and dashed red when the rule is broken.

## 3. Typography scale (system font, px)

| Role | Size | Weight | Notes |
| --- | --- | --- | --- |
| Title | 28 | bold serif (`Georgia`, `Noto Serif`, `serif`) | Screen title "Numbers in conversation." |
| Heading | 16 | regular | Puzzle line, buttons |
| Body | 15 | regular | Rules and status |
| Caption | 12–14 | regular | Eyebrow label 12, helper text 13–14 |
| Cell digit | 17 | regular (editable); bold sans (`Avenir Next`, `Roboto`, `sans-serif`) for givens | Givens carry no printed word |

No font file is shipped: the title and givens use system faces through `SystemFont` with the fallbacks listed.

## 4. Spacing and layout

- Base unit 4 px. Screen gutters 16 px. Section rhythm 12 px.
- Board cells 76 px square, grid gap 4 px. Keypad gap 7 px.
- Safe margins: 20 px top, 24 px bottom inside a scroll container; layout must fit 414×896.
- Minimum touch target 48 px; every button is 54 px tall.

## 5. Components

- **Board cell (editable):** `tile` fill, 1 px `tile_edge` border, radius 10, cream numeral. Selected: 3 px
  `accent` border and a 4 px soft shadow.
- **Given cell:** `given` fill, 3 px `navy` frame, bold numeral in `navy`; disabled, not tappable.
- **Keypad (1–4):** the one filled group (primary style), 54 px.
- **Undo (tonal, the one utility fill):** `tile` fill, 1 px `ink` border, `ink` text (6.8:1), radius 12. Hover lightens the fill 8 %, pressed darkens it 15 %. Disabled (no history): `navy` fill, `ink_muted` border and text (7.8:1), no opacity dimming, so it reads as unavailable and never faint.
- **Secondary buttons (Erase, Hint, Restart):** outline, transparent `navy` fill, 1 px `ink` border, `ink` text, radius 12, the same size as Undo. Order in the 2 x 2 group: Undo, Erase, Hint, Restart (Restart last). Hover `tile` fill; disabled: `ink_muted` border and text.
- **Quiet navigation (Previous, Next puzzle, Today's board, Copy this challenge):** no fill, no border, `ink_muted` text (`ink` on hover and pressed, because muted falls to about 4:1 on the tile fill), 54 px tall.
- **Primary button:** `accent` fill, `accent_ink` text, radius 12, shadow 4 px at 25 % `ink`.
  - normal: `accent`; hover: `accent` darkened 6 %; pressed: darkened 12 %, shadow 0;
  - focus: 3 px `focus` ring; disabled: `accent` at 40 % alpha (text stays readable).
- **Pressed secondary and Undo:** `tile` darkened 15 %, `ink` text (7:1+).
- **Reduce-motion toggle:** `CheckButton` labelled "Reduce motion", 48 px tall, in the
  controls area under the action row.
- **Panels:** no cards; the layout stays on `navy`.
- **Status banner:** single 15 px line under the board; text carries the meaning. Empty while all is well: the progress count and the inspector (the dots on the selected square) carry the cell-specific note.
- **Line caption (v0.3):** 16 px muted line above the keypad naming the digits already in the selected square's row or column ("Already in this row or column: 2, 4." or "No other number in this row or column."). Words only; it does not change keypad buttons and never blocks a tap.
- **Meta line (one line, muted):** the chapter, then badges and the next goal. Journey boards only show the chapter.
- **Help text:** the rule paragraph under the headline states the rules once, including "an edge without a dot has no rule"; no separate help line.

## 6. States

- **Idle:** no selection; first editable cell is selected at load.
- **Selected:** accent border 3 px + shadow; inspector names the dots touching the square.
- **Related / peer:** dot-neighbour squares get the screen-reader description only (no colour change). The one-line inspector describes the selected square, e.g. "This square has a hollow dot to its left."; an empty square shows no mark.
- **Conflict:** the placed cell shakes; status line "Repeated number or broken dot rule."
- **Completed group:** a full valid row or column is "sealed" (gold wave, status says "sealed").
- **Solved:** all groups sealed, grid celebration, status "Solved.".
- **Restart (v0.3):** clears every editable number as one undoable step. When numbers were present, the status line reads "Numbers cleared. Undo brings them back." A Restart on an already-blank board adds no undo step and shows no message.

## 7. Motion system

| Name | Trigger | Duration | Easing | Property |
| --- | --- | --- | --- | --- |
| press | tap an editable square | 90 ms | TRANS_BACK / EASE_OUT | offset_transform_scale 0.92 → 1 |
| pop | digit placed, erased | 180 ms | TRANS_BACK / EASE_OUT | offset_transform_scale 1.16×0.90 → 1 |
| shake | rule conflict after placing | 260 ms | SINE / EASE_IN_OUT | offset_transform_position x |
| sweep | row/column becomes a valid full line | 35 ms stagger, 260 ms | SINE / BACK | offset_transform_scale 1.08, self_modulate gold |
| intro | level load, restart | 16 ms stagger, 220 ms | BACK / CUBIC | scale 0.86 → 1, y +10 → 0, alpha |
| slide | next / previous puzzle | 280 ms | CUBIC / EASE_OUT | offset_transform_position x ±48, alpha |
| celebrate | solved | ≤ 1100 ms, 22 pieces | CUBIC / EASE_OUT | position, rotation, alpha |

**Signature moment ("seal"):** when a row or column first becomes a valid full line, its four
squares receive the sweep in reading order, lit gold, then settle. Solved adds the celebration
burst from the board centre and a sweep over all cells.

## 8. Reduced motion

Every call becomes instant: the final resting values are applied synchronously and no tween
is created. The celebration is omitted completely. Nothing flashes at any setting. The choice
is saved to `user://settings.json` as `{"reduced_motion": bool}` and applied on load and on toggle.

## 9. Haptics and accessibility

- **Haptics:** light patterns for tap, place, mistakes and solve, each switchable with Vibration; see § Sound and haptics.
  device test shows it helps; never on every placement.
- **Accessibility checklist:** 48 px+ targets; every cell has a row/column accessibility label
  with its fixed/editable state and caption; status changes are text; reduce-motion toggle is
  reachable and labelled; text is legible at 414×896.
- **Icon and screenshots:** keep the navy/slate/gold family. Screenshots: first board with the
  W/B captions visible, a sealed row, and the solved grid. Capture is done by
  `tools/store_catalog/capture.gd`.

## 10. QA checklist

1. Rules tests (`test_rules.gd`) and progress tests still pass; game logic is unchanged.
2. Scene test passes with motion enabled and with reduced motion on.
3. `test_motion.gd`: reduced motion leaves no running tweens and rest scale; motion on returns to rest within 0.6 s.
4. Every cell and button is ≥ 48 px and has a visible focus ring.
5. Conflict is shown by text as well as colour, and the shake ends at rest.
6. Sealed rows and columns are announced in the status text, not only by the gold wave.
7. Screenshots at 414×896 show no clipped text and no overlap at the scroll top.
8. Reduce-motion setting survives an app restart.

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

## Core loop

```
 read board  ->  decide  ->  act  ->  feedback  ->  solve  ->  next
 (W/B dots,      (tap a      (keypad 1-4,       (status line,   (sealed rows,   (Next puzzle,
  givens,         square;     Erase, Undo,       dot ring:       "Solved.",      or Today's
  inspector)      inspector   Hint twice)        solid green ok, badge line)     board)
                  names dots)                    dashed red bad,
                                                 shake, pop)
   ^                                                                              |
   '------------------------------------------------------------------------------'
```

## Level plan

All 120 boards are 4×4 with one unique solution (`test_levels.gd`). `rules.gd` accepts only 4×4
boards, so board size is not an idea. The ideas are clue kinds, clue counts and clue positions.

**Ideas (QA L5, G6).** An idea is a board feature computed from the board data by `ideas_in()` in
`scripts/level_plan.gd` (mirrored by `tags_of()` in `tools/levelgen/kropki-pairs.py`). Givens are
the baseline and carry no idea tag, so "bare" (no givens) is the idea for a board without them.
Twelve ideas, one per 11 boards (10 for the last):

| Board | Idea | Plain description |
| --- | --- | --- |
| 1 | white | white dots: neighbouring digits differ by one |
| 2 | black | black dots: one digit is double the other |
| 13 | border | a dot running along the outer edge |
| 24 | dense | ten or more dots |
| 35 | center | a dot joining two central squares |
| 46 | junction | a square touched by three dots |
| 57 | meet | a square where a white and a black dot meet |
| 68 | corner | a given digit in a corner square |
| 79 | three_givens | three or more given digits |
| 90 | very_dense | thirteen or more dots |
| 101 | sparse | five or fewer dots |
| 111 | bare | no givens: the board starts from dots alone |

Rules checked by `tests/test_level_plan.gd`: board 1 has the fewest ideas (only white); no board
adds more than one new idea; each new idea is used again on the next two boards (test) and is
then mixed with earlier ideas (combine); the first new idea (black) is on board 2, the gentlest
step from white: the same dot rule with a doubled pair instead of a neighbouring pair. The gap
between new ideas is 11 boards (10 for the last one; limit 12); the last idea falls on board 111,
inside the last 12 boards.

Board 1 has givens: with white dots only and no givens, the puzzle can never be unique, because
replacing every digit v with 5 − v keeps every white dot. So "no givens" is introduced late.
The game has no "no dot means neither" rule and no board sizes other than 4×4; neither was added.

**Difficulty score.** `difficulty()` in `tools/levelgen/kropki-pairs.py`, mirrored in
`tests/test_breathers.gd`: the number of legal partial placements a row-major backtracking
search makes over the whole board, with no early stop. Cells fill 0..15 in order and digits 1..4
ascending. A digit is legal when it repeats nothing in its row or column, matches a given on its
cell, and satisfies every dot whose later cell it fills. Each legal placement counts one node.

**Breathers (QA L6).** Boards 9, 18, 27, …, 117 (every ninth board, 13 in all). Each scores below
the mean of the four boards before it and below the board after it:

| Board | Name | Solver nodes | Givens | Dots (W / B) |
| --- | --- | --- | --- | --- |
| 9 | Quiet Brook | 50 | 2 | 6 (3 / 3) |
| 18 | North Orchard | 55 | 2 | 8 (8 / 0) |
| 27 | Velvet Ferry | 62 | 2 | 7 (2 / 5) |
| 36 | Cedar Hollow | 69 | 2 | 8 (5 / 3) |
| 45 | Wheat Field | 77 | 2 | 7 (5 / 2) |
| 54 | Birch Terrace | 86 | 2 | 10 (5 / 5) |
| 63 | Cricket Lane | 97 | 2 | 11 (7 / 4) |
| 72 | Marigold Row | 108 | 1 | 9 (8 / 1) |
| 81 | Violet Glen | 121 | 4 | 10 (4 / 6) |
| 90 | Gull Point | 135 | 2 | 14 (8 / 6) |
| 99 | Pebble Cove | 151 | 1 | 11 (8 / 3) |
| 108 | Brook Corner | 168 | 1 | 9 (6 / 3) |
| 117 | Kelp Cove | 188 | 3 | 7 (2 / 5) |

**Order.** Boards are generated in order (`python3 tools/levelgen/kropki-pairs.py --write`, seed
fixed). Each board is the candidate closest to a difficulty target on a ramp from 60 to 260 nodes,
dipped to 0.75 of the ramp on breathers and 0.8 on idea-introduction boards. Board 1 is the
easiest candidate (34 nodes). A candidate may use only the ideas introduced so far, and each
board is unique under the 8 grid symmetries. Board 1 is Pebble Dots.

**Names.** 120 names, all distinct (asserted in `test_levels.gd`), 1–3 words each (average 2.0).

## Content runway

- Estimate, not measured: about 5 minutes per first solve on a 4×4 board.
- 120 boards × 5 min = 600 minutes = **10 hours** of first solves.
- Target (L7): 10 hours at 15 minutes a day = 600 minutes. **Met.**
- Today's board cycles through the same 120 boards (`Daily.index_for` with the board count), so it
  adds no new content to the runway.

**Content pipeline (L8).** `python3 tools/levelgen/kropki-pairs.py --fresh SEED [--count 20] [--out PATH]` makes new boards from another seed. It uses the same candidate builder and checks as the shipped boards (exactly one solution, rules satisfied, distinct under the 8 symmetries), rejects any layout equal to a shipped board, and writes nothing under `games/`. It does not follow the idea schedule or breather rule, and it adds no new hand-written content. The last line reads `FRESH kropki-pairs seed=SEED made=N verified=N shipped_duplicates=0 seconds=T`; the exit code is 0 only when made equals verified equals N. Example: seed 7 gave `made=20 verified=20 shipped_duplicates=0`. Without `--fresh` the command is unchanged and writes the same 120 boards.

## Hints, daily board and badges

- **Hints** (`scripts/hints.gd`, `scripts/hint_log.gd`). Free and unlimited. The first press on a
  board either points at a wrong number ("mistake") or highlights the square with the fewest
  possible numbers and says why (row, column, dot neighbours). The second press on the same board
  fills that one square through the normal move path, so Undo takes it back. Reveals are counted
  per board and shown only in the solve message ("Solved with 2 hints."). Nothing is scored.
- **Today's board** (`scripts/daily.gd`, `main.gd` `_toggle_daily`). The button sits under Next /
  Previous. It opens the board `Daily.index_for(today, 120)`, the same for everyone on that local
  date. Opening it does not change the journey level, the unlocked boards or the journey
  entries; Next and Previous are off while it is open; `Back to my boards` returns to the
  journey board. Today's entries are kept in memory for the app session only. A solve calls
  `Daily.record_solve`, and the label under the button reads "Today's board is solved." (with
  the streak once it is two or more). Hints on today's board use `Daily.level_key(today)`.
- **Streak.** One missed day is forgiven; two or more start a new streak. Solved dates and the
  streak are saved in `user://daily.json`.
- **Badges** (`scripts/milestones.gd`). Each journey solve calls `Milestones.record`
  with the board's index. Badges: First Ten (10), Quarter Hundred (25), Half Hundred (50),
  Full Hundred (100) and Every Board (all 120). Checklist P4 lists 100, which the 120-board
  catalogue now reaches. The line under the heading shows earned badges and the next goal, joined by
  "  •  ". A badge is never removed, even if a solve is undone.

## Events

The checklist (E2) names six events. None is sent anywhere: the game has no third-party analytics SDK and
makes no gameplay network calls. Store reports provide installs and crashes; shared first-party telemetry provides monthly active install counts.

| Event | Where it happens in code |
| --- | --- |
| First launch | `main.gd` `_ready()`: `Progress.load_saved()` returns a fresh state when `user://kropki_pairs_v1.json` does not exist |
| Level start | `main.gd` `_load_level()` (journey boards, Today's board, Next, Previous, `?level=` links) |
| Level solve | `main.gd` `_set_entry()` when the board first becomes complete (also reached by a Hint reveal); `_on_solved()` records the badge or the daily solve |
| Level quit | No single hook. Leaving a board happens in `_next()`, `_previous()` and `_toggle_daily()`. Closing the app has no handler. Not instrumented |
| Hint | `main.gd` `_hint()`; `HintLog.step()` decides nudge, reveal or mistake |
| Daily play | `main.gd` `_toggle_daily()` opens today's board; `_on_solved()` records a daily solve |
