# Skyline Steps — design system (v0.2, upgrade pass)

> **Telemetry:** Configured native releases send minimal first-party usage statistics (such as app opens, sessions and active days) to count monthly active devices (a proxy for MAU). Collection is on by default with a Settings off switch; builds without telemetry configuration, Web exports and forks send nothing. No user content is sent. See [Game Foundry telemetry policy](../../docs/TELEMETRY.md).

## 1. Positioning and emotional promise

A quiet street-level puzzle: the player reads a city from every side and places each height
once per row and column. The promise is calm agency. Every move answers immediately, errors
are explained in words, and nothing hurries the player. No timer, guilt-based streak, ad, login
or health claim. Today's board keeps a forgiving day streak (see Hints, daily board and badges). Accessible to adults 40+ by clear contrast, large targets and adjustable motion, not by
simplified or "senior" styling.

**Three adjectives:** architectural · spacious · legible.

**Signature interaction:** placing a height gives a small squash-and-settle pop on that one
square. Completing a row or column makes its squares glow in a single wave from left to right,
so the player sees which sight line is now settled.

## 2. Colour tokens

Palette taken from the app icon (night navy, amber and orange towers, cream sign): the
family and mood carry across icon, board and buttons.

| Token | Hex | Use |
| --- | --- | --- |
| `bg` | `#FAF4E8` | Screen paper (cream, from the icon sign) |
| `surface` | `#FFFDF7` | Editable squares, secondary buttons |
| `surface_alt` | `#EFE5CF` | Given (fixed) squares |
| `peer` | `#F5EDDB` | Row and column of the selected square |
| `selected` | `#FBD6A0` | Open (next) board tile on the city map |
| `height_1` | `#FFF6E2` | Filled square, height 1 (lightest tint) |
| `height_2` | `#F6D9A8` | Filled square, height 2 (icon amber) |
| `height_3` | `#EE8E45` | Filled square, height 3 (icon orange) |
| `height_4` | `#1E2847` | Filled square, height 4 (night navy; digit in `bg`) |
| `dusk` | `#2B3560` | Frame behind the board: clue numbers sit on it |
| `dusk_far` | `#3A4670` | Sky of the skyline band above the board |
| `ink` | `#1E2847` | Numbers, clues, headings (icon night navy) |
| `ink_muted` | `#555C73` | Eyebrow, help text, control outlines |
| `accent` | `#EE8E45` | Primary buttons (icon tower orange) |
| `accent_ink` | `#1E2847` | Text on accent |
| `success` | `#2E6F4E` | Solved message (always with text) |
| `error` | `#A8322A` | Conflict message (always with text) |
| `focus` | `#1E2847` | 3 px focus ring |

Contrast (WCAG 2.2, computed):

- `height_2` on `dusk` 8.65:1; `ink` on `selected` 10.50:1; `ink` on `bg` 13.22:1; `ink` on `surface` 14.24:1; `ink` on `surface_alt` 11.57:1;
  `ink` on `peer` 12.43:1; `ink` on `height_1` 13.47:1; `ink` on `height_2` 10.63:1; `ink` on `height_3` 5.93:1;
  `bg` on `height_4` 13.22:1; `bg` (clue numbers) on `dusk` 10.76:1; `bg` on `dusk_far` 8.37:1.
- Height is also a shape cue by lightness: the four tints run light to dark, so grayscale keeps the order.
- `accent_ink` on `accent` 5.93:1
- `error` on `surface` 6.54:1; `success` on `surface` 5.90:1
- `ink_muted` on `bg` 6.06:1
- Non-text: `accent` alone on `bg` is 2.23:1, so every button also has a 1 px `ink_muted`
  outline (6.06:1 on `bg`), and the focus ring is `ink` (13.22:1).

**State is never colour-only.** Selected = fill + thick border + accessibility label
"selected"; given = fill + "given" label + disabled; conflict = red text that begins with the
rule sentence; solved = green text with the word "Complete.".

## 3. Typography (px, system font)

