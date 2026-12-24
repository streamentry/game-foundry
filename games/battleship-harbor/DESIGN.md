# Battleship Harbor — design system (v0.3, the captain's chart table)

> **Telemetry:** Configured native releases send minimal first-party usage statistics (such as app opens, sessions and active days) to count monthly active installs (a proxy for MAU). Collection is on by default with a Settings off switch; builds without telemetry configuration, Web exports and forks send nothing. No user content is sent. See [Game Foundry telemetry policy](../../docs/TELEMETRY.md).

## 1. Positioning and emotional promise

A quiet fleet-logic chart for a player who likes exact rules and a calm pace. The emotional promise is "the harbor is making sense": each ship you place is a clear, reversible decision, and a finished row or column reads as a small, satisfying settle, not a reward for speed. No timer, no streak, no health or cognition claims, and no age stereotypes.

**Three adjectives:** nautical · exact · unhurried.

**Signature interaction:** the fleet. Marked squares become a painted wooden ship that spans them, seen from above on a paper sea chart. The tray above the chart shows the three ships to find and ticks each one while a ship of that length is on the chart. A finished row or column sweeps a lamp-yellow glow; solving the chart sends a short burst from its centre.

## 2. Look and color tokens

**A captain's chart table.** Aged paper chart on dark walnut, wooden ships from above, ink waves for water, brass and leather for tools. The art is original, made for this game with Codex's built-in image generation on 2026-12-24; sources in [assets/art/SOURCES.md](assets/art/SOURCES.md).

| Token | Hex | Use |
| --- | --- | --- |
| `table` | `#24160E` | Behind all text (the walnut painting has the same tone) |
| `ink` | `#FBEFD6` | Text and icons on the table |
| `ink_muted` | `#D9C6A5` | Supporting text on the table |
| `chart` | `#F0E1C0` | Chart paper |
| `chart_ink` | `#17304A` | Numbers, pips, waves, brackets and grid on the chart |
| `accent` | `#F0C267` | Brass: the one filled action, hint text |
| `accent_ink` | `#2A1708` | Text on brass |
| `mark` | `#B4471F` | Hint and focus rings on the chart |
| `tool` | `#3A2618` | Tool buttons, with a `#8D6A3C` rim |
| `success` / `error` | `#C9E8B5` / `#FFB9A3` | Outcome text on the table |

**Contrast (WCAG 2.x, computed):** `ink` on `table` 15.4:1; `ink_muted` on `table` 10.5:1; `chart_ink` on `chart` 10.4:1; `accent_ink` on `accent` 10.3:1; `error` on `table` 10.6:1; `mark` on `chart` 4.2:1 (ring, needs 3:1). `tests/test_contrast.gd` measures text against the flat colours; `tests/test_fleet_view.gd` checks every part of the table painting behind it.

**State is never color-only.** A ship is a drawn ship; a bent or too long run is separate wooden tiles, so it never looks like a ship; a water note is waves on a blue wash; a given square has corner brackets; a finished line has a check and filled pips.

## 3. Typography scale

Source Serif 4 for the puzzle name and the numbers on the chart, Nunito (weight 600) for everything else. Both OFL, in `fonts/`.

| Role | Size | Example |
| --- | --- | --- |
| Puzzle name | 28 | "Puzzle 1 · Heron Quay" |
| Chart numbers | 24 | "3" |
| Main action | 20 | "Next puzzle" |
| Status | 18 | "Row 1 has too many ship cells." |
| Everything else | 16 | Chapter, badge goal, tools, rules, switches |

## 4. Spacing and layout

- **Order:** puzzle name, chapter, badge goal; the fleet tray; the chart; the status line; after a win the main action; the tools (Undo, Hint, Restart); then help, rules, progress, navigation and settings.
- **First screen:** chart and tools fit at iPhone, iPhone SE and iPad shapes with normal text (`tests/test_fleet_view.gd`).
- **Chart:** column totals on top, row totals on the left. Squares are 48 to 96 px and touch each other, like a ruled chart.
- **Gutters** 16 px left and right, 20 px top, 24 px bottom; 12 px between blocks. Buttons 54 px or taller, tools 72 px.

## 5. Components

