# Nonogram Canvas — visual and interaction system v0.2

> **Telemetry:** Configured native releases send minimal first-party usage statistics (such as app opens, sessions and active days) to count monthly active installs (a proxy for MAU). Collection is on by default with a Settings off switch; builds without telemetry configuration, Web exports and forks send nothing. No user content is sent. See [Game Foundry telemetry policy](../../docs/TELEMETRY.md).

## Promise

A calm, offline picture-cross: you work out a small picture from its row and column numbers and watch it appear, with no timer, account or ads. For adults 40+ (primary band to test: 50–64, unverified).

## Core loop

```
 read clues (runs of filled squares in each row and column)
      |
      v
 decide: which line is forced? (Hint shows the line; the board does not change)
      |
      v
 act: tap a square (filled -> crossed empty -> unknown), Undo, Restart, Next
      |
      v
 feedback: the square pops; a line that matches its clue sweeps once;
           "n/10 clue lines match" (n/12 on 6x6) updates
      |
      v
 solve: every line matches -> "Picture revealed!", burst, then the streak
           (Today's board) or badge line (journey)
      |
      v
 next: the next unlocked board, or Back to my boards   ----> read clues
```

## 1. Positioning and emotional promise

A quiet picture-cross for competent adults: you deduce a small picture from its row and column numbers and watch it appear. The promise is calm certainty. Every line you finish is confirmed in place, and nothing punishes a wrong mark, so exploring stays cheap. No health, memory or cognitive claims.

**Three adjectives:** patient · pictorial · warm.

**Signature interaction: line lock.** When a row or column first matches its clue, its own squares sweep once in order along that line (the glow runs from the first square to the last) and its clue numbers stay put. The lock is a fact about the clue, not decoration: it happens once per line, never again on untap, and it is always paired with the text count "n/10 clue lines match" (n/12 on 6×6).

**Palette source:** the icon (coral tiles on a cream card over slate). The game uses the same family: cream paper, slate ink, a deeper coral for filled squares so white text clears 4.5:1.

## 2. Color tokens

| Token | Hex | Use |
| --- | --- | --- |
| `bg` | `#F7F0E1` | Frame background (cream paper) |
| `surface` | `#FFFBF2` | Unknown squares, raised panels |
| `surface_alt` | `#EAE1CB` | Undo's tonal fill (the one tonal button, 1 px ink border) |
| `ink` | `#27343D` | Body text, clue numbers, empty-square marks |
| `ink_muted` | `#5B6670` | Eyebrow, captions, crossed-square mark |
| `accent` | `#C4452F` | Filled squares, primary button (Next after a solve), kicker text |
| `accent_hover` | `#B23E29` | Primary button hover |
| `accent_pressed` | `#A83A27` | Primary button pressed |
| `accent_ink` | `#FFFFFF` | Text and ■ glyph on accent |
| `tray` | `#E6DCC6` | The board tray: a raised card with a soft shadow under the grid |
| `ink_disabled` | `#7A848D` | Disabled quiet navigation text (3.36 : 1 on paper, dimmer than the enabled `ink_muted` link) |
| `success` | `#2F6B5A` | Completed-status text and border (with the words "Picture revealed!") |
| `error` | `#A32A2A` | Rejected-input text (with words); none fires in normal play |
| `focus` | `#2B5F8C` | 3 px focus ring on every control and square |
| `border` | `#6F7A83` | Square and button outlines |
| `glow` | `#F7C9A6` | Line-lock sweep tint (self_modulate only) |

