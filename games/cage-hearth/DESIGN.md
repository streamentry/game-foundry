# Cage Hearth — design system (v0.2, upgrade pass)

> **Telemetry:** Configured native releases send minimal first-party usage statistics (such as app opens, sessions and active days) to count monthly active devices (a proxy for MAU). Collection is on by default with a Settings off switch; builds without telemetry configuration, Web exports and forks send nothing. No user content is sent. See [Game Foundry telemetry policy](../../docs/TELEMETRY.md).

## 1. Positioning, promise, signature

- **Positioning:** A quiet arithmetic puzzle for adults who like a clean numbers-and-rules
  problem: fill 1–4 once per row and column so every outlined cage meets its clue. Nothing is
  timed, nothing is scored against a reference answer, and no health or cognition claim is made.
- **Emotional promise:** "The numbers settle into place." Each correct cage should feel like a
  small warm seal on a hearth-side mosaic, earned by the player's own reasoning.
- **Three adjectives:** hearthside · mathematical · crafted.
- **Signature interaction: the cage seal.** When a cage's clue becomes fully satisfied, its
  cells receive a single warm ember sweep in reading order (about 35 ms apart). The sweep
  confirms the rule was met; it does not reward speed.

## 2. Color tokens

Icon family: ember background, cream tiles, deep maroon dashes. The palette keeps the cream
paper and moves the accent and ink toward those icon hues.

| Token | Hex | Use |
| --- | --- | --- |
| `bg` | `#FBF5EC` | Screen background (cream, echoes icon tiles) |
| `surface` | `#FFFFFF` | Editable empty cells, keypad surface |
| `surface_alt` | `#F3E4D6` | Secondary buttons, fixed clue cells, panels |
| `ink` | `#4A1E14` | Numbers, cage targets, body text (deep maroon, echoes icon dashes) |
| `ink_muted` | `#7A5246` | Captions and secondary help text |
| `accent` | `#A8401E` | Primary keypad and Next button, kicker text (ember rust, icon background family) |
| `accent_ink` | `#FFFFFF` | Text on `accent` |
| `success` | `#2E6B45` | Completed-cage and solved status text, with a sentence |
| `error` | `#A31F1F` | Conflict status text, with a sentence |
| `focus` | `#4A1E14` | 3 px focus ring on every control (high contrast on all surfaces) |
| `selected` | `#FFF6DC` | Selected cell background (also carries a 3 px ink inner frame) |
| `cage_ember` | `#F3CDB0` | Cage background, cycled by cage serial (ember) |
| `cage_terracotta` | `#E6A886` | Cage background, cycled by cage serial (terracotta) |
| `cage_sandstone` | `#C0956A` | Cage background, cycled by cage serial (sandstone, the deepest of the three) |
| `cage_line` | `#4A1E14` | Cage outline, 4 px, drawn on the cage's edge only (same as `ink`) |
| `fixed` | `#E8D2BE` | Given (fixed) cell background; also the Undo fill |
| `hearth_tile_1` | `#EEDCD3` | Solved-board tile on the hearth wall, cycled by chapter (tile tint 1 of 6) |
| `hearth_tile_2` | `#F5E9D2` | Solved-board tile on the hearth wall, cycled by chapter (tile tint 2 of 6) |
| `hearth_tile_3` | `#E0E8D7` | Solved-board tile on the hearth wall, cycled by chapter (tile tint 3 of 6) |
| `hearth_tile_4` | `#E3E4EE` | Solved-board tile on the hearth wall, cycled by chapter (tile tint 4 of 6) |
| `hearth_tile_5` | `#F1DFE7` | Solved-board tile on the hearth wall, cycled by chapter (tile tint 5 of 6) |
| `hearth_tile_6` | `#E6E2D9` | Solved-board tile on the hearth wall, cycled by chapter (tile tint 6 of 6) |

**WCAG 2.2 contrast ratios (computed):**
- `ink` on `surface` 14.12:1; `ink` on `bg` 13.03:1; `ink` on `surface_alt` 11.35:1 (all ≥ 4.5:1)
- `accent_ink` on `accent` 6.15:1 (≥ 4.5:1)
- `error` on `surface` 7.57:1; `success` on `surface` 6.35:1; `ink_muted` on `surface` 6.72:1
- `ink` on `cage_ember` 9.5:1; `ink` on `cage_terracotta` 6.9:1; `ink` on `cage_sandstone` 5.2:1; `ink` on `selected` 10.34:1; `ink` on fixed clue 9.68:1
- `accent` on `bg` 5.67:1 (kicker text, ≥ 4.5:1)

