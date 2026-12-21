# Battleship Harbor — design system (v0.2, store-catalog upgrade)

> **Telemetry:** Configured native releases send minimal first-party usage statistics (such as app opens, sessions and active days) to count monthly active installs (a proxy for MAU). Collection is on by default with a Settings off switch; builds without telemetry configuration, Web exports and forks send nothing. No user content is sent. See [Game Foundry telemetry policy](../../docs/TELEMETRY.md).

## 1. Positioning and emotional promise

A quiet fleet-logic chart for a player who likes exact rules and a calm pace. The emotional promise is "the harbor is making sense": each ship you place is a clear, reversible decision, and a finished row or column reads as a small, satisfying settle, not a reward for speed. No timer, no streak, no health or cognition claims, and no age stereotypes.

**Three adjectives:** nautical · exact · unhurried.

**Signature interaction:** the chart. Ship marks sit on a navy grid that mirrors the app icon's chart. Placing a ship pops its navy hull; completing a row or column sweeps a soft mint wave across that line and its counter; solving the chart sends a short, restrained burst of harbor-coloured tiles from the board's centre.

## 2. Color tokens

| Token | Hex | Use |
| --- | --- | --- |
| `bg` | `#EEF4F6` | Page background (pale sea mist) |
| `surface` | `#FFFFFF` | Empty editable square, cards |
| `surface_alt` | `#DCE8ED` | Water note square, disabled water given |
| `chart` | `#0B2545` | Chart frame and grid gaps (same navy as icon background) |
| `ink` | `#0B2545` | Body text, headings, numbered clues on `bg`; ship hull (solid, no deck line) |
| `ink_muted` | `#3D5A73` | Captions, helper copy |
| `clue` | `#EEF4F6` | Row and column totals drawn on `chart` |
| `accent` | `#1F5F8B` | Primary buttons (white label), progress eyebrow |
| `accent_ink` | `#FFFFFF` | Text on `accent` |
| `success` | `#2E6F5E` | Solved banner text |
| `error` | `#B3372F` | Rule-violation text |
| `focus` | `#0B2545` | 3 px focus ring on controls over `bg` |
| `focus_chart` | `#F2C879` | 3 px focus ring on squares over `chart` (warm amber) |
| `mint` | `#6BBFBB` | Completion sweep glow, decorative rule |
| `border` | `#6F8799` | 1 px outline of buttons and other unselected controls (swapped for the amber `focus_chart` when active) |

**WCAG 2.x contrast (computed):**

| Pair | Ratio | Result |
| --- | --- | --- |
| `ink` on `surface` | 15.39:1 | AAA |
| `ink` on `bg` | 13.85:1 | AAA |
| `ink` on `surface_alt` | 12.32:1 | AAA |
| `accent_ink` on `accent` | 6.84:1 | AA |
| `error` on `surface` | 5.99:1 | AA |
| `error` on `bg` | 5.40:1 | AA |
| `success` on `surface` | 5.91:1 | AA |
| `clue` on `chart` | 13.85:1 | AAA |
| `focus` on `bg` (non-text) | 13.85:1 | exceeds 3:1 |
| `focus_chart` on `chart` (non-text) | 9.75:1 | exceeds 3:1 |

**State is never colour-only.** A ship is a solid navy hull: rounded caps on the two ends of the ship and a plain block through the squares between (a one-square ship is a rounded block), with no line across it, so a ship reads as one object and never as a minus sign. A water note is a drawn wave mark on the pale square; an empty square is plain. The words "SHIP", "WATER" and "EMPTY" live only in the accessibility names. A completed line gets a drawn check and filled pips; errors are written in words ("Row 2 has too many ship cells"); a solved board says "Fleet found". The mint glow is an extra cue, never the only one.

## 3. Typography scale

System font (no bundled font, so the layout stays legible at 414 × 896 and under Dynamic Type-equivalent sizing).

| Role | Size | Weight | Color |
| --- | --- | --- | --- |
| Eyebrow (`BATTLESHIP HARBOR / FLEET LOGIC`) | 16 px | bold | `accent` |
| Title (`Find the hidden fleet.`) | 28 px | bold | `ink` |
| Heading (puzzle name line) | 16 px | semibold | `ink` |
| Body / rule text | 16 px | regular | `ink` |
| Caption / helper | 16 px | regular | `ink_muted` |
| Button label | 16 px | semibold | per button |
| Row/column clue (target number) | 20 px | bold | `clue` |