**WCAG contrast (computed):**
- `ink` on `surface`: 12.36:1; on `surface_alt`: 9.81:1 (both pass).
- `accent_ink` on `accent`: 4.95:1; on `accent_hover`: 5.81:1; on `accent_pressed`: 6.36:1 (pass).
- `error` on `surface`: 6.96:1; `success` on `surface`: 6.03:1 (pass).
- `accent` on `surface`: 4.80:1 (pass, used for filled squares, the primary button and kicker). Hint text is `ink`, never `accent` or `error`, so a hint never reads as a mistake.
- `ink_disabled` on `paper`: 3.36:1 (pass the 3:1 rule for disabled navigation).
- `surface` squares on `tray`: 1.32:1; the squares are told apart by their fills (filled, crossed and unknown differ in shape, not only tone).
- `ink_muted` on `surface_alt`: 4.51:1 (pass, the lowest text pair).
- `focus` on `surface`: 6.52:1; `border` on `surface`: 4.25:1 (non-text boundary, above 3:1).

**State is never color-only.** Filled = accent fill + ■ glyph; crossed = × glyph on surface; unknown = · glyph; completed line = numbers plus words "n of 10 clue lines match" (n of 12 on 6×6); solved = "Picture revealed!" text in `success`. Focus is a ring, not a tint.

## 3. Typography scale (px, default fallback face, regular weight)

| Role | Size | Weight | Notes |
| --- | --- | --- | --- |
| Eyebrow | 14 | regular | `ink_muted`, uppercase |
| Title | 28 | regular | "Let the picture appear." |
| Heading (puzzle name) | 16 | regular | `PUZZLE n OF 130 • name` |
| Body / status | 15 | regular | instructions and status |
| Cell glyph | 22 | regular | ■ × · on 55 px (5×5) or 48 px (6×6) squares |
| Button label | 17 | regular | min height 54 |
| Caption | 14 | regular | tap rule, footer |
| Clue number | 16 | regular | fits three numbers in 48 px (6×6) and 55 px (5×5) |

Type is never below 16 px outside the clue numbers. Body text wraps; nothing is set in a fixed-height box.

## 4. Spacing and layout

- Base unit: 4 px. Screen margins 16 px sides, 20 px top, 24 px bottom.
- Column rhythm 12 px; control row gap 8 px; grid gap 4 px.
- Square 55×55 px on 5×5 and 48×48 px on 6×6; clue cells match the square size. Grid width is 6×55 + 5×4 = 350 px on 5×5 and 7×48 + 6×4 = 360 px on 6×6, both inside 414 px with margins. Boards are capped at 6×6 so 16 px clue text fits beside 44+ px squares.
- Clue lines per board: 2 per row/column group, so 10 on 5×5 and 12 on 6×6.
- Min touch target 48 px (buttons 54 px, squares 55 px, the Reduce motion row 48 px).
- Content scrolls vertically on short screens; no horizontal scroll.

## 5. Components