**Cage tint ramp (grayscale check):** relative luminance ember 0.66, terracotta 0.47, sandstone 0.34. The three tints step down in lightness, so neighbouring cages stay distinct in grayscale; the cage outline separates them as well.

**State is never color-only:** a selected cell has a 3 px ink outline plus a text caption; a
conflict shows its sentence in the status line; a completed cage shows the seal sweep and its
status line; fixed clues are disabled and drawn in a warm tint.

## 3. Typography scale (px, system font)

| Role | Size | Weight |
| --- | --- | --- |
| Kicker (`CAGE HEARTH / QUIET ARITHMETIC`) | 12 | bold, letter-spaced caps |
| Title (headline) | 27 | semibold serif: Georgia, Noto Serif, serif (`SystemFont`, no font file) |
| Heading (puzzle name line) | 16 | semibold |
| Body and rule text | 15 | regular |
| Buttons (keypad, actions) | 17 (keypad digits 24) | semibold |
| Cage target label | 18 | semibold |
| Cell digit | 22 | bold |
| Caption / secondary help | 13 | regular, `ink_muted` |

Text scales with the system setting; do not shrink critical type to fit.

## 4. Spacing & layout

- **Base unit:** 4 px. Vertical rhythm 12 px between blocks.
- **Safe margins:** 17 px left and right, 21 px top, 22 px bottom; respect device safe areas.
- **Grid gaps:** 0 px between puzzle cells (the cage outline, 4 px, marks every cage edge; the
  squares of one cage run together as one tinted shape); 7 px between keypad keys; 8 px between action buttons.
- **Minimum touch target:** 48 px (keypad and primary buttons 54 px tall; quiet buttons 48 px; puzzle cells 75 px).
- **Scroll:** the whole column scrolls vertically; nothing is clipped at 414 × 896.

## 5. Components

- **Board cell:** 75 × 75 button with no borders. Cage tint fill; the cage outline and the
  target caption (top-left square of each cage) are drawn by `scripts/cage_art.gd`.
- **Controls / keypad:** digits 1–4 in a 4-column grid, the only primary style on screen.
  Directly below, one row of four buttons in this order: Undo, Erase, Hint, Restart (Restart
  always last). Undo is the one tonal button (see Quiet button); Erase, Hint and Restart are
  outlines of the same size. Then a quiet
  text-only navigation row: Previous, Next puzzle, Today's board. Then "Copy this challenge"
  (secondary) and a `CheckButton` labelled "Reduce motion".
- **Quiet button:** no fill at rest, 1 px `ink` outline in the action row (none in the
  navigation row), `ink` text.
- **Undo (tonal):** `fixed` fill (`#E8D2BE`), 1 px `ink` outline, `ink` text, the same size as
  the other action buttons. Hover darkens the fill 5%, pressed 10%. It is the heavier of the
  four in grayscale; it is never faint when enabled. Hover adds a 6% `ink` wash, pressed 12%. Focus: 3 px `focus` ring.
  Disabled: `ink_muted` text. Quiet buttons never compete with the keypad.
- **Primary button:** `accent` fill, `accent_ink` text, 12 px corners, 1 px `accent` border.
  Hover: `accent` lightened 6%. Pressed: `accent` darkened 8%, 0 px shadow. Focus: 3 px `focus`
  ring. Disabled: `surface_alt` fill, `ink_muted` text.
- **Secondary button:** `surface_alt` fill, `ink` text, 12 px corners, 1 px `#C9B3A4` border. Hover and
  pressed darken the fill 5% and 10%. Focus: 3 px `focus` ring. Disabled: `bg` fill, `ink_muted` text (5.4:1 on `surface_alt`).
- **Raised surfaces** (buttons, status panel): `shadow_size` 2, `shadow_color` `#4A1E14` at 14%.
- **Panel:** `surface` at 12 px corners with 1 px `surface_alt` border (status / help).
- **Status banner:** single line below the grid, always with a text sentence. Conflict uses
  `error`, complete uses `success`, neutral uses `ink`. No icon glyphs (the default font lacks them).

