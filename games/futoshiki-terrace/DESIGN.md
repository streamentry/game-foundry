# Futoshiki Terrace — visual and motion system (v0.2)

> **Telemetry:** Configured native releases send minimal first-party usage statistics (such as app opens, sessions and active days) to count monthly active devices (a proxy for MAU). Collection is on by default with a Settings off switch; builds without telemetry configuration, Web exports and forks send nothing. No user content is sent. See [Game Foundry telemetry policy](../../docs/TELEMETRY.md).

## 1. Positioning and emotional promise

A quiet, untimed inequality puzzle for adults who enjoy deduction. Each number has one place, and the
board tells you plainly when a rule is broken. Solving a terrace should feel like a neat row closing,
not like a reward machine. This game makes no claim to train or improve memory, cognition or health.

**Adjectives:** orderly · botanical · warm.
**Signature interaction:** a completed row or column is brushed gold from its first cell to its last
(the "terrace sweep"). It is the only bright moment during play; the solved board then settles into
the palette with a short burst of soft tiles, and a gold rail (the "terrace wall") closes around the board
and stays while it is solved.

## 2. Color tokens

The palette is drawn from the icon: its deep olive ground (`#202F03`), gold trim (`#DAB047`) and
ivory squares (`#F9EFCF`). The terrace point of view is a dark olive header band over ivory paper,
with the board set on a stone slab: ivory tiles, moss chevrons in the gaps, and fixed clues in a heavier
tile with a serif numeral. Accent is the icon's moss, pushed lighter so the text on it reads well.

| Token | Hex | Use |
| --- | --- | --- |
| `bg` | `#F8F2DC` | Screen background (ivory) |
| `surface` | `#FFFBEA` | Editable cells, panels |
| `surface_alt` | `#EADFB8` | Fixed clue cells (givens) |
| `ink` | `#262E10` | Numbers, headings, body text |
| `ink_muted` | `#4F5536` | Captions, helper text, cell inequality marks |
| `accent` | `#3F5A17` | Primary buttons, selected-cell border, solved tiles |
| `accent_ink` | `#FFFFFF` | Text on `accent` |
| `pale` | `#E3E9C8` | Secondary buttons, selected cell fill |
| `gold` | `#DAB047` | Terrace sweep glow, solved burst, kicker on `band` |
| `band` | `#26350F` | Header band behind the kicker and headline (ivory text on it) |
| `stone` | `#D8CFB4` | Board slab behind the tiles; the gaps show stone |
| `stone_edge` | `#B9AE8E` | 2 px slab edge |
| `moss` | `#4E7A22` | Chevron fill while the relation is still open |
| `moss_edge` | `#22380C` | Chevron outline while open |
| `success` | `#2F6018` | Solved status text (always with the words "solved" or a check) |
| `error` | `#9E3E40` | Conflict status text and conflict icon |
| `focus` | `#3F5A17` | 3 px focus ring on every control |
| `chevron_ok` | `#1B3A0C` | Inequality chevron edge when satisfied |
| `chevron_open` | `#22380C` | Chevron outline while open (same as `moss_edge`) |
| `quiet_disabled` | `#828468` | Disabled navigation text on `bg` (3.4:1); enabled navigation uses `ink_muted` |

**Contrast (WCAG 2.x, computed):** `ink`/`surface` 13.67:1 · `ink`/`bg` 12.65:1 · `ink`/`surface_alt`
10.63:1 · `accent_ink`/`accent` 7.82:1 · `error`/`surface` 6.29:1 · `success`/`bg` 6.67:1 ·
`ink_muted`/`bg` 6.97:1 · `focus`/`bg` 6.97:1. All text pairs are at least 4.5:1.

**Color is never the only signal.** Selection has a 3 px border plus a fill change. A conflict names the broken
rule in words in the status line ("A number repeats, or a sign between two squares is not met.") and shakes the cell.
A solved state shows "Every sign, row and column checks out." Fixed clues are identified by a 3 px ink frame, their accessibility description and the
disabled state, not only by tint. Chevron states differ by shape as well as colour (see §5).

## 3. Typography scale