| Role | Size | Weight | Notes |
| --- | --- | --- | --- |
| Eyebrow | 12 | regular | caps, `ink_muted` |
| Title | 27 | regular | "See the city from every side." |
| Heading | 16 | regular | puzzle name line |
| Body / status | 15 | regular | rules text, feedback, progress |
| Button | 17 | regular | digits and actions |
| Clue | 18 | regular | edge counts |
| Cell digit | 23 | regular | entries; empty cells have no glyph |
| Help | 13 | regular | footnote, `ink_muted` |
| Reduce-motion toggle | 16 | regular | |

Text grows with the layout (autowrap); the screen scrolls vertically rather than shrinking type.

## 4. Spacing and layout

- Base unit 4 px. Screen margins 17 px left/right, 21 px top, 22 px bottom.
- Column rhythm 12 px. Board gutters 3 px. Digit-pad gutters 7 px. Action row gutters 8 px.
- Minimum touch target 48 px. Clue cells and grid cells are 50 × 50; buttons are 54 px tall;
  the reduce-motion toggle is 48 px tall.
- Layout tested at 414 × 896 (portrait, the project's base size).

## 5. Components

- **Board cell (editable):** `surface` fill when empty, with a faint drawn dot grid (`ink` at 30 %), 1 px `ink_muted` border, 12 px radius, no shadow. A filled cell takes its height tint (`height_1` to `height_4`). States below.
- **Given cell:** `surface_alt`, disabled (cannot be tapped), ink digit.
- **Clue cell:** no fill of its own; it sits on the `dusk` frame with a `bg` 18 px number or dash.
- **Skyline band:** a 28 px strip above the grid, `dusk_far` sky with ink building silhouettes and a few `height_2` lit windows. It is drawn only and carries no text.
- **Digit pad / primary button:** `accent` fill, `accent_ink` text, 12 px radius, 3 px shadow
  at 18% ink. Hover +5% lightness; pressed −8% lightness, no shadow, 2 px border; focus 3 px
  `ink` ring; disabled = flat fill, no shadow.
- **Undo (tonal):** the one tonal utility button: `surface_alt` fill, 1 px `ink_muted` border, `ink` text, no shadow; hover lightens the fill, pressed darkens it.
- **Secondary button (Erase, Hint, Restart):** no fill at rest, a 2 px
  `ink_muted` outline, `ink` text, no shadow; hover `surface`, pressed `surface_alt`. The utility row reads Undo, Erase, Hint, Restart (Restart last).
- **Navigation (Previous, Next puzzle, Today's board) and Copy this challenge:** a quiet text row, no fill or border,
  `ink_muted` text, 54 px tall. Next takes the primary style only once the board is solved.
- **Layout order (one screen, one primary group):** headline and rules once; a meta line
  ("Chapter 1 of 10 · First Light  •  9 more boards to the First Ten badge.", muted); the board;
  progress count and one status line; the digit pad (the only filled group before a solve);
  the outline action row; the quiet navigation row; today's status; the City map button (journey only)
  and Copy, both in the same quiet style; Reduce motion, Sound, Vibration. The footnote on how to read clues shows on the first journey board only.
- **Panel:** the screen itself is the only panel; no nested cards.
- **Status banner:** the feedback line under the board, 16 px; colour changes with the message
  (`ink` idle, `error` for a conflict, `success` for solved), text always carries the meaning. Idle
  shows nothing, or "Blank edge clues are unused." only when a blank clue exists (the rule is
  already on screen, so it is not repeated).

## 6. States

| State | Visual | Text / label |
| --- | --- | --- |
| Idle | `surface` | faint drawn dot grid, no text |
| Selected | the height tint (or `peer` if empty), 3 px `ink` border | label ends ", selected" |
| Peer | empty cells use `peer`; filled cells keep their height tint; 2 px `ink_muted` outline on the row and column | label ends ", same row or column as selected" |
| Given | `surface_alt`, disabled, 2 px ink outline | label ends ", given" |
| Conflict | error text; selected square shakes once when a conflict first appears | rule sentence |
| Completed line | transient glow wave on that line only (no persistent mark) | none |
| Solved | green text, celebration burst (≤ 22 pieces, ≤ 1.1 s) | "Complete." |

## 7. Motion system

Shared module timings from `scripts/motion.gd` (unchanged template):

| Name | Trigger | Duration | Easing | Property |
| --- | --- | --- | --- | --- |
| press | tap a square | 90 ms | BACK out | `offset_transform_scale` 0.92 → 1 |
| pop | value placed or erased (no line completed) | 180 ms | BACK out | `offset_transform_scale` 1.16/0.90 → 1 |
| shake | conflict first appears, on selected square | 260 ms | SINE in-out | `offset_transform_position` x, damped |
| sweep | row or column newly full and matching its clues; 35 ms stagger per square | 260 ms | SINE out, BACK out | `offset_transform_scale` 1.08 → 1 plus `self_modulate` glow → white |
| stagger_in | level load, restart; 16 ms stagger (max 420 ms) | 220 ms | BACK / CUBIC out | scale 0.86 → 1, y +10 → 0, alpha |
| slide_swap | next / previous puzzle | 280 ms | CUBIC out | x ±48 → 0, alpha |
| celebrate | solved; 22 pieces | ≤ 1100 ms | CUBIC out | position, rotation, alpha; pieces freed |

**Signature moment:** the completed-line wave. Solving the whole board adds the celebration
burst on the board's centre and sweeps all squares in reading order. The burst uses only
`ACCENT`, `SUCCESS` and `SURFACE` on pieces that never flash.

Game state never waits on motion: the entry is applied before any tween starts.

## 8. Reduced motion

- A visible "Reduce motion" switch sits under "Copy this challenge". Its value is stored in
  `user://settings.json` as `{"reduced_motion": bool}` and applied on load and on every toggle.
- With it on, every motion call applies the rest state synchronously. Stagger, slide, pop,
  shake and sweep create no tweens. The solved celebration is omitted entirely.
- Nothing flashes. Glow is a tint that returns to white. No strobing at any setting.
- Limitation: a tween already running when the switch flips finishes its ≤ 1.1 s course.

## 9. Haptics, accessibility, icon and screenshots

- **Haptics:** light patterns for tap, place, mistakes and solve, each switchable with Vibration; see § Sound and haptics.
  it; off by default and never the only cue.
- **Accessibility checklist:** every square has a label with row, column, value and
  given/selected state; focus ring on every control; non-colour explanations for every status;
  tap targets ≥ 48 px; reduce-motion switch; text wraps rather than clipping.
- **Icon:** keep the existing icon (navy night, four amber and orange towers, cream sign with
  the number 4). Do not change it; the palette above is drawn from it.
- **Screenshot brief:** top/side clues with three squares entered; a conflict explained in
  red text; a completed row glowing; the solved state with "Complete.". Capture at 414 × 896.

## 10. QA checklist

1. Each square at 414 × 896 is ≥ 48 px and no label clips on the digit pad or action rows.
2. Every control shows the focus ring when reached by keyboard.
3. Conflict and solved messages can be read with colour removed (text is present).
4. Reduce motion on: placing a height, undo, restart, next puzzle and solving all finish
   instantly with no tween left running.
5. Reduce motion off: each motion ends at exactly rest (scale 1, position 0, alpha 1).
6. Undo and Restart restore entries exactly; progress unlocks as before.
7. Nothing animates more than once per action; no flashing.
8. Real iOS/Android phone check of contrast, touch and text size is still pending and
   unverified for the 40+ audience.

## City map, clue marks and messages (2026-12-06 improve run; not player-validated)

- **City map.** The "City map" button (journey only; disabled in today's board) opens a full-screen overlay with one chapter of ten boards (5 columns, tiles 64 x 96 px, text 16 px). Each tile says its state in words: "Solved", "Open" or "Locked". Locked tiles are disabled. Tapping an unlocked tile jumps the journey to that board; Close and browsing chapters never change the saved place. State comes from the save's `unlocked` count plus the milestones solved set (`scripts/city_map.gd`).
- **Skyline thumbnails.** A solved tile shows a 4 x 4 bar picture of its finished board (`scripts/skyline_thumb.gd`; bars `ink`, height-4 towers `accent`, on `surface_alt`). Open and locked tiles show none, so nothing is spoiled. No motion.
- **Matched clue marks.** When a full, repeat-free row or column satisfies a clue, the clue number is wrapped in brackets, for example `[3]`, and tinted `height_2` amber (8.65:1 on `dusk`; `success` would be 1.97:1 there). The bracket is the cue, colour is secondary. A full line that is wrong gets no mark. Every clue has a spoken name ("Clue: 3 buildings visible from the top of column 2, matched").
- **Specific messages.** The conflict text names the line and the reason: "Row 2 has two 3s. Each height appears once in a row." or "Row 2 shows 2 buildings from the left, but its clue says 3." (`Rules.conflict_detail`).
- **Evidence.** `tests/test_hint_trace.gd` replays hints over all 100 boards and prints the forced/narrowed trace; `tests/test_design_tokens.gd` keeps the colour table in this file equal to the code and checks the contrast pairs.
- **Unverified:** the map and marks have not been seen on a device or at Larger text; tile text may be tight below 375 px wide.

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

Adults 40+ get a calm, untimed 4x4 skyline puzzle they can finish at their own pace, with one
new board each day, and nothing to buy (primary band to test: 50–64, unverified).

## Core loop

```
read the edge clues and any given heights
        |
        v
decide: tap an empty square (_select) ---------------+
        |                                             |
        v                                             |
act: tap a height 1-4 (_enter), Erase (0),            |
     Undo, Restart, or Hint (_hint)                   |
        |                                             |
        v                                             |
feedback: status line, pop/shake on a conflict,       |
     sweep when a row or column settles               |
        |                                             |
        v                                             |
solve: every height and clue matches -> "Complete."   |
        |                                             |
        v                                             |
next: Next puzzle (_next), or Today's board  <--------+
     (_toggle_daily); the journey stays where it was
```

## Level plan

All 100 journey boards are 4x4 (`scripts/level_factory.gd`, `COUNT = 100`). Every board has exactly
one solution: `tools/levelgen/skyline-steps.py` counts solutions exactly over all 576 Latin squares of
order 4 and writes the boards (`--write`). `tests/test_levels.gd` checks the names and solution
uniqueness, `tests/test_level_symmetry.gd` checks that no two boards are the same under rotation or
reflection, and `tests/test_level_plan.gd` checks the idea schedule below.

**Core (board 1, no ideas):** all 16 edge clues, clue values 1, 2 and 3 only, and no givens. Clue 1
and clue 3 are core, not ideas: no full-clue board without givens has a unique solution unless it uses
both, so they appear on nearly every board. A clue of 4 forces a 1 on the opposite edge of its line
when all edges are shown, so the 1-4 opposite pair is part of the clue-4 idea rather than a separate one.

**Idea schedule (QA L5):** `ideas_in()` in `scripts/level_plan.gd` computes each board's ideas from its
data. Each idea is introduced on one board, used again on the next two boards, then mixed with earlier
ideas. No board adds more than one idea. The gap between introductions is 11 boards and the last idea
falls on board 90 (at or after board 88).

| Board | Idea introduced | What the player meets |
| --- | --- | --- |
| 2 | `clue4` | A clue of 4: the whole line shows, with a 1 on the far edge |
| 13 | `given` | The first given height |
| 24 | `clue2_next` | A clue of 2 with a given in its first two squares |
| 35 | `sparse` | Some edge clues left blank (board 35 has 14 clues) |
| 46 | `given_mid` | A given height in the centre 2x2 |
| 57 | `givens2` | Two given heights |
| 68 | `given_corner` | A given height in a corner square |
| 79 | `givens3` | Three given heights |
| 90 | `empty_side` | One whole edge with no clues |

Nine ideas for 100 boards is one fewer than the N/10 target. The tenth candidate, a 5x5 board, is not
built: `rules.gd`, `level_factory.gd`, the save format and the 4x4 grid in `main.gd` are fixed to 4x4.
Two near-universal features were not counted as ideas: clue 1 and clue 3 (see Core above) and the
no-givens board (board 1 and most of boards 1-12 already have none).

**Breathers (QA L6):** boards 9, 18, 27, 36, 45, 54, 63, 72, 81, 90 and 99 are breathers. Solver effort
is the number of legal partial placements in a row-major backtracking search over the whole board (no
early stop). A placement is legal when it repeats no height in its row or column, matches a given, and,
when it completes a sight line, the visible count equals that clue. Breather scores: 9 = 82, 18 = 115,
27 = 147, 36 = 188, 45 = 240, 54 = 307, 63 = 392, 72 = 499, 81 = 591, 90 = 814, 99 = 1138. Each is below
the mean of the four boards before it and below the board after it. Board 1 scores 121 and is the third
easiest board. The formula is `difficulty()` in `tools/levelgen/skyline-steps.py`;
`tests/test_breathers.gd` recomputes the same counts in GDScript, with windows that run to board 100.
Between breathers the difficulty rises gently (a geometric target, from 120 at board 1 to about 1800 at
board 100). The largest board in the set scores 2241.

**Names:** 100 names, all distinct (checked by `tests/test_levels.gd`).

## Content runway

- Journey boards: 100. The daily board draws from the same 100, so it adds no new boards.
- Estimate: about 6 minutes per board. **Unmeasured**; based on 6-16 clues on a 4x4 grid.
- 100 boards x 6 min = 600 min, about **10 hours**. This meets the 10-hour target (15 min per day).

## Hints, daily board and badges

- **Hints** (`scripts/hints.gd`, `scripts/hint_log.gd`): free and unlimited. The first press
  is a nudge: a wrong height is named and pulsed, otherwise the empty square with the fewest
  possible heights is highlighted with a sentence explaining why. A second press on the same
  board fills in that one square through the normal move path, so Undo works. Reveals are
  counted per board on this device and shown on the solve message ("Solved with N hints.").
  They are never scored or penalised.
- **Today's board** (`scripts/daily.gd`): `Daily.index_for(today, 100)` picks the same board for
  everyone on a date. The button sits under Previous/Next and reads "Back to my boards" while
  open. Opening it does not change the journey level, unlocks or badges. Today's entries are
  kept in memory for the day only: they are not saved, so a relaunch starts today's board blank.
  The label shows `Daily.status_text`. A solve calls `Daily.record_solve`.
- **Streak**: the forgiving day streak from `Daily`. One missed day keeps it; two or more
  start a new one. The label mentions it only from a 2-day streak. No countdown or guilt text.
- **Badges** (`scripts/milestones.gd`): each new journey solve calls `Milestones.record`.
  Badges at 10 (First Ten), 25 (Quarter Hundred), 50 (Half Hundred), 100 (Full Hundred) and all boards (Every Board); at 100 boards the Every Board message replaces the Full Hundred message on the same solve (shared `milestones.gd`).
  The heading shows `Milestones.badges_text` and `Milestones.next_text` joined by "  •  ".
  Daily solves do not count towards badges.

## Events

No game-specific event-funnel analytics are collected. Store reports provide installs and crashes; shared first-party telemetry provides monthly active device counts.
The game has no event system, so nothing below is sent anywhere. Each moment is marked where it
happens in code:

| Event | Where it happens |
| --- | --- |
| First launch | `scripts/main.gd` `_ready()`; `Progress.load_saved()` returns a fresh state when no save exists (`scripts/progress.gd`). |
| Level start | `scripts/main.gd` `_load_level()`, called from `_ready`, `_next`, `_previous` and `_toggle_daily`. |
| Level solve | `scripts/main.gd` `_set_entry()` when `solved_now` is true, which calls `_record_solve()` (`Milestones.record` for the journey, `Daily.record_solve` for today's board). |
| Level quit | No quit action exists in the game. The last save happens in `_save()` after each move. |
| Hint | `scripts/main.gd` `_hint()`; `HintLog.step` returns "nudge" or "reveal", and a reveal is counted by `HintLog.add`. |
| Daily play | `scripts/main.gd` `_toggle_daily()` when today's board opens; the solve is in `_record_solve()`. |

## Content pipeline (L8)

`python3 tools/levelgen/skyline-steps.py --fresh 777 --count 20` makes 20 new boards from seed 777 with the
generator's own enumeration of all 576 Latin squares and its exact uniqueness check. Boards equal to a
shipped board are rejected, nothing is written under `games/`, and `--out PATH` writes JSON only to a path the
caller gives. The fresh boards have no names: all 100 shipped names are in use, so each fresh board needs a
hand-written name before the game can show it. The last line of the run is
`FRESH skyline-steps seed=777 made=20 verified=20 shipped_duplicates=0 seconds=0.1`; the exit code is 0 only
when made == verified == count. The default run (no `--fresh`) still prints the same FIXTURES block.