## 4. Spacing and layout

- **Layout order (top to bottom):** kicker, title and rule paragraph; the heading, then the chapter line and the badge goal as two muted lines; the board; the progress, harbors-found and status lines; the help line on board 1 only; the action row (Undo tonal, Hint, Restart); the navigation row (Previous, Next puzzle, Today's board); Copy this challenge; the daily line; the Reduce motion switch, then Sound, Vibration, Larger text and High contrast; the footer note. Switches sit after the daily line, so Previous, Next and Today's board are never pushed below them. 

- Base unit **4 px**; rhythm between blocks **12 px**; page gutters **16 px** left and right, 20 px top, 24 px bottom.
- Cell grid gap **4 px** on the navy chart frame; chart frame padding **10 px**, corner radius **16 px**.
- Minimum touch target **48 px**; cells are **53 × 53 px**; buttons **54 px** tall.
- The page scrolls vertically on short screens; no control shrinks below its minimum.
- Safe area: content stays inside the scroll container's margins on notched phones.

## 5. Components

- **Board cell (ship / water / empty):** rounded 16 px. Empty = `surface`; water = `surface_alt` with a drawn wave mark; ship = `surface` with a solid `ink` hull drawn over it (`scripts/cell_art.gd`). Clue cells draw the total on the navy chart, not in a cell.
- **Given cell:** disabled, same fill as its state, labelled, never editable. Stays fully legible (no opacity fade).
- **Row/column clue:** the target number alone, `clue` text on `chart`. Under it, one pip per ship cell the line needs: filled when placed, hollow while missing. A met line gets a drawn check in its corner (`scripts/main.gd` `_draw_clue`), so met and unmet differ by shape in grayscale. No slash, no fraction.
- **Primary button** (Next puzzle, only after a solve): `accent` fill, `white` label, radius 12, raised shadow. The board has no input pad, so the filled control is Next once the fleet is found; before that, Next is quiet navigation and nothing below the board is filled.
  - normal: fill `accent`, shadow 4 px navy at 22%
  - hover: fill lightened 8 %, shadow 6 px
  - pressed: fill darkened 12 %, shadow removed, 2 px down
  - focus: 3 px `focus` ring outside the fill
  - disabled: fill unchanged, label `ink_muted`-equivalent, no shadow
- **Tonal button** (Undo, the one tonal action in the row): `surface_alt` fill (`SOFT`), 1 px `ink` border, `ink` label, 54 px tall; hover and pressed darken the fill slightly; disabled fill at 50 % with `ink_muted` label and border; focus 3 px `ink` ring.
- **Secondary button** (Hint, Restart): outline, in the same row as Undo. Transparent fill, 2 px `ink` border, `ink` label; hover and pressed add an 8 % and 16 % `ink` veil; disabled border and label `ink_muted`; focus 3 px `ink` ring.
- **Navigation** (Previous, Next before a solve, Today's board in one flow row, 16 px apart, wrapping rather than clipping at +30 % text; Copy this challenge on its own): quiet text style. No fill, no border, `ink_muted` label, 54 px hit area, a faint veil on hover and press, 3 px `ink` focus ring.
- **Reduce-motion control:** a `CheckButton` labelled "Reduce motion", 48 px tall, `ink` label, placed after the daily line and above the Sound and Vibration switches.
- **Panels:** the chart is the only raised surface, with a navy frame and no extra card behind it.
- **Status banner:** plain text under the chart, 16 px. Blank when there is nothing to report (the rules are not restated here; the progress line counts ship squares). The tap help line shows on journey board 1 only. The chapter line and the badge goal sit under the heading as two muted lines. Error text uses `error`; solved text uses `success`; neutral text uses `ink`.

## 6. States

| State | Visual | Text |
| --- | --- | --- |
| Idle empty | white square | none |
| Selected / tapped | 53 px square, press dip (see motion) | none |
| Related (row/column of a ship) | none (kept deliberately quiet) | pips show placed cells |
| Conflict | shake on the tapped square | status: "Row N has too many ship cells.", or, for a fleet-shape problem, "Ships touch at row R, column C…", "A ship bends…" or "A ship is too long…" (run 20261130-1203) |
| Completed row / column | sweep across that line | drawn check in the clue corner, all pips filled |
| Solved | sweep on all squares, celebration burst | "Fleet found: one ship of 3, one of 2, one of 1." |

## 7. Motion system

Shared timings from `scripts/motion.gd` (unchanged template).

| Name | Trigger | Duration (ms) | Easing | Property |
| --- | --- | --- | --- | --- |
| press | tap on a cell | 90 | back / out | `offset_transform_scale` 0.92 → 1 |
| pop | cell value changed | 180 | back / out | `offset_transform_scale` 1.16×0.90 → 1 |
| shake | placing a ship that exceeds a row/column total | 260 | sine / in-out | `offset_transform_position` x |
| sweep | row, column or full solve, cells staggered | 35 ms stagger, 260 | sine / out, back / out | scale 1.08 → 1, `self_modulate` to mint and back |
| intro | level load or restart, cells in reading order | 16 ms stagger, 220 | back / out, cubic / out | scale 0.86 → 1, y +10 → 0, alpha |
| slide | next or previous puzzle | 280 | cubic / out | board x ±48 → 0, alpha |
| celebrate | solve, once | ≤ 1100 | cubic / out | 22 pieces, position, alpha out |

**Game-specific signature moment:** the sweep across a completed line. It is the one moment that needs no rule explanation: a line lights up and its counter reads `target/target`.

## 8. Reduced motion

- A visible "Reduce motion" switch saves to `user://settings.json` as `{"reduced_motion": bool}`, and applies on load and on toggle.
- With it on, every motion call applies its final state instantly: no press dip, no pop, no shake, no intro stagger, no sweep, no slide. The celebration is omitted entirely.
- No flashing at any setting. The mint glow is a single tint, not a blink. The celebration never repeats.

## 9. Haptics, accessibility and icon

- **Haptics:** light patterns for tap, place, mistakes and solve, each switchable with Vibration; see § Sound and haptics.
- **Accessibility checklist:**
  - every square has an accessibility name with row, column, state (`fixed` or `editable`) and text state (`SHIP`, `WATER`, `EMPTY`);
  - the reduce-motion switch is reachable by keyboard and gamepad (native `CheckButton`);
  - all text is at least 16 px and contrast-checked above;
  - no timer; no information lives only in colour;
  - real-device VoiceOver and TalkBack checks remain **not run**.
- **Icon and screenshot:** the icon is the source for the palette (navy chart, coral ships, mint accent). Screenshots should show an empty chart with totals, a completed row sweep, and a solved board. No real-phone screenshots have been taken for this upgrade.

## 10. QA checklist

1. Tapping a square changes state through ship → water → empty, and the text label matches.
2. Placing a ship that exceeds a row or column total shakes the square and shows the existing "too many" text.
3. A completed row or column sweeps once and its counter reads `target/target`; it does not sweep again on every later tap.
4. Restart and level change play the intro or slide, and the board ends at rest with alpha 1 and scale 1.
5. With reduced motion on, every effect is instant and no celebration plays.
6. The reduce-motion choice survives a relaunch.
7. Text and focus contrast match the ratios above; focus is visible on the chart and on controls.
8. Layout holds at 414 × 896 and at 320 px width with no horizontal scroll.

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

A calm fleet-logic chart for adults 40+ (primary band to test: 50–64, unverified): place one 3-, one 2- and one 1-square ship so every row and column total matches, with no timer, no account and water notes that stay optional.

## Core loop

```
read board (row and column totals, any given squares)
  -> decide where the next ship square goes
  -> act: tap a square to cycle SHIP -> ~ (water note) -> empty
  -> feedback: status line, "Row N has too many" shake, line sweep and
     counter reading target/target, progress "N of 6 ship squares marked"
  -> solve: "Fleet found: one ship of 3, one of 2, one of 1." + celebration
  -> next: Next puzzle, Today's board, or Hint and Undo for help along the way
```

Undo and Restart sit beside Hint at every step, so a wrong mark is never a dead end. Restart is undoable too: it puts the cleared marks on the undo history, so Undo brings them back; Restart on a board with no marks adds nothing.

## Level plan

Source: `scripts/level_factory.gd` (150 fixtures, read from the data; "givens" = the clues shown on the board). Generated by `tools/levelgen/battleship-harbor.py` (`--write` patches the factory); checked in `scripts/level_plan.gd` (ideas) and `tests/test_level_plan.gd`.

- **Size and fleet:** all 150 boards are 5 × 5 with the same fleet (3 + 2 + 1, six ship squares). The 5 × 5 fleet has 493 layouts up to rotation and reflection, so 150 unique boards fit. A 6 × 6 board was not added: `rules.gd` and the layout hard-code 5 × 5 and six ship cells, and a bigger size would need rule, UI and hint changes.
- **Core rule, not an idea:** every fleet leaves an empty row or column and always shows a three-ship line (the three-ship sits in one row or column). Those are part of the rule shown on every board, so they are not taught as ideas. Ships may not touch diagonally, so two shown ships can only touch sideways (one ship) and never diagonally; the diagonal idea is a ship and water square.
- **Ideas (13), introduced one at a time:** board 1 uses only the first idea. Each board adds at most one idea the player has not met; the arrival board uses it, the next two boards use it again, then it mixes with earlier ideas. Arrivals are every 12 boards (the last at 145, so ideas arrive to the end):

  | Board | Idea introduced | Meaning |
  | --- | --- | --- |
  | 1 | water_given | a shown water square (board 1, the only idea) |
  | 13 | ship_inner | a shown ship away from the edge |
  | 25 | water_corner | a shown water square in a corner |
  | 37 | ship_corner | a shown ship in a corner |
  | 49 | ship_edge | a shown ship on the outer edge, not a corner |
  | 61 | water_centre | a shown water square in the centre |
  | 73 | ship_centre | a shown ship in the centre |
  | 85 | line4_row | a row whose ship total is four |
  | 97 | line4_col | a column whose ship total is four |
  | 109 | adjacent_water | two shown water squares side by side |
  | 121 | adjacent_ship | two shown ship squares side by side |
  | 133 | mixed_touch | a shown ship beside a shown water square |
  | 145 | mixed_diag | a shown ship and water square touching only diagonally |

  Thirteen ideas for 150 boards is one every 11.5 boards, short of the "roughly N / 10" target: the 5 × 5 board with this fleet has no more optional features that a board can show alone. Adding more would need a new rule or size.
- **Difficulty score (breathers):** open squares = 25 − givens (the number of clues shown). Lower = easier. The clue count per board is set by `clue_targets()` in the generator; `tests/test_breathers.gd` recomputes the score in GDScript.
- **Givens by range (average, from the data, new order):** 1–10: 5.2; 11–20: 5.1; 21–30: 4.8; 31–40: 4.1; 41–50: 4.1; 51–60: 3.5; 61–70: 3.1; 71–80: 3.1; 81–90: 2.3; 91–100: 2.1; 101–110: 2.1; 111–120: 1.2; 121–130: 1.4; 131–140: 1.3; 141–150: 1.5. Every board shows at least one clue, so every board has at least one idea.
- **Board 1:** Heron Quay, six water squares, one idea (the fewest of any board), and among the three easiest boards (19 open squares).
- **Breathers:** positions 9, 18, 27, …, 144 (16 boards, every ninth). Each one shows one more clue than the run around it, so it scores below the mean of the four boards before it and below the board after it. Breathers at 9–54 (open squares; mean of previous 4): 9: 19 (20.0), 18: 19 (20.0), 27: 19 (20.0), 36: 20 (21.0), 45: 20 (21.0), 54: 20 (21.0); at 117: 23 (24.0); at 144: 22 (24.0). `tests/test_breathers.gd` checks every window (±1 around each position, up to 150).
- **Names:** 150 names, all distinct, generated from 48 first words and 12 second words (for example "Heron Quay", "Anchor Point").

## Content runway

- 150 boards × about 4 minutes per board (estimate, **unmeasured**) = 600 minutes = **10.0 hours** of journey play.
- Checklist target: 10 hours at 15 minutes a day. At 15 minutes a day, 10.0 hours covers about 40 days.
- Today's board draws from these same 150 boards, so it adds no new content.

## Chapters (L9)

Every ten journey boards form a chapter, named in `scripts/chapters.gd` (15 names, in order, such as Dawn Harbor, Breakwater Walk, Winter Pier). A journey board shows "Chapter N of 15 · name" in a small muted line under the heading; today's board shows none. The solve line of a chapter's last board (boards 10, 20, ... and 150) adds "Chapter complete: name." Checked by `tests/test_chapters.gd`.

## Content pipeline (L8)

`python3 tools/levelgen/battleship-harbor.py --fresh SEED [--count 20] [--out PATH]` makes new boards from SEED with the same candidate builder and the same checks as the shipped set: unique solution, the rules mirror, and no repeat under symmetry. A fleet class that a shipped board already uses is never picked. Fresh boards do not follow the idea schedule. The mode writes nothing under `games/`; `--out` writes JSON only to the path given. Result for seed 20261201: `FRESH battleship-harbor seed=20261201 made=20 verified=20 shipped_duplicates=0 seconds=40.1`. Without `--fresh` the generator output is byte-identical to before.

## Hints, daily board and badges

- **Hints (`scripts/hints.gd`, `scripts/hint_log.gd`, `Rules.hint()`):** one Hint button, checked in this order. (1) A mistake first (a ship on water, or water on a ship). (2) A clear deduction from `Rules.hint()`: a square diagonally next to a ship is water; a row or column that already has its ship total makes its other empty squares water; a row or column that needs every empty square makes them ships. A ship deduction is two presses, like (3); a water deduction only points at its square, with an amber border, and never places water. (3) The row or column whose open squares must all be ships, otherwise the line with the fewest open squares. The second press on the same board, with the board unchanged, places one ship square through the normal move path, so Undo works. Water is never placed for the player. Nothing changes on the first press. Hints are free and unlimited; reveals are counted per board and shown as "Solved with N hints." on the solve line. Keys: the board number on the journey, `daily-YYYY-MM-DD` on today's board.
- **Harbors found:** the save keeps a `solved` list of journey boards (saved in the same file, version stays 1; older saves load with an empty list). The progress line reads "Harbors found: N of 150". A daily solve does not count, and a board counts once.
- **Today's board (`scripts/daily.gd`):** `Daily.index_for(Daily.today(), Factory.COUNT)` picks one of the 150 boards for the local date. Pressing the button stores the journey (state and unlocked count) and plays the daily board on a copy. In that session, unlocked boards are reset to the journey value after every move, Previous and Next are paused, and "Back to my boards" returns to the saved journey. A daily solve calls `Daily.record_solve` for the streak (one missed day is forgiven) and updates the label "Today's board is solved." A daily board can repeat a journey board the player already solved; it still counts as a daily solve. Today's board survives closing the app: while it is open, its state is saved apart from the journey in `user://daily_board.json` (`scripts/daily_board.gd`) and reopens on launch with the same entries; "Back to my boards" saves it as closed.
- **Badges (`scripts/milestones.gd`):** only journey solves count. Each new distinct board calls `Milestones.record`, which returns a badge line at 10, 25, 50 and all 150 boards ("Every Board"). The badge label under the heading shows `Milestones.badges_text` and `Milestones.next_text` joined by "  •  ", refreshed on every solve and level change.

## Events

The game sends no game-specific event funnel. Store reports provide installs, crashes and any retention totals they expose; shared first-party telemetry provides monthly active install counts. The points where each checklist event would be recorded, if an event system is added later, are:

| Event | Where in code |
| --- | --- |
| First launch | `scripts/main.gd` `_ready()` when `Progress.load_saved()` finds no progress file (it returns `fresh()`) |
| Level start | `_load_level()`, which also runs for daily entry and exit |
| Level solve | `_set_entry()` calling `_on_solved()` once, on the move that completes the fleet |
| Level quit | leaving a board in `_next()`, `_previous()` or `_toggle_daily()`; closing the app is not hooked |
| Hint | `_hint()`, with the nudge, reveal and mistake results from `HintLog.step` |
| Daily play | `_enter_daily()` (start) and `_on_solved()` with `Daily.record_solve` (solve) |