| Role | Size | Weight | Notes |
| --- | --- | --- | --- |
| Kicker | 16 px | regular | Uppercase, `gold` on `band` |
| Title | 28 px | bold serif (`Georgia`, `Noto Serif`, `serif` fallbacks) | "Every number has its place." on `band` |
| Fixed clue digit | 19 px | bold serif (same family) | Fixed clues only |
| Heading (terrace name) | 16 px | regular | Board title |
| Body / instructions | 16 px | regular | Line height default |
| Button label | 17 px | semi-bold | Min height 54 px |
| Cell digit | 19 px | bold | Editable and fixed |
| Inequality chevrons | ~26 % of cell (≈18 px) | bold stroke 4.5 px, 1 px darker outline | Drawn in the 14 px gap between related cells, not inside cells |
| Status / feedback | 16 px | regular | The 16 px floor (checked by `tests/test_text_size.gd`) |
| Helper (chapter line) | 16 px | regular | `ink_muted` |

Font: system default. Text scales with the system setting; no fixed-height text containers.

## 4. Spacing and layout

- **Layout order (top to bottom):** kicker band and rule line; the heading and the chapter line; the board slab; the progress, inspector and status lines; the digit pad; the utility row (Undo tonal, Erase, Hint, Restart); the navigation row (Previous, Next, Today's board); the journey row (Chapter start, Latest board); Copy this challenge; the daily line; the Reduce motion switch, then Sound, Vibration, Larger text and High contrast; the legend. Switches sit after the daily line, so Previous, Next and Today's board are never pushed below them. 

- Base unit 4 px. Screen margins 16 px left and right; 22 px top, 24 px bottom.
- Vertical rhythm 12 px between blocks, 8 px between buttons in a row.
- Board: 4 × 4 cells at 70 × 70 px minimum with 5 px gaps. Board fits 414 px width with margins.
- Minimum touch target 48 px (controls are 54 px high, cells 70 px).
- The whole column scrolls on short screens; no essential control is shrunk below 48 px.

## 5. Components

- **Board slab:** `stone` panel, 2 px `stone_edge` border, 16 px radius, 14 px inset; the 4 × 4 board sits in it.
- **Board cell (editable):** `surface` fill, 1 px `#B5C3AC` border, radius 12 px. Digit in `ink` only. Each inequality is a
  chevron centred in the gap between its two cells, pointing toward the smaller number. Three states, told apart by
  shape as well as colour: solid `moss` while unknown; solid `success` with a pale centre line when satisfied; a
  dashed `error` stroke when broken (status text still states the conflict).
  Cell tooltips and accessibility descriptions list the relations in words.
  - normal: as above · hover: unchanged fill with border `accent` · pressed: fill `pale` · focus: 3 px
    `focus` ring · disabled (fixed): `surface_alt` fill with a 3 px `ink` frame and a bold serif numeral
    (the heavier tile and the numeral, not the tint, mark a clue against a player digit), not tappable.
- **Board cell (selected):** `pale` fill, 3 px `accent` border.
- **Digit keypad (1 2 3 4):** primary buttons, `accent` fill, `accent_ink` text, radius 12 px,
  `shadow_size` 4 px, `shadow_color` black 12%. Hover `#2E4410`; pressed `#243610`; focus ring 3 px
  `focus`; disabled `pale` fill with `ink_muted` text.
- **Utility row (one row, in this order): Undo, Erase, Hint, Restart.** Undo is the one tonal button: `pale` fill, 1 px `ink` edge, `ink` text, hover `#D0DEB0`, pressed `#C4D49C`, disabled `surface_alt` fill with `ink_muted` text and edge. Erase, Hint and Restart are outlines of the same size: transparent fill, 2 px `ink` edge, `ink` text; hover adds the `pale` fill, pressed `#C4D49C`; disabled 2 px `ink_muted` edge and label. Restart is always last and never next to Undo.
- **Navigation (Previous, Next, Today's board):** one quiet text row, 16 px apart, wrapping at larger text. No fill and no border; `ink_muted` text. Disabled uses `quiet_disabled` `#828468` (3.4:1 on `bg`) with no outline. Next takes the primary style only after a solve.
- **Journey jumps (Chapter start, Latest board):** quiet buttons in a wrapping row under the navigation row, same style. Chapter start goes to the first board of this chapter, or of the chapter before when already there; Latest board goes to the newest unlocked board. Both are disabled on Today's board and when they would not move (`tests/test_journey_jumps.gd`).
- **Copy this challenge:** quiet text on its own line; nothing under the board is a filled bar.
- **Reduce motion switch:** a `CheckButton` labelled "Reduce motion", 48 px high, after the daily line and above the Sound and Vibration switches.
- **Status banner (feedback line):** 16 px text, no fill. The words state the result: a conflict names the broken
  rule (error colour), a solve reads "Every sign, row and column checks out." (success colour). The line is blank
  while the board is open and has nothing to report. Never colour alone.
- **Panels:** the board sits directly on `bg` with no card; cells carry the surface treatment.
  No panel shadow is shipped.

## 6. States

- **Idle:** all editable cells `surface`; no selection highlight until a cell is tapped.
- **Selected:** `pale` fill, 3 px `accent` border; the one-line inspector under the board says which digits can go here ("This square can be 2 or 3.").
- **Related / peer:** the selected cell's screen-reader description lists each inequality touching it, with row and column (no coordinates on screen). Empty cells show no mark.
- **Conflict:** the entered cell shakes; status says "A number repeats, or a sign between two squares is not met."
- **Completed group (row/column):** a gold sweep runs across that group; it stays in its normal fill.
- **Solved:** the sweep runs across all 16 cells, then a burst of 22 soft tiles in `accent`, `success`
  and `surface`; status says "Every sign, row and column checks out."

## 7. Motion system

Timings are the shared module values in `scripts/motion.gd` (copied unchanged from the template).

| Name | Trigger | Duration (ms) | Easing | Property |
| --- | --- | --- | --- | --- |
| press | Tap a cell | 90 | BACK out | `offset_transform_scale` 0.92 → 1 |
| pop | Value placed, erased or changed | 180 | BACK out | `offset_transform_scale` 1.16/0.90 → 1 |
| shake | Entry creates a conflict | 260 | SINE in-out | `offset_transform_position` x ±7 px, damped |
| sweep | Row, column or solved board | 35 stagger / 260 | SINE out, BACK out | `offset_transform_scale` 1.08 → 1, `self_modulate` to gold → white |
| intro | Level load or restart | 16 stagger / 220 | BACK out, CUBIC out | scale 0.86 → 1, y +10 → 0, alpha 0 → 1 |
| slide | Next / Previous level | 280 | CUBIC out | board x ±48 px → 0, alpha |
| celebrate | Solved | ≤ 1100 | CUBIC out | 22 pieces, position and alpha; freed afterward |
| wall | Solved | 900 | SINE in-out | the terrace wall: a gold rail with a dark edge traced clockwise around the board (`wall_progress` 0 → 1); stays while the board is solved |

**Signature moment:** the terrace sweep, a gold brushstroke that runs along the completed line.

## 8. Reduced motion

- Every motion becomes instant: the final state is applied at once, no tween is created.
- The celebration (burst of tiles) is omitted entirely; the sweep and shake are not played.
- The terrace wall appears closed at once (no trace). Undo, Restart and a new board remove it at once in both modes.
- Nothing flashes at any setting. Gold is a tint on the cell, shown and removed without blinking.
- The setting is saved in `user://settings.json` as `{"reduced_motion": true|false}` and applied on launch.
- The game state, status text and keyboard focus behave identically with motion on or off.

## 9. Haptics, accessibility, icon and screenshots

- **Haptics:** light patterns for tap, place, mistakes and solve, each switchable with Vibration; see § Sound and haptics.
- **Sound:** CC0 Kenney clips with a Sound switch; see § Sound and haptics.
- **Accessibility checklist:** every control has a text label and an accessibility name; cells report
  "Fixed clue" or "Editable" with their value; touch targets at least 48 px; contrast pairs listed in §2;
  reduce-motion switch visible on the main screen; no timers; no colour-only cues.
- **Icon:** existing icon (olive ground, gold trim, ivory squares with a moss less-than mark) is kept;
  the in-game palette above is drawn from it. No changes to the icon files.
- **Screenshots (in-engine only):** first board with givens and a selected cell; a completed row
  mid-sweep; the solved terrace.

## 10. QA checklist

1. Every text pair in §2 is at least 4.5:1 (recomputed when a token changes).
2. Reduce motion on: pressing, placing, conflicts, completing a line and solving all finish with the
   final state applied and no running tweens.
3. Reduce motion off: each cell returns to scale 1 and offset 0 within 0.6 s after any action.
4. Undo, Erase and Restart still work during any animation (state is never delayed).
5. Layout at 414 × 896 with no clipped text; the column scrolls rather than squeezes.
6. Focus ring visible on every button and on the reduce-motion switch when reached by keyboard or gamepad.
7. Conflict and solved states identifiable from text alone (turn colour off mentally).
8. Solving a board still unlocks the next level, and progress still saves.

## Sound and haptics

- **Voice:** plucked family, CC0 clips from Kenney's sound library (kenney.nl), filtered and levelled by `tools/store_catalog/sfx.py`; exact clips in `assets/sfx/sources.json`. Mid-range only (high-pass 150 Hz, low-pass 6 kHz), soft attack, quiet peaks; the solve is the loudest moment, the tap the quietest.
- **Events** (fired from `scripts/motion.gd`, so they play even with Reduce motion on):

| Event | Sound | Vibration |
|---|---|---|
| tap | soft rollover tick | 8 ms, light |
| place | light pluck | 14 ms |
| error | soft low cue, never a buzzer | two 22 ms pulses |
| row / region / word complete | gentle rising tone | two short pulses |
| solved | confirmation with a pluck | three pulses, the last strongest |
| next / previous level | quiet sweep | none |

- **Control:** separate **Sound** and **Vibration** switches sit under Reduce motion and are saved on the device (`user://feedback.json`). Both default on. The game is fully playable muted; on iOS the ring/silent switch is respected.

## Promise

Futoshiki Terrace gives an adult who enjoys deduction an untimed 4 × 4 inequality puzzle with one fair answer, and a board that says plainly when a rule is broken, for adults 40+ (primary band to test: 50–64, unverified).

## Core loop

```
read the board: 4 × 4 squares, some numbers fixed, chevrons between related squares
        |
        v
decide: which numbers can still go here, given the row, column and chevrons?
        |
        v
act: tap a square, then 1–4 or Erase; or Hint, Undo, Restart
        |
        v
feedback: a broken chevron turns dashed red and the status line names the broken rule;
          a finished row or column sweeps gold; the inspector lists possible numbers
        |
        v
solve: every row and column holds 1–4 once and every chevron holds  --> sweep, celebration
        |
        v
next: Next (journey), or Today's board (one shared board a day)
```

## Level plan

One hundred authored boards, read from `scripts/level_factory.gd`. Every board is 4 × 4. The rules never change: each row and column uses 1–4 once, and every inequality holds. Each board has one solution (checked by `tests/test_levels.gd`). The boards are generated in play order by `tools/levelgen/futoshiki-terrace.py` (`--write`), so the generator stays the source of truth: the idea schedule and the difficulty curve both follow the board numbers, with no reordering step. The 5 × 5 size is not offered: the rules and the board are fixed at 4 × 4.

**Ideas (one at a time).** `scripts/level_plan.gd` computes the ideas a board uses (`ideas_in`) from its own givens and chevrons; `IDEA_NAMES` describes each. Board 1 uses one idea, a horizontal chevron, with 1–2 fixed numbers and no other clue type. After that, each board adds at most one idea not met before. Each introduced idea is used again on the next two boards (checked by the generator), then combined with earlier ideas.

| Board | New idea | Used again on | What it adds |
| --- | --- | --- | --- |
| 1 (Copper Arch) | `chevron_h` | 2, 3 | a horizontal chevron (a < or > sign between two cells in a row) |
| 2 (Hollow Wren) | `chevron_v` | 3, 4 | a vertical chevron (a < or > sign between two cells in a column) |
| 14 (Silver Weir) | `corner_given` | 15, 16 | a fixed number in a corner square |
| 24 (Crow Bridge) | `few_chevrons` | 25, 26 | five or fewer chevrons on the board |
| 32 (Maple Crossing) | `chain` | 33, 34 | two chevrons in a chain (x < m < z, or x > m > z) |
| 40 (Garnet Yard) | `more_givens` | 41, 42 | three or more fixed numbers |
| 52 (Pebble Lane) | `forced_end` | 53, 54 | a chevron that forces a 1 or a 4 from a neighbouring fixed number |
| 64 (Dapple Lane) | `no_givens` | 65, 66 | no fixed numbers at all |
| 76 (Pippin Lane) | `boxed_cell` | 77, 78 | a middle square with a chevron on all four sides |
| 88 (Hazel Rise) | `many_chevrons` | 89, 90 | ten or more chevrons on the board |

The ten ideas are a horizontal and a vertical chevron, a fixed number in a corner, fewer or more chevrons, a chain of two chevrons, three or more fixed numbers, a chevron that forces a 1 or a 4 from a neighbouring fixed number, no fixed numbers, and a middle square with chevrons on all four sides. The first new idea, a vertical chevron, arrives on board 2: the gentlest step from the core rule, since it is the same sign as the horizontal chevron of board 1, turned to a column. Each new idea arrives within 12 boards of the last (gaps of 8 to 12 from board 2 on), and the last one arrives at board 88, so ideas keep coming to the end. Rules and the solver are unchanged; no new rule was added.

**Difficulty score (solver effort).** `effort(level)` counts the search nodes of a backtracking solver over the whole board: cells in row-major order, digits 1 to 4 tried in order, every try counted (including tries rejected by a given, a repeated digit in the row or column, or an inequality whose other end is already filled). It stops only when the search ends, so it measures effort, not a clue count. `tests/test_breathers.gd` computes the same score in GDScript and prints it. The generator picks, for each board, the unseen candidate whose score is nearest a smooth curve from about 200 (board 1 near 115) to about 3,000 (board 100), so the scores rise with the board number.

**Order rules.** Board 1 is among the 3 easiest: its score is 128, and the other two of the three easiest are boards 9 and 6 (scores 160 and 196). Boards 9, 18, 27, 36, 45, 54, 63, 72, 81, 90 and 99 are breathers: each scores below the average of the 4 boards before it and below the board after it, so each window (8–10, 17–19, …, 98–100) holds one.

**Breathers** (scores from `effort`):

| Breather board | Score | Average of 4 before | Next board (score) |
| --- | --- | --- | --- |
| 9 (Thimble Yard) | 160 | 247 | 10 (Moss Stair, 276) |
| 18 (Plum Garden) | 208 | 306 | 19 (Marble Quay, 320) |
| 27 (Bell Tower) | 256 | 373 | 28 (Juniper Lane, 432) |
| 36 (Iris Terrace) | 336 | 482 | 37 (Ferry Steps, 524) |
| 45 (Ochre Bridge) | 428 | 626 | 46 (Sundial Row, 696) |
| 54 (Orchard Crown) | 544 | 804 | 55 (Willow Court, 844) |
| 63 (Cask Yard) | 696 | 1030 | 64 (Dapple Lane, 1160) |
| 72 (Lilac Steps) | 916 | 1305 | 73 (Marsh Hall, 1404) |
| 81 (Umber Stair) | 1204 | 1555 | 82 (Vale Gate, 1836) |
| 90 (Kettle Green) | 1436 | 2110 | 91 (Sparrow Mill, 2364) |
| 99 (Wagtail Steps) | 1900 | 2677 | 100 (Feather Court, 3012) |

The 100 boards hold 5 boards with 0 givens, 13 with 1, 60 with 2 and 22 with 3. Chevrons range from 4 to 12 per board. Names: 100 names, all distinct (checked by `tests/test_levels.gd`).

## Content runway

Estimates only; no solve time has been measured in play. Minutes per board are assumed from the number of givens: 4 givens 3 min, 3 givens 4 min, 2 givens 6 min, 1 given 8 min, 0 givens 10 min. No board has 4 givens.

| Givens | Boards | Estimated minutes per board (unmeasured) | Subtotal |
| --- | --- | --- | --- |
| 3 | 22 | 4 | 88 min |
| 2 | 60 | 6 | 360 min |
| 1 | 13 | 8 | 104 min |
| 0 | 5 | 10 | 50 min |
| **Total** | **100** | | **602 min ≈ 10.0 hours** |

The checklist target (L7) is 10 hours for a player who plays 15 minutes a day, which is 600 minutes. The runway meets it: 602 minutes is about 0.3 % over. At 15 minutes a day, the 100 boards last about 40 days. Today's board draws from the same 100, so it adds no new content.

## Content pipeline (L8)

`tools/levelgen/futoshiki-terrace.py --fresh SEED [--count N] [--out PATH]` makes N new boards (default 20) from a seed other than the shipped one, with the same builder and checks as the shipped set: one solution (all 576 Latin squares searched), every clue consistent, no duplicate under the eight symmetries or the value complement, and no board equal to a shipped one. It writes nothing under `games/`; `--out` is only written to a path given on the command line. Its final line is `FRESH futoshiki-terrace seed=20261201 made=20 verified=20 shipped_duplicates=0 seconds=2.0`, and it exits 0 only when made = verified = N. Fresh boards are not in the idea schedule and are not shipped without a separate review. Running the generator without `--fresh` writes the same file as before.

## Hints, daily board and badges

- **Hints** (`scripts/hints.gd`, `scripts/hint_log.gd`): a two-press hint. The first press names one step without changing the board: a number that differs from the solution is pointed out first; otherwise the next forced step from `scripts/deduce.gd` is named in plain words: a square where only one number fits (with its reasons: the numbers its row and column already use, and how many neighbours it must be smaller or larger than), a row or column that still needs a number with only one square left for it, or, on the few boards that need it, a "picture a number and follow it" trial. A hint never offers a choice of two numbers. If no deduction applies, the older fewest-options hint is the fallback. The second press on the same board fills that one number through `_set_entry`, so Undo removes it. Hint is disabled once the board is solved. Reveals are counted per board on this device and shown as "Solved with N hints." Journey hints use the board number as their key; daily hints use `Daily.level_key(today)`.
- **Today's board** (`scripts/daily.gd`, `scripts/main.gd` `_toggle_daily`): one board per local date, `Daily.index_for(today, 100)`. Pressing it copies the journey state and plays the daily board in that copy; Previous and Next are disabled. The saved journey, its position and its unlocked boards are never written while the daily board is open. **Back to my boards** returns to the journey board. The label under the button shows `Daily.status_text`, refreshed after each solve. A solve calls `Daily.record_solve`; the streak forgives one missed day.
- **Badges and next goal** (`scripts/milestones.gd`): each journey solve calls `Milestones.record(board number, 100)`, and a new milestone line is added to the solve message. The label under the heading shows the badges earned and the next goal, joined by "  •  ". Badges come at 10 (First Ten), 25 (Quarter Hundred), 50 (Half Hundred), 100 (Full Hundred) and at all 100 boards (Every Board). On the 100th board the solve message shows only Every Board; the badge line lists both. Daily solves do not count toward badges.
- **Undo (G4, closed):** Undo restores the board and the unlocked count, including after the move that solves a journey board, so the next board locks again. Badges already earned stay. `tests/test_undo_fuzz.gd` makes 1,000 random moves, some of which complete a board, and reports how many completed one (50 of 1,000 at the fixed seed; every completing move is checked to raise the unlocked count and be undone).

## Events

The game collects no game-specific event-funnel analytics. Store reports provide installs and crashes; shared first-party telemetry provides monthly active device counts. The events below are named by the checklist (E2); the game does not send any of them.

| Event | Where it happens in code |
| --- | --- |
| First launch | `main.gd` `_ready()`: the save file is absent, so `Progress.load_saved()` returns a fresh state. |
| Level start | `main.gd` `_load_level()`, called on launch, Previous, Next, Today's board and Back to my boards. |
| Level solve | `main.gd` `_set_entry()` calls `_on_solved()` once per solve; the solved branch of `_refresh()` shows the message. |
| Level quit | No hook. The app has no quit handler, and Previous and Next change the board without a separate quit event. |
| Hint | `main.gd` `_hint()`, with the `HintLog.step()` result: nudge, reveal or mistake. |
| Daily play | `main.gd` `_enter_daily()` (start, from `_toggle_daily()`) and the daily branch of `_on_solved()` (solve, `Daily.record_solve`). |

## Test coverage for this QA pass

- `tests/test_daily_flow.gd`: the daily button, the journey and unlocked counts during a daily board, the daily solve, Back to my boards, and the first badge goal.
- `tests/test_level_symmetry.gd`: all 100 boards have distinct keys under the eight rotations and reflections. Digits are not renamed, because the inequalities order them. No duplicates were found.
- `tests/test_level_plan.gd`: the idea schedule. Board 1 has the fewest ideas, each board adds at most one new idea, new ideas arrive at most 12 boards apart, and the last one is at or after board 88. It prints the schedule.
- `tests/test_deduction.gd` (G3): `Deduce.trace` solves all 100 boards from their givens by forced steps only (only one number fits a square; only one square in a row or column for a number), with every step checked against the reference answer. Boards 64 and 98 also need a trial: one number is pictured in a square and only forced steps are followed until some square or line runs out of numbers, which rules it out. A trial never branches into a second guess. The test prints the technique counts.
- `tests/test_hints.gd` (G8): for all 100 boards the first hint is a forced step with no "or" in its text, and pressing Hint alone solves every board within 16 reveals without a mistake hint.
- `tests/test_terrace_wall.gd` (A6, F3, F4): the wall is 0 on unsolved boards, reaches exactly 1 on solve (at once with Reduce motion), and returns to 0 on Undo, Restart and a new board.
- `tests/test_undo_fuzz.gd`: 1,000 random moves on the real scene, each undone, with the full state (entries and unlocked count) compared after every undo. Some moves complete a board, and the test reports how many did.