## 6. States

- **Idle:** empty cell on its cage tint, with a faint drawn dot grid (`ink` at 30 %, no glyph); the tint shows membership.
- **Cage outline:** one 4 px outline runs around each cage on the sides that border another cage
  or the board edge, drawn in `ink_muted`. Squares inside a cage have no borders between them,
  so the outline reads as one continuous shape. Cage groups are therefore distinguishable in
  grayscale by outline alone, and the target (for example `6×`) sits in the top-left square.
- **Selected:** `selected` fill with a 3 px inner `ink` frame inset in the square. The frame is a
  different shape from a cage outline, so selection never reads as a cage edge.
- **Related / peer highlight:** the selected square's cage draws its outline in full `ink`
  instead of `ink_muted` (fill and outline shape unchanged). Spoken descriptions add ", in the
  selected cage" and, when the cage clue is satisfied, ", met".
- **Fixed clue:** keeps its cage tint and outline, disabled; a selected fixed clue uses `fixed`.
- **Clash:** a square holding a number that repeats in its row or column, or sits in a cage that
  cannot meet its clue, gets a 3 px `error` frame on all sides of the square (a shape the cage
  outline never makes) and ", clashes" in its spoken name; the status line names the first
  problem (for example "Two 3s in row 2.").
- **Conflict:** the new entry that creates a clash shows the `error` status line; the entered
  cell shakes once (only when the conflict is new).
- **Completed cage:** the cage seal sweep (see §7); the status line names it.
- **Solved:** the status line reads "A complete little mosaic!"; all cells sweep and a restrained
  ember tile burst plays from the board center.
- **Idle status:** the status line is empty while nothing needs reporting; the rules are stated once, in the intro.
- **Hint text:** a hint sentence is `ink`, never `error` or `accent`; `error` is for real clashes only.

## 7. Motion system

| Name | Trigger | Duration (ms) | Easing | Property |
| --- | --- | --- | --- | --- |
| press | select / tap a cell | 90 | BACK / OUT | `offset_transform_scale` 0.92 → 1 |
| pop | digit placed, erased or changed | 180 | BACK / OUT | `offset_transform_scale` overshoot → 1 |
| shake | new conflict on the entered cell | 260 | SINE / IN_OUT | `offset_transform_position` x, damped |
| sweep | cage seal (cells in reading order) | 35 stagger, 260 | SINE / OUT, then BACK / OUT | `offset_transform_scale`, `self_modulate` |
| intro | level load and Restart | 16 stagger, 220 | BACK / OUT, CUBIC / OUT | scale, position, `modulate:a` |
| slide | Next / Previous puzzle | 280 | CUBIC / OUT | board `offset_transform_position`, `modulate:a` |
| celebrate | solved | ≤ 1100 (22 pieces max) | CUBIC / OUT | piece position, rotation, alpha |

**Signature moment (cage seal):** the sweep glows each cell of the just-satisfied cage with a
warm `#FFEBB0` tint and a 1.08 lift, one cell after another. It runs only for newly satisfied
cages, so it fires once per cage, not on every tap.

## 8. Reduced motion

- Every motion above becomes instant: final state applied at once, no tweens created.
- The solved celebration (ember tile burst) is omitted entirely.
- No flashing anywhere: the seal glow is a single tint change that ends at rest, and the
  celebration pieces fade rather than blink.
- The toggle lives in the controls area, persists in `user://settings.json`
  (`{"reduced_motion": bool}`), and applies immediately.

## 9. Haptics, accessibility, icon & screenshots

- **Haptics:** light patterns for tap, place, mistakes and solve, each switchable with Vibration; see § Sound and haptics.
- **Sound:** none by default.
- **Accessibility checklist:** 48 px targets; cell accessible names give row, column and digit
  or "empty"; cage accessible descriptions give target and operator; focus ring on every
  control; status changes are text, never color alone; Reduce motion toggle; no timers.
- **Icon:** keep the ember-square icon (cream 3×3 mosaic with dashed cages and a "7") as the
  family anchor. The in-game accent `#A8401E` and ink `#4A1E14` are sampled from its background
  and dashes.