- **Board tray:** the grid sits on a `tray` card, 10 px inside, radius 12, with a 6 px soft shadow (y 3, black at 14 %). It is the only raised surface on the board screen.
- **Board square:** 55 px (5×5) or 48 px (6×6), radius 12, `surface` fill, no outline (the tray and the fills separate the squares). Normal → hover (fill +6 % light) → pressed (fill −8 %) → focus (3 px `focus` ring, inset) → disabled (not used for play squares). Filled: `accent` fill, `accent_ink` ■. Crossed: `surface`, `ink` ×.
- **Clue number:** bold `ink` numbers on a `surface_alt` cell with a 1 px `ink` border, radius 10. No pointer response (disabled). A matched line's cell goes `paper` with a 3 px `success` edge on the board side; the row and column of the current square get a 2 px `focus` edge (section 6). 16 px, bold system sans (weight 700).
- **Primary button (Next, only after a solve):** `accent` fill, `accent_ink` label, radius 12, raised: 3 px shadow at y 2, `rgba(0,0,0,0.14)`. Hover `accent_hover`; pressed `accent_pressed` with shadow 0; focus 3 px `focus` ring. Until the board is solved the board itself is the primary group and no control is filled.
- **Tonal button (Undo, the one tonal control):** `surface_alt` fill, 1 px `ink` border, `ink` label, radius 12; hover `surface`; pressed `surface_alt` with a 2 px border; disabled keeps the tonal fill with a 1 px `border` edge and `ink_muted` label, so the shape reads on first view.
- **Button order:** Undo, Hint, Restart. Restart is always last.
- **Secondary (outline) buttons (Hint, Restart, Tap mode):** `bg` paper fill, 2 px `ink` border, `ink` label, radius 12, no shadow. Hover `surface`; pressed `surface_alt`; disabled 1 px `border` with `ink_disabled` label; focus ring. Hint is never filled.
- **Quiet buttons (Previous, Next before a solve, Today's board, My pictures, Copy challenge):** no fill, no border, `ink_muted` label (5.2:1 on `bg`), 54 px min height; disabled = `ink_disabled` label, so it looks unavailable but stays at 3:1; focus ring.
- **Reduce motion row:** `CheckButton`, 17 px `ink` label, 48 px min height, focus ring.
- **Status line:** the one status line under the board, plain text (no card). A hint sentence is `ink`; `error` is for real mistakes only. Idle: "n of m clue lines match.  •  k of 25 squares marked." (the two counts). A hint or a solve replaces the counts with its message; when all clue lines match it becomes `success` and says "Picture revealed!". Text always carries the meaning.
- **Help line:** "Tap a square: filled → crossed empty → unknown." in `ink_muted`, shown on the first journey board only; it is the only line under the status line.
- **Meta lines:** the chapter line under the heading, on journey boards only ("Chapter 1 of 10 · Dawn Terrace"); the badge goal line under it, on both boards ("10 more boards to the First Ten badge.", or the badge goal alone on today's board).
- **Panels:** no card chrome except the board tray (above) and the first-board coach card; everything else sits directly on `bg`.

## 6. States

- **Idle:** unknown squares `surface`, clue numbers `ink`.
- **Selected (touch down):** the square dips (press motion) and shows pressed fill; no persistent selection exists.
- **Related / peer:** the row and column clue cells of the square last tapped get a 2 px `focus` ring (run 20261204-1903), so the eye finds the clues that apply.
- **Conflict:** none in normal play. The game accepts any mark and checks constraints only when counts change, so there is nothing to flag. A rejected input (out-of-range value) would shake the square and use `error` text.
- **Completed line:** line-lock sweep once; the count text increments; the line's clue cell then stays quiet: `bg` fill, `ink_muted` numbers (4.51:1+), a 3 px `success` edge on the side facing the board, and ", done" in its accessibility name. Undo returns it to normal.
- **Solved:** all clue lines match and no square is unknown. Status turns `success` with "Every row and column matches. Picture revealed! You drew: <name>."; crossed squares drop their × so only the coral picture shows on paper (accessibility names still say "crossed empty"; Undo brings the marks back); celebrate burst, then the sweep wave over all squares in reading order.

## 7. Motion system

Shared timings from `scripts/motion.gd`; no game-specific durations.

| Name | Trigger | Duration ms | Easing | Property |
| --- | --- | --- | --- | --- |
| press | Square tapped (any outcome) | 90 | BACK / OUT | `offset_transform_scale` 0.92 → 1 |
| pop | Mark changed (filled, crossed, unknown) | 180 | BACK / OUT | `offset_transform_scale` 1.16×/0.90× → 1 |
| shake | Rejected input | 260 | SINE / IN_OUT | `offset_transform_position` x ±7 px, damped |
| sweep (line lock) | Row/column first matches its clue | 35 stagger, 260 total per square | SINE / OUT then BACK / OUT | `offset_transform_scale` 1.08, `self_modulate` to `glow` and back |
| intro | Level load, Restart | 16 stagger (cap 420), 220 | BACK / OUT scale; CUBIC / OUT position, alpha | scale 0.86 → 1, y +10 → 0, alpha 0 → 1 |
| slide | Next / Previous | 280 | CUBIC / OUT | board `offset_transform_position` ±48 px x, alpha 0 → 1 |
| celebrate | Solved | ≤ 1100, 22 pieces | CUBIC / OUT | piece position, rotation, alpha (freed after) |

**Signature moment (line lock):** a completed line sweeps only its own squares, from first to last, so the eye follows the clue it just satisfied. Solved adds the full-board reading-order wave and one soft burst; no flashing, no strobe.

Level change never waits on animation: the new puzzle is applied first, then `slide_swap` runs.

## 8. Reduced motion

A visible `CheckButton` "Reduce motion" in the control area persists to `user://settings.json` as `{"reduced_motion": bool}`. When on, every motion call applies its final state synchronously: no tweens, no slide, no stagger, no sweep glow, and no celebration burst. Completion is still shown by the words "Picture revealed!" and the count. Nothing flashes at any setting.

## 9. Haptics, accessibility, icon and screenshots

- **Haptics:** light patterns for tap, place, mistakes and solve, with a Vibration switch; see § Sound and haptics.
- **Sound:** none.
- **Accessibility checklist:** every square has an `accessibility_name` with row, column and state in words ("filled", "crossed empty", "unknown"); all controls have focus rings; touch targets ≥48 px; type ≥16 px outside clue numbers; text pairs ≥4.5:1; no color-only state; Reduce motion present. Still required on real devices: VoiceOver/TalkBack traversal, 200% text, and a 40+ tester session.
- **Icon:** keep the icon as-is (coral tiles, cream card, slate ground). The palette above is its in-game counterpart; do not change the icon files.
- **Screenshots (store, later):** initial board with clue headers; a legal intermediate state with crossed squares; a line-locked state showing the count; the solved state with "Picture revealed!".

## 10. QA checklist

1. Tap, pop and press behave on every square; a line lock fires once per line and never on untap.
2. Reduce motion on: taps, Next, Previous and Restart produce no tween (`Motion.running` is 0 right after a tap).
3. Reduce motion off: a tap starts motion and the square returns to rest within 0.6 s.
4. Solved state shows "Picture revealed!" in text with `success`, in both motion settings.
5. At 414×896, no clipped clue numbers or buttons; scroll reaches the footer.
6. Focus ring visible on every button and square when navigated by keyboard.
7. Every text pair in section 2 still meets its ratio after any color change (recompute).
8. Headless tests (`test_rules`, `test_progress`, `test_scene`, `test_motion`) exit 0 with no `SCRIPT ERROR`, `Parse Error` or `ERROR:` lines.

## Level plan

Source: `scripts/level_data.gd`, 130 boards in play order, written by `python3 tools/levelgen/nonogram-canvas.py --write`. Boards 1–60 are 5×5, boards 61–130 are 6×6. Every board has exactly one solution, and line logic alone solves it (no guessing; the hint solver finishes every board, so every reveal has a line reason). No two boards match under rotation or reflection; names are distinct (`tests/test_levels.gd`, `tests/test_level_symmetry.gd`).

**Pool and selection.** The generator checks about 146 candidate 5×5 pictures and 133 candidate 6×6 pictures (unique, line-solvable, distinct) and chooses 130 with a seeded search over plans (deterministic: the same command gives the same file). Board 1 is the easiest board that uses only the core idea.

**Ideas.** An idea is what a board asks the player to handle. `scripts/level_plan.gd` `ideas_in()` derives the tags from each board's clues (and solution, for corner and hollow); `tools/levelgen/nonogram-canvas.py` `tags_of()` is the same rule set. Line logic is the core: `overlap` is board 1's only idea, and full lines and two-block lines are part of it, not separate ideas. The 13 ideas arrive at fixed boards: the first new idea is the gentlest one, a block of four or more squares (one clue number, the closest step from the core rule), on board 2; then the rest every 9–12 boards to board 118:

| Board | Idea introduced | Meaning |
| --- | --- | --- |
| 1 | overlap | Flag — core line logic: a clue alone fixes some filled squares (full lines included) |
| 2 | long_block | Pear Five — a block of four or more squares |
| 12 | dense | Round Tree — 60 % or more filled |
| 22 | edge_filled | Trophy — an end square fixed by a clue that is not a full line |
| 32 | three_block | Pot — a line with three blocks |
| 42 | zero_line | Hat Small — an empty line (clue 0, shown as "0") |
| 52 | sparse | Small Tree — 30 % or less filled |
| 61 | size6 | Arrow Six — first 6×6 board |
| 73 | wide_block | Kite — a block of five or more squares |
| 85 | paired_blocks | Mouse Ear — a line with two blocks of two or more |
| 97 | several_rounds | Bird Perched — line logic needs three passes |
| 109 | corner | Pillar — a corner square filled (6×6 only) |
| 118 | hollow | Envelope Six — the centre squares empty |

Gaps between introductions after board 1: 1 (to board 2), then 10, 10, 10, 10, 10, 9, 12, 12, 12, 12, 9 boards. Each introduced idea is used again on later boards (test, then combine). Boards between introductions use only ideas already seen. The empty-line idea stays at 42: at board 2 the pool of 5×5 pictures whose only ideas are line logic and an empty line is too small, so the generator searches for the next gentlest idea that the pool can carry. The generator's `check_plan` and `tests/test_level_plan.gd` both assert that the first new idea after board 1 is on board 2 or 3.

**Ramp (L4).** No board is a spike: board i is a spike when its score is above max(1.25 × next, next + 1), next = the hardest of the five boards after it. `tests/test_breathers.gd` checks this and prints `ramp spikes=0 worst_ratio=1.019`.

**Breathers.** Boards 9, 18, 27, …, 126 each score lower than the mean of the 4 boards before them in the same size band and lower than the board after. Score = size × 1000 + line rounds × 100 + clue runs + 20 × ideas (lower is easier). The per-idea term is new this round: without it, five boards with empty or long lines are easier than any line-logic-only board, so board 1 could not be among the three easiest.

| Position | Score | Same-band prior-4 mean | Next board |
| --- | --- | --- | --- |
| 9 | 5130 | 5205 | 5232 |
| 18 | 5154 | 5176 | 5232 |
| 27 | 5150 | 5162 | 5254 |
| 36 | 5150 | 5189 | 5192 |
| 45 | 5152 | 5178 | 5190 |
| 54 | 5169 | 5213 | 5198 |
| 63 | 6152 | 6255 | 6272 |
| 72 | 6192 | 6286 | 6292 |
| 81 | 6194 | 6291 | 6292 |
| 90 | 6216 | 6264 | 6294 |
| 99 | 6216 | 6333 | 6310 |
| 108 | 6194 | 6308 | 6218 |
| 117 | 6192 | 6224 | 6341 |
| 126 | 6192 | 6249 | 6260 |

**Not done: 7×7.** `rules.gd` caps boards at 6×6 and the layout (`main.gd` `_cell_px`) gives 48 px squares. A 7×7 board needs 44 px squares, a narrower clue column and clue stacks of up to three numbers at 16 px, which is a layout change in the shared display code. Not attempted this round.

## Content runway

- Estimates, not measured: 3 minutes per 5×5 board and 6 minutes per 6×6 board. 60 × 3 + 70 × 6 = 180 + 420 = 600 minutes, about 10 hours.
- Checklist target: 10 hours at 15 minutes a day. **Met on the estimate**, not measured.

## Content pipeline (L8)

New boards: `python3 tools/levelgen/nonogram-canvas.py --fresh SEED [--count 20] [--out PATH]`. Fresh boards come from `RESERVE_PICTURES` in the generator: 16 hand-drawn 5x5 and 16 hand-drawn 6x6 pictures, each with its own Title Case name (for example "Dinner Fork", "Fire Hydrant"). They are drawn in an order shuffled by SEED, and no squares are flipped. Each picture must pass the same checks as the shipped set: playable, a unique solution by exhaustive search, line-logic solvable, distinct under symmetry from every shipped picture, and the stored-board verification. A picture that fails any check is skipped, and a picture whose name matches a shipped board is refused at start-up. The command writes nothing under `games/`; `--out PATH` writes JSON to that path only. The last line is `FRESH nonogram-canvas seed=<SEED> made=<N> verified=<N> shipped_duplicates=0 seconds=<T>`, with exit 0 only when made equals verified equals N. The reserve pictures are not art-reviewed; review them before use. Adding more reserve pictures is the way to get more fresh boards.

## Hints, daily board and badges

- **Hint** (`scripts/hints.gd`, `scripts/hint_log.gd`). Two presses on the same board. The first press nudges: it names the row or column to look at and why, or points at a wrong mark, and nothing on the board changes. The second press, with the board unchanged, reveals one square through the normal undoable move. Hints are free and unlimited. Reveals are counted per board on this device and shown on the solve message ("Solved with 2 hints."). Every board is finished by line logic, so every reveal names a line and its clue.
- **Today's board** (`scripts/daily.gd`, `_daily_pressed()` in `scripts/main.gd`). In the quiet navigation row with Previous and Next. It plays `Daily.index_for(today, 130)` in a daily session. The journey level, unlocks and saved progress are never changed; Previous and Next are off during the visit. Today's marks are kept for that visit only and are not saved as journey progress. Hints use the key `Daily.level_key(today)`. A solve calls `Daily.record_solve`, which keeps a streak with one grace day, and refreshes the label ("Today's board is solved." plus the streak from two days). The label is 16 px. Daily solves do not count toward badges.
- **Badges** (`scripts/milestones.gd`). Each journey solve calls `Milestones.record(level number, 130)`; a new badge adds a line to the solve message. Badges at 10 ("First Ten"), 25 ("Quarter Hundred"), 50 ("Half Hundred") and 130 ("Every Board"). A badge line under the heading shows earned badges and the next goal, 16 px. Undo does not remove a solved board from the count.

## Events

The game collects no detailed gameplay analytics and sends no detailed gameplay events off the device. Store reports provide installs and crashes; shared first-party telemetry provides monthly active install counts. The points where each checklist event happens in code:

| Event | Where |
|---|---|
| First launch | `_ready()` in `scripts/main.gd`; `Progress.load_saved()` returns a fresh state when `user://nonogram_canvas_v1.json` does not exist (`scripts/progress.gd`) |
| Level start | `_load_level()` in `scripts/main.gd`, called on launch, Next, Previous and Today's board |
| Level solve | `_set_entry()`: the board changes from unsolved to solved, then `_record_solve()` |
| Level quit | Not implemented. The game saves after every change (`_save()` in `_set_entry`, `_undo`, `_restart`, `_next`, `_previous`); there is no quit event |
| Hint | `_hint()`, through `HintLog.step()` (nudge or reveal) |
| Daily play | `_daily_pressed()` on entering Today's board; `Daily.record_solve` in `_record_solve()` on a daily solve |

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

## Added in run 20261204-1903 (proposal, not player-validated)

- **Tap mode** (`scripts/tap_mode.gd`). A secondary button under the tap caption cycles "Tap: ■ × · cycle" (default, unchanged behaviour) → "Tap: ■ fill" (unknown/crossed → filled, filled → unknown) → "Tap: × cross" (unknown/filled → crossed, crossed → unknown). Saved in `user://settings.json` as `"tap_mode"` (0–2); files without the key load as cycle.
- **My pictures** (`scripts/gallery.gd`). A button under Today's board opens a read-only full-screen sheet: count "n of 130 pictures", chapter line, 10 thumbnails per chapter (solved: the picture in `accent` on `surface_alt` squares with its name; not solved: "?" and "Board n"), chapter arrows and Close (focus returns to the button). Solved = boards below `unlocked` plus journey keys in `user://milestones.json`, so older saves show past solves. Never saves or changes the journey.
- **First-board coach** (`scripts/coach.gd`). A one-line card above the board on journey board 1 only: "Step 1 of 3: Tap a square to fill it." → (first fill) "Step 2 of 3: Tap a filled square again to cross it out as empty." → (first cross) "Step 3 of 3: Make every row and column match its numbers." → gone on solve, Next, Today's board or "Got it" (48 px). Done is saved in `user://coach.json`; a save that already unlocked board 2 never shows it. Never blocks input.
