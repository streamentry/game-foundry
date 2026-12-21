# Kakuro Compass — design specification (v0.2, upgrade pass)

> **Telemetry:** Configured native releases send minimal first-party usage statistics (such as app opens, sessions and active days) to count monthly active devices (a proxy for MAU). Collection is on by default with a Settings off switch; builds without telemetry configuration, Web exports and forks send nothing. No user content is sent. See [Game Foundry telemetry policy](../../docs/TELEMETRY.md).

## 1. Positioning, promise, signature

Kakuro Compass is a quiet crossing-sums puzzle: the two clues on each white square are always
readable, so the player reasons with the numbers rather than against the screen. The promise is
an honest puzzle, with no hidden answer filled in and no timer, and it respects an adult's
competence. No health, memory or cognitive-benefit claim is made.

- **Three adjectives:** navigable · scholarly · reassuring.
- **Signature interaction:** tap a white cell and its two crossing sums light up as a "compass"
  on the same card, with the digits that can still fit each run. The selected run's peers are
  tinted, so the eye follows the sum, not the grid.
- **Icon link:** the icon is a navy field, cream cells and one gold compass star, with a navy
  clue cell holding cream numerals. The in-game palette reuses that exact family: navy clue
  tiles with cream numerals, cream open cells, and gold as the single warm accent.

## 2. Color tokens