- **Screenshots:** a partially filled board with one cage showing a conflict sentence, one board
  with a completed cage seal, and the solved mosaic. Captures must be made on real phones before
  any store listing; desktop captures are not evidence of phone usability.

## 10. QA checklist

1. Every control reachable by keyboard focus with a visible 3 px ring.
2. Every state (idle, selected, conflict, completed cage, solved) is readable with color removed.
3. At 414 × 896, nothing clips horizontally; the Reduce motion toggle is reachable by scrolling.
4. With Reduce motion on, the headless motion test finds zero running motion tweens.
5. With Reduce motion off, a placed value returns to rest within 0.6 s.
6. Cage seal fires once per newly satisfied cage, never on unchanged cages.
7. Level change slides the board and the new board's cells stagger; undo/erase do not slide.
8. Real-phone and 200% text checks are still pending and must be recorded before release.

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

Cage Hearth gives adults who like a quiet arithmetic puzzle 130 fair 4×4 boards, each with one answer, no timer and no score, for adults 40+ (primary band to test: 50–64, unverified).

## Core loop

```
read the board: a 4×4 grid of outlined cages, each with a clue such as 6× or 2÷
        |
        v
decide: which number fits this square, given its row, its column and its cage?
        |
        v
act: tap a square, then 1–4 or Erase; or Hint (press twice), Undo, Restart
        |
        v
feedback: a repeated number or impossible cage total shows a red sentence and shakes
          the square; a cage whose clue is met gets a warm seal sweep; the status line
          says what is true now
        |
        v
solve: every row, column and cage agrees  --> "A complete little mosaic!" and celebration
        |
        v
next: Next puzzle (journey), or Today's board (the shared board for the date)
```

## Level plan

130 authored boards, read from `scripts/level_factory.gd` (cage layouts and clues only; the reference solutions are checked by `tests/test_levels.gd`). The file is generated by `tools/levelgen/cage-hearth.py` (fixed seed), which also sets the order. Every board is 4×4. Board size stays at 4×4: `rules.gd` fixes 16 cells, a 4-wide index and cages of one to three squares, so a 5×5 board would need a rules rewrite and a 44 pt cell check (see "Ideas not used" below).

**Ideas.** An idea is a rule or clue type a board can add. Each board's tags are computed from its data by `board_ideas()` in the generator and `ideas_in()` in `scripts/level_plan.gd` (names in `IDEA_NAMES`). Twelve ideas:

| Board | Idea | Meaning |
| --- | --- | --- |
| 1 | `add` | a two-square + cage (any sum) |
| 2 | `eq` | a single square with a fixed digit (=) |
| 14 | `mul` | a two-square × cage |
| 26 | `sub` | a two-square − cage |
| 38 | `div` | a two-square ÷ cage |
| 50 | `tri_add` | a three-square + cage |
| 62 | `tri_mul` | a three-square × cage |
| 74 | `bigprod` | a × clue of 12 or more |
| 86 | `big_diff` | a − clue of 2 or more |
| 98 | `bigquot` | a ÷ clue of 3 or more |
| 110 | `sparse` | six or fewer cages (bigger groups) |
| 122 | `crowded` | eleven or more cages (smaller groups) |

Board 1 has one tag (`add`) and is the easiest board by score. Each later board adds at most one tag not seen earlier (checked by `tests/test_level_plan.gd`). The first new idea (`eq`) arrives on board 2, the gentlest step from the core rule: a single fixed digit is the closest clue to the sum cage. The gap between introductions is 12 boards, and the last idea arrives at board 122, which is at or after 130 − 12 = 118.

- **Introduce → test → combine:** each new idea appears on its introduction board and on each of the next three boards, except `crowded` (122): no board after it is crowded, so its test stage is missing. Combining with earlier ideas is not measured by the test.
- **Ideas not used:** a separate "cage with a unique combination" idea. Almost every two-square + (except sum 5), × , − and ÷ clue fixes its digits, and no sum-only board with all sums 6 or less is unique, so a unique-clue cage cannot be taught apart from the clue types above. Cages of four squares and 5×5 boards are not supported by `rules.gd`.
- **Same board under symmetry:** none. The clue layouts are distinct under the eight grid symmetries (`tests/test_level_symmetry.gd`, 130 distinct keys). Solutions may repeat: there are fewer 4×4 Latin squares than boards needed under the symmetries.

