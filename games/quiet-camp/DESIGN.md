# Quiet Camp — design system (v0.2 playtest, motion pass)

> **Telemetry:** Configured native releases send minimal first-party usage statistics (such as app opens, sessions and active days) to count monthly active devices (a proxy for MAU). Collection is on by default with a Settings off switch; builds without telemetry configuration, Web exports and forks send nothing. No user content is sent. See [Game Foundry telemetry policy](../../docs/TELEMETRY.md).

## 1. Positioning & emotional promise

A quiet Tents & Trees clearing where every pine has its own tent and nothing rushes you. The
promise is calm, checkable order: you can see why each tent belongs, and every change answers
at once. No health, memory-improvement or age-stereotype claims.

**Three adjectives:** woodland · clear · deliberate.

**Signature interaction:** a tap cycles a square tent → grass → blank, and the tent *settles*
with a small squash. When a row or column reaches its target count, that line gets a soft
light sweep, so the player sees progress without a number changing alone.

## 2. Color tokens

| Token | Hex | Use |
| --- | --- | --- |
| `bg` | `#F4F8EF` | Page paper behind everything |
| `surface` | `#FDFBF3` | Blank playable grass cells, celebration tiles |
| `surface_alt` | `#F4DCCB` | Secondary buttons (tent tile, terracotta family) |
| `ink` | `#273F37` | Headings, body text, rule notes, cell outline on focus-free states |
| `ink_muted` | `#52665D` | Supporting text, disabled labels |
| `accent` | `#2E6955` | Eyebrow, matched counts, primary button, focus ring |
| `accent_ink` | `#FFFFFF` | Text on primary (accent) buttons |
| `success` | `#2E6955` | Completed-status line (same hue as accent, paired with the word "complete") |
| `error` | `#9A5244` | Violation status copy (paired with a text message) |
| `focus` | `#2E6955` | 3 px ring drawn outside the control |
| `tent` | `#F4DCCB` (tile), `#CB7957` (canvas) | Occupied cell and drawn tent |
| `tree` | `#CCE0D1` (tile), `#2E6955` / `#78A489` (canopy) | Fixed trees |
| `forest_dark` | `#234D45` | Tree trunk and dark foliage on camp cells |
| `tent_shade` | `#9D5545` | Shaded side of a tent |
| `grass` | `#638D74` | Grass marks on open camp cells |
| `cell_ink` | `#334C43` | Outlines drawn inside camp cells |

Hover/pressed tints are derived, not separate brand colors: primary hover `#245341`, primary
pressed `#1C4236`; secondary hover `#EFCDB8`, pressed `#E9BFA5`; disabled fill `#EADFD2`; cell
hover `#F7F4E6`, pressed `#EEEAD8`; tent hover `#EFCDB8`, pressed `#E9BFA5`.

**Contrast (WCAG 2.x, computed):**

| Pair | Ratio | Pass |
| --- | --- | --- |
| ink on surface `#273F37` / `#FDFBF3` | 10.94 : 1 | AA |
| accent_ink on accent `#FFFFFF` / `#2E6955` | 6.43 : 1 | AA |
| error on surface `#9A5244` / `#FDFBF3` | 5.53 : 1 | AA |
| ink_muted on bg `#52665D` / `#F4F8EF` | 5.71 : 1 | AA |
| disabled text `#52665D` on `#EADFD2` | 4.68 : 1 | AA |
| ink on `surface_alt` `#273F37` / `#F4DCCB` | 8.61 : 1 | AAA |
| focus ring accent on bg | 5.97 : 1 | AA (non-text 3:1) |

State is never color-only: a tent is a drawn triangle, grass is a three-tuft mark, a fixed tree
is a drawn pine with a trunk, and every line count is printed. A count shows the target
number alone; a met count also gets a drawn check in its corner (`_draw_count_check`) and the accent colour, and the progress line reads "4 tents, 3 needed" in words. The status line says "Camp complete" or names the conflict in words.