| Token | Hex | Use |
| --- | --- | --- |
| `bg` | `#F2E9D2` | Page background (cream, close to the icon's cells) |
| `surface` | `#FBF6E8` | Open (white) board cells, inspector card |
| `surface_alt` | `#E6D9B8` | Secondary buttons, pale controls |
| `ink` | `#0B1A3B` | Primary text, entered digits, navy focus ring (icon navy) |
| `ink_muted` | `#4B4F63` | Helper text, captions |
| `accent` | `#C9A24B` | Primary button fill, progress glow (icon gold) |
| `accent_ink` | `#0B1A3B` | Text on the accent fill |
| `clue` | `#0E2550` | Non-editable clue tiles (icon navy) |
| `clue_ink` | `#E9C974` | Brass clue sums on the navy tile (about 9:1); v0.3 |
| `board_frame` | `#081733` | Navy board behind the grid, with a brass hairline; v0.3 |
| `selected` | `#F4DE95` | Active cell fill (gold tint), with a 3 px navy border |
| `peer` | `#EDE3C8` | Cells in the selected cell's across or down run |
| `success` | `#2F6B4A` | Solved status text, always with a check mark |
| `error` | `#9C2F2A` | Conflict status text (a plain sentence); the clue tile also shows "!" |
| `focus` | `#0B1A3B` | 3 px focus ring on every control |

**Contrast (WCAG 2.x, computed):**

- `ink` on `bg` 14.17:1; `ink` on `surface` 15.88:1
- `ink_muted` on `surface` 7.49:1
- `accent_ink` on `accent` 7.14:1
- `clue_ink` on `clue` 9.34:1 (brass sums, v0.3; was cream at 12.84:1)
- `error` on `surface` 6.82:1; `success` on `surface` 5.85:1
- `focus` on `surface` 15.88:1 (non-text 3:1 met)

The gold `accent` is never used as a border or icon on cream (2.22:1, below 3:1). State is
never color-only: a selected cell has a thicker border, conflicts say "!" and solved says
"All crossing sums…", and completed runs are announced in text.

## 3. Typography

| Role | Face | Size px | Weight |
| --- | --- | --- | --- |
| Kicker | system sans | 12 | semibold, tracking via caps |
| Title | Literata 700 (OFL, `fonts/`), pinned weight; v0.3 | 29 | bold |
| Heading / inspector title | serif | 17 | bold |
| Body / helper / counters | system sans | 16 | regular |
| Caption / legal line | system sans | 13 | regular |
| Button label | system sans | 17 | semibold |
| Cell digit (entry) | serif | 24 | bold |
| Clue sum in tile | serif | 15 | semibold, two lines |

The serif is a deliberate choice: its numerals echo the icon's "7" and "4" and read as
printed-puzzle, not as default UI.

## 4. Spacing and layout

- Base unit 4 px; section rhythm 10 px; page gutters 16 px horizontal, 17 px top, 25 px bottom.
- Board gap 3 px; cell 69 × 69 logical px on 5×5, 58 × 58 on 6×6 and 50 × 50 on 7×7 boards, on a 414 × 896 base (scroll on short screens).
- Keypad gap 7 px; action row gap 8 px.
- Minimum touch target 48 px; all buttons are 52 px tall.
- Corner radius: 12 px for buttons and panels, 7 px for board cells (cells stay flatter than
  controls so the grid reads as paper).
- Shadows: a 4 px soft shadow under the inspector card only; no shadows on the grid.

## 5. Components

- **Board cell (open):** `surface` fill, 1 px `#A7B3BD`-family hairline border; entered digit in
  `ink` serif. Normal, hover (`#F6F0DE` fill), pressed (`selected`), focus (3 px navy ring),
  disabled not used (open cells are always selectable).
- **Selected cell:** `selected` fill, 3 px navy border.
- **Peer cell:** `peer` fill plus a 2 px `ink_muted` outline (a shape cue, not tint alone); applies to the selected cell's across and down runs.
- **Clue tile (non-editable):** `clue` fill, `clue_ink` text, no border; the sums stacked as
  "↓ n" over "→ n".
- **Keypad digit:** primary style: `accent` fill, `accent_ink` text. Hover `#D9B25E`, pressed
  `#B8903A`, focus 3 px navy ring, disabled `surface_alt` with `ink_muted` text.
- **Secondary button** (Undo, Erase, Restart, Previous, Copy): `surface_alt` fill, `ink` text.
  Hover `#DCCBA6`, pressed `#CDB98E`, focus 3 px navy ring, disabled 45 % opacity.
- **Reduce-motion toggle:** a `CheckButton` labelled "Reduce motion", in the action area, with
  `ink` text and the same focus ring.
- **Inspector card:** `surface`, 12 px radius, 4 px shadow; holds the across, down and both-sums
  lines.
- **Status banner:** the feedback label. Neutral text in `ink_muted`; conflict in `error` as a plain
  sentence; solved in `success` with a check mark.

## 6. States

- **Idle:** first open cell selected, all others `surface`.
- **Selected:** gold tint, thick navy border; inspector shows its runs.
- **Related / peer:** `peer` fill on the cells of the selected across and down runs.
- **Conflict:** every open cell of a run that can no longer be completed gets a 3 px `error`
  border; its clue tile shows "!" after that sum (for example "→16!"); the status line names the
  run and the reason ("Across 16 (row 2): a digit repeats." or "Down 16 (column 3): these digits
  cannot reach 16."); screen-reader names add "conflict". The selected cell shakes once. Logic:
  `Rules.conflicts()` / `Rules.conflict_reason()`.
- **Completed group:** a run whose cells are all filled and sum correctly gets a gold sweep
  across its cells and the status line says "Across N complete" or "Down N complete".
- **Solved:** all runs complete, banner "All crossing sums agree. The puzzle is solved.",
  board sweep, and one celebration burst.

## 6a. Help, undo and settings (run 20261129-2003)

- **Hint** (edit row, `scripts/hints.gd`, pure): selects one square and explains why, never
  enters a digit. Order: conflict first ("Start here: …"), then a square whose crossing sums leave
  one digit, then "only place" (a run needs digit d and only one of its squares can hold d), else
  the square with the fewest choices ("3 or 5"). Forced steps match the reference on all 60 boards
  (`tests/test_hints.gd`); forced steps alone finish 17 of 60 boards, the rest need the "fewest
  choices" nudge, so the hint does not yet trace a full deduction path for every board (G3/G8
  partial).
- **Undo** keeps 50 steps (`scripts/undo_stack.gd`) and re-selects the square it changed.
  **Restart** is undoable: it pushes the board onto the undo stack and says "Board cleared. Undo
  brings your digits back." A 1,000-operation seeded stress test checks entries after every step
  (`tests/test_undo.gd`).
- **Larger text** toggle (beside Reduce motion), saved as `larger_text` in `user://settings.json`
  (older files without the key load as off). Normal / larger px: cell digit 24 / 30, clue 16 / 18,
  body 16 / 19, inspector title 17 / 19, title 29 / 33, keypad 22 / 26, buttons 17 / 19. The 7×7
  board measures ≤ 382 px wide at larger text (`tests/test_settings.gd`).

## 6a-2. Run 20261213-1805 changes

- **"?" Help sheet** (`scripts/help_sheet.gd`): round 48 px button, accessibility name "Help", right end of the header. Three drawn steps, a key (clue tile, "!" conflict mark, selected square with the Compass, finished run) and "Why?" (the last Hint's sentence, or "No hint used on this board yet."). Close returns focus. The rules paragraph, the reduce-motion explanation and the Compass explanation left the play screen; `tests/test_text_budget.gd` counts 104 visible words (ratchet 110; about 165 before). The founder's stricter budget is not yet met.
- **Hints** now add run-combination reasoning (`scripts/hints.gd`): digits in no surviving digit set are eliminated, digits in every set must appear, singles propagate. Forced-only deductions finish 88 of the 120 boards (was 23); every forced digit matches the reference answer (`tests/test_hints.gd`). 32 boards still need the "fewest choices" nudge.
- **High contrast** reuses the shared Display switch (saved in `user://display.json`); the game palette gains >=7:1 tokens and thicker borders when on (`tests/test_contrast.gd`).
- **Solve sweep** (`scripts/solve_glow.gd`): clue groups brighten in turn, at most 600 ms, none under reduced motion.
- **Fit** (`tests/test_fit.gd`): boards 1 and 120 at 375x667 and 414x896, buttons >=44 px, text >=16 px.

## 6b. Level plan and chapters

Six chapters of ten boards (`scripts/chapters.gd`). The heading shows "Chapter n · name • board k
of 10" above the board name. Solving the 10th, 20th … 50th board shows a calm milestone line
("✓ Chapter complete: … is open."); board 60 shows a closing line. No streaks, nothing is lost.

| Chapter | Boards | Grid | Open squares | Designer reading (not player-measured) |
| --- | --- | --- | --- | --- |
| Harbor Mornings | 1–10 | 5×5 (1–8), 6×6 (9–10) | 7–8 | Two-square runs; one crossing at a time. Boards 9–10 introduce the 6×6 frame. |
| Lantern Streets | 11–20 | 6×6 | 8 | Split runs and stepped shapes; read both sums at each crossing. |
| Orchard Rows | 21–30 | 6×6 | 8–10 | Longer runs (3–4 squares); "only place" reasoning starts to matter. |
| Mill and Market | 31–40 | 6×6 (31–32), 7×7 | 10–12 | 7×7 frame introduced at board 33 with familiar density (breather). |
| Ridge and Ferry | 41–50 | 7×7 | 12–13 | Several runs share squares; candidates must be combined. |
| Lighthouse Evenings | 51–60 | 7×7 | 13–18 | Densest boards; board 60 has 18 open squares. |

Ramp evidence is solver-measured (open squares, board size), not player-measured (D3 unknown).
Rest beats (L6) are approximate: the first board of each new grid size (9, 33) keeps the previous
density. No new rule type is added after board 1 (Kakuro has one rule); depth comes from run
length and crossings (G6 partial).

## 6c. Events worth measuring (E2, design intent only)

No game-specific event-funnel analytics code exists and none is added without a privacy review. If store-level or
consented measurement is ever added, these are the events: first launch, board start (index),
board solve (index, hints used), board leave unsolved, hint pressed (kind), restart, undo after
restart, larger text on/off, chapter milestone shown.

## 7. Motion system

Shared timings from `scripts/motion.gd` (unchanged template).

| Name | Trigger | Duration ms | Easing | Property |
| --- | --- | --- | --- | --- |
| press | select a white cell | 90 | back-out | offset scale 0.92 → 1 |
| pop | digit placed, changed or erased | 180 | back-out | offset scale 1.16 × 0.90 → 1 (squash) |
| shake | placement conflicts with a run | 260 | sine in-out | offset position x, damped |
| intro | level load / restart | 16 stagger, 220 | back / cubic out | offset scale 0.86 → 1, y +10 → 0, alpha |
| sweep | a run completes; solved sweeps all | 35 stagger, 260 | sine / back out | offset scale 1.08 → 1, self modulate glow |
| slide | next / previous board | 280 | cubic out | offset x ±48 → 0, alpha |
| celebrate | solved | ≤ 1100 | cubic out | up to 22 soft tiles, then freed |

**Signature moment:** the completed run's gold sweep travels along its cells in reading order,
as if the sum "lights up" on the compass. Solved adds the restrained burst from the centre of
the board; nothing flashes.

## 8. Reduced motion

- Every call becomes instant: `motion.reduced_motion = true` applies the final state
  synchronously, creates no tweens.
- The celebration burst is omitted entirely; solved shows the banner only.
- Conflicts still show the "!" text and the `error` color; no shake.
- The setting persists in `user://settings.json` as `{"reduced_motion": bool}` and applies on
  launch.
- No flashing anywhere (WCAG 2.3.1 is respected; no full-screen or strobing effect exists).

## 9. Haptics, accessibility, icon and screenshots

- **Haptics:** light patterns for tap, place, mistakes and solve, each switchable with Vibration; see § Sound and haptics.
- **Sound:** none shipped.
- **Accessibility checklist:** each cell has a text label with row, column and digit; each clue
  has direction and target; focus rings on every control; keyboard digits and Backspace; no
  timers; contrast figures in section 2; reduce-motion toggle; text sized to 16 px minimum for
  body.
- **Icon:** keep the existing icon; it is the palette reference (navy, cream, gold).
- **Screenshots:** untouched board showing the selected cell and both run inspectors; a
  conflict shot showing "!" text; a completed run with its gold sweep; and the solved board.
  Captured with `tools/store_catalog/capture.gd`.

## 10. QA checklist

1. Each cell is tappable at 48 px or more on a 414 × 896 base, and nothing clips at 320 px width.
2. Focus ring is visible on every control, and the keypad reaches every digit with the keyboard.
3. Every state is readable without color: selected (border), conflict ("!"), solved (text).
4. Reduce motion on: placing a digit shows the final value with no tween; `Motion.running()` is 0.
5. Reduce motion off: a placement returns to rest within about 0.6 s; no offset drift.
6. Undo, erase, restart and board navigation still update state immediately during animation.
7. Solved board: the celebration frees all its pieces and the status line is correct.
8. Existing rule, progress and scene tests stay green.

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

Kakuro Compass gives an adult who enjoys crossing sums a calm, honest puzzle with one fair answer, no timer and no hidden solution, for adults 40+ (primary band to test: 50–64, unverified).

## Core loop

```
read the two sums on a crossing  (clue tiles: ↓ down, → across)
        |
        v
decide: tap a white square  --->  Compass lists the digits still possible
        |                         for its across and down runs
        v
act: type 1–9 (keypad or keyboard), Erase, Undo or Restart
        |
        v
feedback: the digit pops; a run that can no longer work shakes and
          its status line says so; a finished run sweeps gold
        |
        v
solve: every run is complete and correct  --->  banner, sweep, burst
        |
        v
next: Next puzzle (journey), or Today's board (one shared board a day)
```

## Level plan

120 authored boards, read from `scripts/level_factory.gd`. The rules are the sums and "no repeated digit within one run", both on from board 1. The order changes board size, run length and layout, not the rules. `python3 tools/levelgen/kakuro-compass.py --write` builds the list from a fixed seed (about 30 minutes, mostly the 7×7 pool), checks every board (unique solution, distinct under the 8 symmetries) and checks the plan. `tests/test_level_plan.gd` walks the list again and prints the schedule.

**Ideas.** `scripts/level_plan.gd` (`ideas_in`, mirrored by `idea_tags()` in the generator) tags each board from its mask and runs. Two-square and three-square runs are one idea: a 5×5 board never has only two-square runs, so the two cannot arrive apart.

| Board | New idea | What it means |
| --- | --- | --- |
| 1 | short | Two- and three-square runs. The core rule on the smallest board. |
| 2 | forced_pair | A two-square run whose sum fixes both digits (3 is 1 and 2). |
| 4 | forced_long | A run of three or more squares whose sum fixes its digits (6 is 1, 2 and 3). |
| 11 | cross_force | A square whose across and down runs leave it only one digit. |
| 22 | size6 | 6×6 boards. |
| 33 | run4 | Four-square runs. |
| 44 | sparse | At most half the inner squares open. |
| 55 | big_sum | A run sum of 30 or more. |
| 66 | dense | At least 60 percent of the inner squares open. |
| 77 | size7 | 7×7 boards. |
| 88 | run5 | Five-square runs. |
| 98 | crowded | 11 or more clue runs. |
| 108 | double_cross | Two squares whose across and down runs each leave one digit. |

- **Introduce → test → combine (L5):** board 1 uses the core idea only. Each board adds at most one idea. Every introduced idea is used again within the next three boards (checked on the built list), and later boards combine them.
- **Gaps (G6):** introductions come 1, 2, 7, then 11 boards apart, then 10. No gap exceeds 12. The last one is board 108 (N − 12).
- **Sizes:** 5×5 for 27 boards (boards 1–21, 27, 36, 54, 63, 108, 117; 7–8 open squares, longest run 3); 6×6 for 53 boards (8–12 open squares, longest run 2–4); 7×7 for 40 boards (12–18 open squares, longest run 2–5). Board 1 (Amber gate) has the lowest score (15086); no board is easier than it.
- **Difficulty score** (`tools/levelgen/kakuro-compass.py`, `difficulty()`; checked in `tests/test_breathers.gd`): `1000 × (open squares + links) + 10 × longest run + total of clue targets`, where links = the sum over runs of (run length − 1). The first term is the main one.
- **Breathers (L6):** boards 9, 18, 27, …, 117 (every ninth board, 13 in all). Each has a score below the average of the four boards before it and below the board after it. Board: own score < average of the four before. 9: 15086 < 16612; 18: 15088 < 17362; 27: 15090 < 19142; 36: 15094 < 19902; 45: 16074 < 19646; 54: 15096 < 20134; 63: 15100 < 20125; 72: 16078 < 26647; 81: 16094 < 32174; 90: 16110 < 32172; 99: 24154 < 34717; 108: 15096 < 36466; 117: 15100 < 34470. Eight breathers are 5×5 boards, four are 6×6 and one (99) is 7×7. The score trends upward across the list, with small local dips between breathers where a layout of the same size is easier than the one before it.
- **Order:** the list is built by `tools/levelgen/kakuro-compass.py`. A greedy pass picks each board from a seeded pool of unique layouts; a seeded retry is used only if a check fails.
- **Names:** 120 names, each distinct (checked in `tests/test_levels.gd`), drawn from everyday places and seasons.

## Content runway

Estimates only; no solve time has been measured in play.

| Board size | Boards | Estimated minutes per board (unmeasured) | Subtotal |
| --- | --- | --- | --- |
| 5×5 | 27 | 3 | 81 min |
| 6×6 | 53 | 5 | 265 min |
| 7×7 | 40 | 7 | 280 min |
| **Total** | **120** | | **626 min ≈ 10.4 hours** |

The checklist target (L7) is 10 hours for a player who plays 15 minutes a day, which is 600 minutes. **The runway meets the target** with 26 minutes to spare on these estimates. At 15 minutes a day, the 120 boards last about 42 days. Today's board draws from the same 120, so it adds no new content.

**Content pipeline (L8).** `python3 tools/levelgen/kakuro-compass.py --fresh SEED [--count 20] [--out PATH]` makes new boards from another seed. It uses the same pool builder and checks as the shipped boards (unique solution, rules, distinct under the 8 symmetries), rejects any layout equal to a shipped board, and writes nothing under `games/`. It does not follow the idea schedule or breather rule, and it adds no new hand-written content. The last line reads `FRESH kakuro-compass seed=SEED made=N verified=N shipped_duplicates=0 seconds=T`; the exit code is 0 only when made equals verified equals N. Example: seed 7 gave `made=20 verified=20 shipped_duplicates=0 seconds=11.7`. Without `--fresh` the command is unchanged and writes the same 120 boards.

## Hints, daily board and badges

- **Hints** (`scripts/hints.gd`, `scripts/hint_log.gd`): a two-press hint. Press one shows a mistake (a wrong digit is named, the board does not change), or else the run to look at (its target and row or column), or, on a second press of the same board, fills one correct square through the normal move path, so Undo removes it. Hint is disabled once the board is solved. Reveals are counted per board on this device and shown as "Solved with N hints." Journey hints use the board number as their key; daily hints use `Daily.level_key(today)`.
- **Today's board** (`scripts/daily.gd`, `scripts/main.gd` `_toggle_daily`): one board per local date, `Daily.index_for(today, 120)`. Pressing it copies the journey state, plays the daily board in that copy, and disables Previous and Next. Only the copy changes; the saved journey, its position and its unlocked boards are never written while the daily board is open. Pressing **Back to my boards** returns to the journey board. The label under the button shows `Daily.status_text`, refreshed after each solve. A solve calls `Daily.record_solve`; the streak forgives one missed day.
- **Badges and next goal** (`scripts/milestones.gd`): each journey solve calls `Milestones.record(board number, 120)`; a new milestone line is added to the solve message. A line under the heading shows the badges earned and the next goal, joined by "  •  ". Badges come at 10 (First Ten), 25 (Quarter Hundred), 50 (Half Hundred) and at all 120 boards (Every Board). Daily solves do not count toward badges. The checklist's 100-board milestone is not a badge in this build; Every Board is at 120.

## Events

The game collects no game-specific event-funnel analytics. Store reports provide installs and crashes; shared first-party telemetry provides monthly active device counts. The events below are named by the checklist (E2); the game does not send any of them.

| Event | Where it happens in code |
| --- | --- |
| First launch | `main.gd` `_ready()`: the save file is absent, so `Progress.load_saved()` returns a fresh state. |
| Level start | `main.gd` `_load_level()`, called on launch, Previous, Next, Today's board and Back to my boards. |
| Level solve | `main.gd` `_set_entry()` when `_on_solved()` runs (once per solve); the solved branch of `_refresh()`. |
| Level quit | No hook. The app has no quit handler, and Previous and Next change the board without a separate quit event. |
| Hint | `main.gd` `_hint()`, with the `HintLog.step()` result: nudge, reveal or mistake. |
| Daily play | `main.gd` `_enter_daily()` (start) and the daily branch of `_on_solved()` (solve, `Daily.record_solve`). |