**Difficulty score (solver effort).** A row-major backtracking search fills cells 0–15 in order, trying values 1–4. A value is legal when it repeats nothing in its row or column and, if it completes a cage, that cage holds. Each legal placement counts one node. The search runs over the whole board with no early stop. The score is the node count. `difficulty()` in the generator and `tests/test_breathers.gd` compute the same count.

**Deduction path (G3).** `scripts/deduce.gd` solves a board without guessing: candidates 1–4 per square, removing digits already in the row or column and digits the square's cage could not use with its other squares' candidates, then placing one naked single or hidden single (row or column) at a time. `tests/test_deduce.gd` checks that every placed digit matches the reference solution. On 2026-11-30, **120 of 130** boards solve this way; boards 35, 56, 77, 92, 101, 109, 112, 115, 119 and 126 stall and need a stronger step (for example a pair, or a cage combination across two lines). They are still unique by the brute-force check. The test fails if fewer than 120 solve.

**Breathers.** Boards 9, 18, 27, …, 126 (14 of them, one per 9 boards). Each one scores below the mean of the four boards before it and below the board after it, and sits in its window (9k − 1 to 9k + 1). Checked by `tests/test_breathers.gd`, which also requires board 1 to be among the three easiest.

| Breather | Score | Mean of previous four | Next board |
| --- | --- | --- | --- |
| 9 | 51 | 55.5 | 61 |
| 18 | 64 | 69.8 | 75 |
| 27 | 77 | 83.5 | 88 |
| 36 | 90 | 98.8 | 113 |
| 45 | 97 | 112.5 | 117 |
| 54 | 113 | 123.2 | 128 |
| 63 | 124 | 135.5 | 144 |
| 72 | 137 | 149.8 | 155 |
| 81 | 151 | 163.8 | 169 |
| 90 | 163 | 176.8 | 182 |
| 99 | 175 | 189.8 | 195 |
| 108 | 187 | 203.5 | 209 |
| 117 | 200 | 217.0 | 222 |
| 126 | 209 | 227.5 | 236 |

Board 1 (Kindling Row) scores 47, the lowest of the 130; the sum-only boards cannot score lower in this pool. The first breather (9) is set just under the mean of boards 5–8. The target for a breather is 0.92 times the mean of the four boards before it, and the ramp for other boards runs from 48 to 240 across the 130 boards.

**Names.** 130 names, all distinct (checked by the generator). Six authored boards (First Ember, Warm Numbers, The Little Fire, Evening Cages, Brick Mosaic, Hearthlight) are in the candidate pool. Only Evening Cages (board 123) was chosen; the rest did not fit the idea schedule and are not in the game file.

## Content runway

Estimates only; no solve time has been measured in play. The minutes per board depend on the cage count.

| Cages per board | Boards | Estimated minutes per board (unmeasured) | Subtotal |
| --- | --- | --- | --- |
| 11 or more | 1 | 6 | 6 min |
| 8–10 | 88 | 5 | 440 min |
| 6–7 | 41 | 4 | 164 min |
| **Total** | **130** | | **610 min ≈ 10.2 hours** |

The checklist target (L7) is 10 hours for a player who plays 15 minutes a day, which is 600 minutes. The runway meets it at about 610 minutes, so 130 boards last about 41 days at 15 minutes a day. Today's board draws from the same 130, so it adds no new content.

### Content pipeline (L8)

`python3 tools/levelgen/cage-hearth.py --fresh SEED [--count N] [--out PATH]` (default N = 20) makes N new puzzles from SEED with the same builder and checks as the shipped set: exactly one Latin-square solution, every cage satisfied by the reference solution, valid cage topology, and no clue layout equal to a shipped one under the eight symmetries. It never writes into `games/`; `--out` writes JSON only to the path given. Its last line is `FRESH cage-hearth seed=<SEED> made=<N> verified=<N> shipped_duplicates=0 seconds=<T>`, and it exits 0 only when made == verified == N. Example: `--fresh 424242` gave `made=20 verified=20 shipped_duplicates=0` in 0.4 s. Fresh puzzles skip the idea schedule and breathers. The 129 names in the generator are all used by shipped puzzles, so fresh puzzles reuse them, and an adopted puzzle must be renamed if it clashes. No new hand-written content is needed. Running without `--fresh` still writes the same `level_factory.gd`, byte for byte.