## 3. Typography scale

System face (no bundled fonts).

| Role | Size | Weight | Use |
| --- | --- | --- | --- |
| Eyebrow | 16 px | regular, uppercase | "QUIET CAMP / TENTS AND TREES" |
| Title | 27 px | regular | "Find a place for every tent." |
| Heading | 16 px | regular | Clearing name line |
| Body | 16 px | regular | Instruction paragraph, status line |
| Feedback | 16 px | regular | Progress totals line, button labels |
| Caption / rule note | 16 px | regular | Footnotes |
| Cell digit (counts) | 19 px | regular | Row and column counts |

## 4. Spacing & layout

- **Layout order (top to bottom):** kicker, title and rule paragraph; the heading and the chapter line; the board; the first-board coach line with its Skip button (only while the coach runs); the progress and status lines; the tap help line (first clearing, once the coach is finished or skipped); the action row (Undo tonal, Hint, Restart); Grass the finished lines; the navigation row (Previous, Next clearing, Today's board); Copy this challenge; the daily line; the Reduce motion switch, then Sound, Vibration, Larger text and High contrast; the footer note. Switches sit after the daily line, so Previous, Next and Today's board are never pushed below them.

- Base unit 4 px; vertical rhythm 11 px between blocks.
- Outer side gutter 16 px; top 20 px; bottom 26 px. No horizontal scroll at 320 or 414 px.
- Board cell gutter 3 px. 5 × 5 cells are 56 px; 6 × 6 cells are 49 px.
- Minimum touch target 48 px; buttons, toggle and navigation are 54 px tall.
- Button row gap 8 px. Board is centered in its own container.

## 5. Components

- **Board cell** (`CampCell`, a `Button`): 10 px rounded rect, 1 px `#A7C0AB` border. Blank
  grass uses `surface`; tent uses `tent` tile; fixed tree uses the tree tile and is disabled.
- **Count labels**: the target as 19 px digits in a fixed square, no slash; accent plus a drawn check when satisfied, ink otherwise.
- **Button weights.** One filled action at most; the board is the main action until a camp is solved.
  - **Primary** ("Next clearing", only once the camp is solved): accent fill, white text, 12 px radius, 4 px soft shadow
    that drops to 0 when pressed. Hover `#245341`, pressed `#1C4236`. Disabled falls back to the quiet style.
  - **Tonal** (Undo, the one utility with a fill): `surface_alt` `#F4DCCB` fill, 1 px `ink` border, ink text (8.61:1). Hover `#EFCDB8`, pressed `#E9BFA5`; disabled `#EADFD2` fill with 1 px `ink_muted` border.
  - **Outline** (Hint, Restart and Grass the finished lines; the action row order is Undo, Hint, Restart): `surface` fill, 2 px `ink` border, ink text, no shadow. Hover `surface_alt`, pressed `#E9BFA5`.
  - **Quiet text** (Previous, Next before the solve and Today's board in one navigation row; Copy this challenge below it): no fill, no border, `ink_muted` text (5.71:1, disabled too). Hover `surface_alt`, pressed `#E9BFA5`. Still 54 px tall.
- **Count checks:** a met column clue gets its check centred above its own number; a met row clue gets it in its top-right corner.
- **Header:** kicker, title, rule paragraph, the clearing name and one muted meta line (chapter, badges and next goal joined with " • "). The tap help line shows on the first journey board only, and only once the coach is finished or skipped, because the coach's first tip says the same thing. The status line is empty while the board is neutral: the totals line above carries the tent count and the header carries the rule. Errors and the solve message appear in the status line in words.
- **Reduce motion toggle** (`CheckButton`): 54 px tall, below the daily line, ink text.
- **Focus** (all controls): 3 px accent ring drawn 3 px outside the control, no fill.
- **Status banner**: one line under the totals; empty while the board is neutral, muted for an error or a hint, accent with "Camp complete."
  when solved.

## 6. States

- **Idle**: flat paper cells, no outline.
- **Hover** (desktop/pointer): one step darker tint; no movement.
- **Pressed / selected**: a 90 ms dip to 0.92 scale on the tapped cell.
- **Related / peer highlight**: none in v0.2 (the line sweep is the only group feedback).
- **Conflict**: the tapped tent cell shakes once. Every tent that breaks a local rule (touches
  another tent, or sits in a row or column over its count) carries a dashed ring in `error`
  ink (`Rules.conflict_cells`), and its accessible name ends ", breaks a rule". The text cue
  names the first touching pair by square ("Two tents touch: row 2, column 3 and row 3,
  column 4. Check diagonals too.") or the line ("Too many tents in row n").
- **Completed group**: a row or column whose count has just reached its target gets a 35 ms
  stagger light sweep across its cells.
- **Solved**: every cell gets the sweep, then a soft burst of 22 small tiles in accent, forest
  pale and paper colors. The burst is skipped when reduced motion is on.
- **Lit camp**: while the board is complete, every tent is drawn lit: a warm halo, a
  `#F2C46B` doorway and a small lantern dot. It is static drawing, so it shows with Reduce
  motion on and sound off, and it goes out on Undo.

## 7. Motion system

Shared timings from `scripts/motion.gd` (copied from the store-catalog template). All motion is
visual only and goes through `offset_transform_*` or `modulate`; game state changes first.

| Name | Trigger | Duration | Easing | Property |
| --- | --- | --- | --- | --- |
| press | tap a cell | 90 ms | back / out | `offset_transform_scale` 0.92 → 1 |
| pop | tent, grass or blank placed | 180 ms | back / out | scale overshoot 1.16 × 0.90 → 1 |
| shake | placed tent causes a conflict | 260 ms | sine / in-out | `offset_transform_position` x, damped ±7 px |
| sweep | row/column satisfied (and solve) | 35 ms stagger, 260 ms | sine + back / out | scale 1.08 then 1, `self_modulate` lift |
| intro | load level or restart | 16 ms stagger (cap 420 ms), 220 ms | back / out | scale 0.86 → 1, y +10 → 0, alpha 0 → 1 |
| slide | next or previous clearing | 280 ms | cubic / out | board x ±48 → 0, alpha 0 → 1 |
| celebrate | solved | ≤ 1100 ms | cubic / out | 22 tiles, position and alpha, freed after |

**Signature moment:** the tent pop on placement plus the line sweep when a row or column count
is met. Solving adds the celebrate burst; it is restrained, has no flashing, and is removed when
reduced motion is on.

## 8. Reduced motion

A visible "Reduce motion" toggle, saved in `user://settings.json` as `{"reduced_motion": bool}`
and applied on load and on every change. When on: every motion call applies its final state
instantly with no tweens, the solve burst is not created, and nothing flashes. Stored boards and
progress are not affected by this setting. Default is off.

## 9. Haptics intent & accessibility & icon/screenshot

- **Haptics:** light patterns for tap, place, mistakes and solve, each switchable with Vibration; see § Sound and haptics.
- **Accessibility checklist:** native `Button` for every cell with a row/column accessible name;
  fixed trees disabled and named; 48 px minimum targets; focus ring on every control; counts
  printed as numbers; motion can be turned off; no timer.
- **Known gap:** grid positions are not yet a fully accessible play route. VoiceOver, TalkBack
  and large text need direct user testing before any release.
- **Icon:** existing `icon.png` (terracotta tent beside a tall pine on sage paper). The palette
  above uses the same greens and terracotta, so the game matches the icon.
- **Screenshots:** first 5 × 5 clearing with counts; a marked grass cell; a text-explained
  diagonal conflict; a 6 × 6 solved clearing. These are future device captures, not existing
  assets.

## 10. QA checklist

1. Every tap changes state immediately; motion never delays a count, status or save.
2. A conflict shakes the tapped tent and the text cue matches the rule (touch, too many, pairing).
3. A row or column count reached sweeps only its own cells; undo does not replay a celebration.
4. Solving plays the sweep and burst once; undoing and redoing does not replay the burst.
5. Reduced motion on: no tween is left running and every cell rests at scale 1, offset 0.
6. Reduced motion survives a restart of the app (settings file).
7. Layout holds at 320, 375, 414 and 768 px wide, in portrait and landscape, with 150% text.
8. Focus ring visible on every control with a keyboard or controller.

## Evidence boundary

Uniqueness and constraint tests are not commercial or age-specific validation. Motion and
reduced-motion settings are not usability evidence for adults 40+. This is a GF-006
**hypothesis**. See [experiment brief](../../docs/research/next-game-experiments-2026-11-22.md).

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

## Promise

A calm Tents & Trees clearing where every pine gets its own tent and you can check each step yourself; for adults 40+ (primary band to test: 50–64, unverified), with no timer and no score penalty.

## Core loop

```
 read board  -->  decide  -->  act  -->  feedback  -->  solve  -->  next
 (trees,        (which        (tap: tent,   (tent pops; count    (all counts,     (Next
  row and        square can    grass,        shows a check; line    no touching,     clearing
  column         hold a tent?) blank;        sweeps; conflict    pairing:         or
  counts)                      Undo,         shakes + text;      "Camp complete", Today's
                               Hint,         Hint nudges,        burst, badge)    board)
                               Restart)      then reveals)
```

## Level plan

Source: the 110 entries in `scripts/level_factory.gd` (`COUNT` = 110), read directly. Boards are generated and ordered by `tools/levelgen/quiet-camp.py --write`. Sizes and tree counts by range (the tree count is not monotone: the idea arrivals below set the first board that uses each count, and the difficulty ramp picks boards within those limits):

| Boards | Size | Trees | What is new |
| --- | --- | --- | --- |
| 1–44 | 5 × 5 | 3 (boards 1–33), 4 (34–44) | Core rule only, then the ideas below. |
| 45–88 | 6 × 6 | 3–6 | First 6 × 6 board (45). Five-tree boards from 67, six-tree boards from 78. |
| 89–110 | 7 × 7 | 4–7 | First 7 × 7 board (89). First seven-tree board (100). |

**Ideas (L5 and G6).** An idea is a solving technique a board needs, or a property of the board. Each technique is tested by ablation: a board uses a technique when its deduction solver cannot decide every square without it (`ideas_in()` in `scripts/level_plan.gd`; `tags_of()` in the generator; both mirror the same deduction). Each idea is introduced on its board, used again on the next two boards, then mixed with earlier ideas. The core rule is on every board, so it is not an idea of its own; it is the rule set of board 1:

- **core:** tents never touch (diagonals included); a tree with one open neighbour takes its tent; a row or column whose count is met (or zero) is all grass.
- **fill:** a row or column needs exactly as many tents as it has open squares.
- **reserve:** a tree whose open squares all lie in one row or column that needs one more tent, so the other squares in that line are grass.
- **double:** a row or column that must hold two tents (a clue value).
- **size6, size7:** a 6 × 6 or 7 × 7 clearing.
- **trees4, trees5, trees6, trees7:** four, five, six or seven trees.

Schedule (board → idea introduced; each idea appears on its board and the next two):

| Board | Idea introduced |
| --- | --- |
| 1 | core (board 1 uses core only) |
| 12 | double |
| 23 | reserve |
| 34 | trees4 |
| 45 | size6 |
| 56 | fill |
| 67 | trees5 |
| 78 | trees6 |
| 89 | size7 |
| 100 | trees7 |

Ten ideas arrive across 110 boards, one about every 11 boards, so no more than 11 boards pass without a new idea (the gap limit in the test is 12). The last idea arrives at board 100, within 12 boards of the end.

**Breathers (L6).** The difficulty score of a board is solver effort: the number of tent placements a tree-by-tree backtracking search makes over the whole board, with no early stop, trees in the order the board lists them (`difficulty()` in `tools/levelgen/quiet-camp.py`; `tests/test_breathers.gd` counts the same placements). Breathers sit at boards 9, 18, 27, 36, 46, 54, 63, 72, 81, 90, 99 and 108 (board 46 instead of 45: board 45 is the first 6 × 6 board and has no same-band board before it to compare). Each breather scores below the mean of up to four same-band boards before it and below the board after it:

| Breather | Score | Before (same band) | After |
| --- | --- | --- | --- |
| 9 | 3 | 5 (boards 5–8) | 5 |
| 18 | 3 | 6 (boards 14–17) | 6 |
| 27 | 3 | 6.25 (boards 23–26) | 7 |
| 36 | 4 | 7 (boards 32–35) | 8 |
| 46 | 3 | 4 (board 45 only) | 4 |
| 54 | 3 | 5 (boards 50–53) | 6 |
| 63 | 3 | 6.5 (boards 59–62) | 7 |
| 72 | 3 | 8 (boards 68–71) | 9 |
| 81 | 3 | 9.25 (boards 77–80) | 10 |
| 90 | 4 | 5 (board 89 only) | 6 |
| 99 | 4 | 8.5 (boards 95–98) | 10 |
| 108 | 4 | 11.75 (boards 104–107) | 13 |

Size bands run 5 × 5 (boards 1–44), 6 × 6 (45–88) and 7 × 7 (89–110). Bands are not re-sorted: they only ascend. Breathers are compared only within their band. Board 1 scores 3, among the three easiest. `tests/test_breathers.gd` checks the breathers in windows 8–10, 17–19, …, 107–109 and checks board 1. The generator writes the boards and checks the full plan: `python3 tools/levelgen/quiet-camp.py --write` (deterministic, fixed seed).

Tests pinned boards by index. `test_rules.gd` now uses the tree at cell 12 (board 1), and its false-positive example is tents at cells 0, 11 and 24 on board 2. `test_progress.gd` and `test_scene.gd` use tree cell 12 on board 1.

**Names (L9).** 110 clearing names, all distinct, 7–15 characters each (for example "First clearing", "Tin mug", "Last light"). There are no themed packs yet (garden, harbor, winter).

## Content runway

- **Estimate, not measured:** about 4 minutes for a 5 × 5 clearing, about 7 minutes for a 6 × 6 clearing and about 10 minutes for a 7 × 7 clearing, with the hint and undo time included. The 7 × 7 figure is an assumption, not a measurement.
- **Calculation:** 44 boards of 5 × 5 × 4 min = 176 min; 44 boards of 6 × 6 × 7 min = 308 min; 22 boards of 7 × 7 × 10 min = 220 min; total 704 min, about **11.7 hours**.
- **Target (L7):** 10 hours at 15 minutes a day, which is 600 minutes. The 110 boards reach the target on these estimates, about 47 days at 15 minutes a day.
- **Caveat:** the estimates are not measured on players. Until a median solve time is measured, treat this as an estimate.
- **Daily board:** it reuses the same 110 boards and adds no new content. Its index walks the whole set before any board repeats (110 days), so it does not extend the runway.

**Content pipeline (L8):** `python3 tools/levelgen/quiet-camp.py --fresh 777001 --count 20 --out <path>` makes 20 new boards from a seed, through the same verification (unique solution, rules, symmetry duplicates against the shipped set) and deduction check, and writes nothing under `games/`. Its last line is `FRESH quiet-camp seed=777001 made=20 verified=20 shipped_duplicates=0 seconds=5.1` (exit 0 only when made == verified == N). Fresh boards come from the existing tent and tree pools only, with no new text, and they do not follow the idea schedule.

## Hints, daily board and badges

**Hints (G8).** The Hint button works in two presses on the same board. The first press (a "nudge") points at a wrong mark, a tree whose only open square is its tent, or the row or column that must fill, and it moves focus to that square. Nothing on the board changes. A second press with the board unchanged reveals one correct tent through the normal tap path, so Undo removes it. Hints are free, unlimited, and never scored. Each reveal is counted per clearing on this device and shown in the solve message ("Solved with 2 hints."). Logic is in `scripts/hints.gd`; counting is in `scripts/hint_log.gd`.

**Today's board (P3).** The "Today's board" button plays `Daily.index_for(Daily.today(), Factory.COUNT)`. It is a session copy: the journey position and unlocked clearings are saved aside and are written back unchanged when the player taps "Back to my boards". While the daily board is open, Previous and Next are disabled, and the saves write the journey copy. Solving it calls `Daily.record_solve(today)`, and the label under the button reads `Daily.status_text(today)` ("Today's board is solved." after a solve). Hints in this session use the key `daily-<date>`. The streak forgives one missed day (`scripts/daily.gd`).

**Resume:** today's marks are saved in `user://` by `scripts/daily_board.gd`; closing the app mid-board reopens today's board with its marks (`tests/test_daily_resume.gd`). A saved board for another date is ignored.

**Badges (P2, P4).** Solving a journey clearing calls `Milestones.record(index, Factory.COUNT)` once. A new badge (First Ten, Quarter Hundred, Half Hundred, or Every Board) appends a line to the solve message. A label under the heading shows `Milestones.badges_text(Factory.COUNT)` and `Milestones.next_text(Factory.COUNT)`, joined by "  •  ". Daily solves never count toward badges.

## First-board coach and grass helper

**Coach (H1–H3).** A new player on clearing 1 (no `user://coach.json` done flag, journey
`unlocked` ≤ 1, not on today's board) sees one accent line under the board with three steps
that advance on the real action: place a tent → mark grass → solve. "Skip the tips" (54 px)
ends it. Finishing, skipping or tapping Next saves `{"done": true}` in `user://coach.json`;
the progress save is not touched, so old saves load unchanged and returning players never
see it. Pure rules in `scripts/coach.gd`; tests in `tests/test_coach.gd`.

**Grass the finished lines (U3, G4).** A secondary button under Undo/Restart/Hint fills every
blank square in a row or column whose tent count already equals its target with grass
(`Rules.grass_for_met_lines`, the core rule). Tents, trees and over-full lines are never
changed. It is one Undo step, it is disabled when it would change nothing, and it plays no
line sweep. Tests in `tests/test_grass_lines.gd`.

## Events

The checklist asks for these events. The game collects **no game-specific event-funnel analytics**: no user content is sent off the device, and Store reports provide installs, first opens, retention and crashes; shared first-party telemetry provides monthly active device counts. The events below are the code paths where each would be recorded if an analytics plan is added later.

| Event | Where in code | Notes |
| --- | --- | --- |
| First launch | `scripts/main.gd` `_ready()` through `Progress.load_saved()`, which returns `fresh()` when no save file exists | Also measured by store reports. |
| Level start | `main.gd` `_load_level()`, called from `_ready`, `_next`, `_previous`, `_enter_daily` and `_leave_daily` | Journey clearings and today's board. |
| Level solve | `main.gd` `_set_mark()` calls `_on_solved()` on the first move that makes `Rules.complete` true | Journey: `Milestones.record`. Daily: `Daily.record_solve`. |
| Level quit | None. The app has no reliable quit hook; progress is saved on each change by `_save()` | Not measured in the game. |
| Hint | `main.gd` `_hint()` through `HintLog.step`: "nudge" on the first press, "reveal" (counted by `HintLog.add`) on the second | |
| Daily play | `main.gd` `_enter_daily()` (start) and `_on_solved()` in daily mode (solve) | |