- **Ships (`scripts/fleet_view.gd`):** drawn over the squares, with a soft shadow. Every straight run of one to three marked squares is one ship. A run with a given square stays wooden tiles until its length is certain (three long, or closed by water or the edge), because a given may be part of a longer ship. A tick in the tray says "placed", not "in the right place".
- **Square (`scripts/cell_art.gd`):** clear paper with a thin ink line. Water adds a blue wash and three waves; a given square has corner brackets and cannot be changed.
- **Totals:** the number, with one pip per ship square right under it (filled when placed) and a check when the line is met.
- **Main action:** brass, 60 px, under the chart after a win: "Next puzzle", "Back to my boards" after today's board, "Today's board" after the last puzzle.
- **Tools:** Undo, Hint and Restart, each a drawn icon over its word.
- **Navigation:** Previous, Next puzzle, Today's board and Copy this challenge as quiet text.
- **Switches:** brass with a tick when on, dark with a pale knob when off.
- **Hint focus:** the first press moves focus to a wrong mark or to a water square named in the words, never to a ship square.

## 6. States

| State | Visual | Text |
| --- | --- | --- |
| Idle empty | clear ruled square | none |
| Tapped | press dip (see motion) | none |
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
| sweep | row, column or full solve, cells staggered | 35 ms stagger, 260 | sine / out, back / out | scale 1.08 → 1, `self_modulate` to lamp-yellow and back |
| intro | level load or restart, cells in reading order | 16 ms stagger, 220 | back / out, cubic / out | scale 0.86 → 1, y +10 → 0, alpha |
| slide | next or previous puzzle | 280 | cubic / out | board x ±48 → 0, alpha |
| celebrate | solve, once | ≤ 1100 | cubic / out | 22 pieces, position, alpha out |

**Game-specific signature moment:** the sweep across a completed line. It is the one moment that needs no rule explanation: a line lights up and its total gets a check.

## 8. Reduced motion

- A visible "Reduce motion" switch saves to `user://settings.json` as `{"reduced_motion": bool}`, and applies on load and on toggle.
- With it on, every motion call applies its final state instantly: no press dip, no pop, no shake, no intro stagger, no sweep, no slide. The celebration is omitted entirely.
- No flashing at any setting. The glow is a single tint, not a blink. The celebration never repeats.

## 9. Haptics, accessibility and icon

- **Haptics:** light patterns for tap, place, mistakes and solve, each switchable with Vibration; see § Sound and haptics.
- **Accessibility checklist:**
  - every square has an accessibility name with row, column, state (`fixed` or `editable`) and text state (`SHIP`, `WATER`, `EMPTY`);
  - the reduce-motion switch is reachable by keyboard and gamepad (native `CheckButton`);
  - all text is at least 16 px and contrast-checked above;
  - no timer; no information lives only in colour;
  - real-device VoiceOver and TalkBack checks remain **not run**.
- **Icon:** a brass magnifying glass finding a wooden ship on the paper chart; same art family as the game (2026-12-24). The game is live on Google Play with the earlier icon, so the owner confirms the change before an Android update.

## 10. QA checklist

1. Tapping a square changes state through ship → water → empty, and the text label matches.
2. Placing a ship that exceeds a row or column total shakes the square and shows the existing "too many" text.
3. A completed row or column sweeps once and its total gets a check; it does not sweep again on every later tap.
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
     a check at the total, progress "N of 6 ship squares marked"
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

- **Hints (`scripts/hints.gd`, `scripts/hint_log.gd`, `Rules.hint()`):** one Hint button, checked in this order. (1) A mistake first (a ship on water, or water on a ship). (2) A clear deduction from `Rules.hint()`: a square diagonally next to a ship is water; a row or column that already has its ship total makes its other empty squares water; a row or column that needs every empty square makes them ships. A ship deduction is two presses, like (3); a water deduction only points at its square, with an red-brown ring, and never places water. (3) The row or column whose open squares must all be ships, otherwise the line with the fewest open squares. The second press on the same board, with the board unchanged, places one ship square through the normal move path, so Undo works. Water is never placed for the player. Nothing changes on the first press. Hints are free and unlimited; reveals are counted per board and shown as "Solved with N hints." on the solve line. Keys: the board number on the journey, `daily-YYYY-MM-DD` on today's board.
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