## Hints, daily board and badges

- **Hints** (`scripts/hints.gd`, `scripts/hint_log.gd`): a two-press hint on the same board. The first press changes nothing: a wrong number is pointed out first; otherwise the empty square with the fewest numbers still allowed by its row, column and cage is chosen, and its cage is named ("Look at the cage marked 6× in the top row…"). The second press fills that one square through `_set_entry`, so Undo removes it. Hint is disabled once the board is solved. Reveals are counted per board on this device and shown as "Solved with N hints." Journey hints use the board number as their key (`_level_key()`); daily hints use `Daily.level_key(today)`.
- **Today's board** (`scripts/daily.gd`, `scripts/main.gd` `_toggle_daily`): one board per local date, `Daily.index_for(today, 130)`. `_enter_daily` copies the journey state and plays the daily board in that copy. Previous and Next are disabled while it is open, `_save` writes only the journey copy, and **Back to my boards** (`_leave_daily`) restores the journey board with its unlocked boards unchanged. The label under the button shows `Daily.status_text`, refreshed on every move. A solve calls `Daily.record_solve`; `_set_entry` resets `unlocked` to the journey value, so a daily board never unlocks journey boards. The streak forgives one missed day.
- **Badges and next goal** (`scripts/milestones.gd`): `_on_solved` calls `Milestones.record(board number, 130)` once per journey board, and a new milestone line is added to the solve message. The meta line under the heading (`chapter_label`, one muted line) shows the chapter on a journey board, then the badges earned and the next goal, joined by "  •  "; on Today's board only the badge part shows. Badges come at 10 (First Ten), 25 (Quarter Hundred), 50 (Half Hundred), 100 (Full Hundred) and at all 130 boards (Every Board). Daily solves do not count toward badges.
- **Undo and Restart (G4):** each undo step stores the squares and the selected square, so Undo brings both back. Restart is one undoable step (a board that is already empty adds no step); changing board or opening Today's board starts a fresh history. Undo does not restore the unlocked count, the streak or a badge: undoing the move that solves a board leaves the next board unlocked, and a badge or streak day already earned stays earned (badges are never lost by design). `tests/test_undo_fuzz.gd` runs 1,000 seeded moves with Restart mixed in (about 1 in 15) and compares state, undo depth and selection after every undo; it starts each board with at most 14 correct squares, so no move completes a board.
- **Hearth wall** (`scripts/hearth_wall.gd`, P2 / A6): under Today's board, a mosaic of 130 tiles, twenty per row (two chapters per row), drawn statically (no tweens). A solved journey board is a tile in one of the six cage tints with a small `ink` square in its centre; an unsolved board is an empty slot with a 1 px `#C9B3A4` outline; the current board has a 2 px `accent` ring (none while Today's board is open). Solved boards come from the milestone record, read without changing the shared helper. The line above it reads "Hearth wall: N of 130 tiles laid." and never mentions missing tiles. Until one tile is laid the grid is hidden and only that line shows. Tiles are 10–22 px; at a 356 px column (390 pt phone) that computes to 14 px tiles and a wall about 116 px tall (not measured on a device).

## Events

The game collects no game-specific event-funnel analytics. Store reports provide installs and crashes; shared first-party telemetry provides monthly active device counts. The events below are named by the checklist (E2); the game does not send any of them.

| Event | Where it happens in code |
| --- | --- |
| First launch | `main.gd` `_ready()`: the save file is absent, so `Progress.load_saved()` returns a fresh state. |
| Level start | `main.gd` `_load_level()`, called on launch, Previous, Next, Today's board and Back to my boards. |
| Level solve | `main.gd` `_set_entry()` calls `_on_solved()` on the move that completes the board; the solved branch of `_refresh()` shows it. |
| Level quit | No hook. The app has no quit handler, and Previous and Next change the board without a separate quit event. |
| Hint | `main.gd` `_hint()`, with the `HintLog.step()` result: nudge, reveal or mistake. |
| Daily play | `main.gd` `_enter_daily()` (start) and the daily branch of `_on_solved()` (solve, `Daily.record_solve`). |
