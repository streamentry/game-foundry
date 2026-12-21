# Akari Evening — visual, motion and accessibility system v0.2

> **Telemetry:** Configured native releases send minimal first-party usage statistics (such as app opens, sessions and active days) to count monthly active devices (a proxy for MAU). Collection is on by default with a Settings off switch; builds without telemetry configuration, Web exports and forks send nothing. No user content is sent. See [Game Foundry telemetry policy](../../docs/TELEMETRY.md).

## 1. Positioning and emotional promise

Akari Evening is an original Light Up / Akari puzzle for competent adults: place lamps so every open square is lit, no two lamps see each other, and each numbered wall gets exactly its count. The promise is a quiet evening at a desk with one lamp on, where each placed light visibly spreads across the board. It makes no memory, cognition or health claims.

**Three adjectives:** candlelit · meditative · luminous.

**Signature interaction:** placing a lamp pops the bulb and sends a short gold glow across the squares that lamp newly lights. Blocked placements shake the tapped square and keep the existing text explanation. Solving the board sends one restrained wave across the lit squares and a small burst of amber tiles.

## 2. Color tokens

Palette is a dusk room lit by one lamp: the frame is night ink, unlit squares are dim slate, and the lamps glow candle gold `#F1DFA6`, so the screen reads as the same evening as the icon (night navy, amber, lamp gold). Walls are paper blocks, so the four things on the board (wall, lamp, lit, dark) differ in shape and value, not only hue.

| Token | Hex | Use |
| --- | --- | --- |
| `bg` | `#1C1A2B` | Frame background (dusk ink) |
| `well` | `#15132A` | Board well behind the grid, a darker inset |
| `surface` | `#2F3347` | Unlit open squares (dim slate) |
| `tonal` | `#D8CDB4` | Undo, the one tonal button: soft warm fill, `ink` label |
| `lit` | `#696763` | Squares lit by a lamp, no lamp on them (slate with candle gold mixed in) |
| `lamp` | `#F1DFA6` | Lamp square (candle gold), drawn with a ☀ and a gold halo |
| `wall` | `#F6F1E3` | Wall block (paper), number in `ink` |
| `ink` | `#1C1A2B` | Text on light fills (lamp, wall, accent, disabled wall number) |
| `paper` | `#F6F1E3` | Text on dark (rules, title, status, numbers on slate) |
| `ink_muted` | `#C9C2D9` | Captions, progress hints, cross-note glyph, disabled labels |
| `accent` | `#AD7B3C` | Primary button fill, hint status text, active border |
| `accent_ink` | `#1C1A2B` | Text on accent |
| `success` | `#9BE3B9` | Solved status text (always with a check mark ✓) |
| `error` | `#F5A8A2` | Violation status text (always with a warning sign ⚠ and text) |
| `focus` | `#F6F1E3` | 3 px keyboard focus ring |
| `disabled_bg` | `#3A3E52` | Disabled buttons (label `ink_muted`) |

**Contrast (WCAG 2.x, computed):**
- `paper` on `bg`: about 15.8:1; `paper` on `surface`: about 11.4:1; `paper` on `lit`: about 5.2:1
- `ink` on `lamp`: about 13.6:1; `ink` on `wall`: about 15.3:1; `accent_ink` on `accent`: about 4.8:1
- `ink_muted` on `surface`: about 6.7:1; `ink_muted` on `disabled_bg`: about 6:1
- `success` on `bg`: about 10:1; `error` on `bg`: about 8.4:1; `accent` on `bg`: about 4.7:1
- `ink` on `tonal`: about 10.8:1 (Undo label)
- `focus` on `bg`: about 15.8:1 (the ring is non-text, still at 3:1 or more)

**State is never color-only.** Lamp = ☀ glyph on a gold square with a halo; cross note = × glyph; wall = solid paper block with its number; lit with no lamp = warm square with a • dot and a faint halo (dark = slate, no mark), and the progress text counts lit squares; solved = ✓ text; violation = ⚠ text; focus = thick ring. In grayscale the lamp and wall are the two light shapes, told apart by their glyph and number.

## 3. Typography scale

| Role | Size | Weight | Notes |
| --- | --- | --- | --- |
| Kicker (eyebrow) | 16 px | Bold | `accent` on `bg` is 3.28:1, so kicker uses `ink_muted` |
| Title | 28 px | Bold | "Light every open square." |
| Heading (puzzle name) | 16 px | Bold | `PUZZLE n OF 100` line |
| Body / instructions | 16 px | Regular | line wrap on |
| Button label | 17 px | Bold | min 54 px tall |
| Caption / hint | 16 px | Regular | `ink_muted` |
| Cell digit (wall) | 19 px | Bold | fixed numbers |
| Cell glyph (lamp / note) | 19 px | Regular | ☀ and × |

Fallback Godot font; no custom font shipped.

## 4. Spacing and layout

- **Base unit:** 4 px. Vertical rhythm 8–12 px between blocks.
- **Safe margins:** 16 px sides, 20 px top, 24 px bottom; the column scrolls on short screens.
- **Grid:** square boards from 4×4 (boards 1–18) to 7×7 (boards 85–100), 4 px gaps. Cell is 76 px at most and shrinks so the board fits 343 px, keeping cells at least 44 px on a 375-pt phone. Board is centred.
- **Min touch target:** 48 px (controls at 54 px; the reduce-motion check row at 48 px).
- **Target width:** 414×896 logical portrait; no horizontal scroll.
- **Layout order (top to bottom, one clear screen):** kicker and title; the rule paragraph (the only place the rules are stated); the heading "PUZZLE n OF 100 • name"; one muted meta line (chapter and badge goal, joined by "  •  "); the board; the progress line; the status line (blank when there is nothing to report: a conflict, a solve or a hint still show); the help line on journey board 1 only; the action row (Undo, Hint, Restart); the navigation row (Previous, Next, Today's board); Copy challenge; the daily line; the Reduce motion switch, then Sound and Vibration; the privacy line. Switches sit after the daily line, so Previous, Next and Today's board are never pushed below them.

## 5. Components

- **Board cell (open):** `surface` fill, 11 px corner, 1 px border (`paper` at 25 % alpha). The board sits on a `well` inset with 14 px corners. Normal → hover: fill lightens 8 % toward white; pressed: fill darkens 8 % toward `ink` (no raised shadow) plus the press dip; focus: 3 px `focus` ring; disabled: the cell keeps its own fill (walls never change colour).
- **Lit cell (no lamp):** `lit` fill, same border, a `paper` • dot and a faint `lamp` halo (`lamp` at 35 % alpha); the progress text counts lit squares.
- **Lamp cell:** `lamp` fill, ☀ glyph in `ink`, a `lamp` halo at 70 % alpha.
- **Cross note cell:** `surface` fill, × glyph in `ink_muted`.
- **Wall cell (fixed):** `wall` fill, `ink` number, disabled (not tappable), no focus ring.
- **Primary button (Next, after a solve only):** `accent` fill, `accent_ink` label; normal, hover +6 % lighter, pressed −8 % darker with 1 px lower offset, focus 3 px `focus` ring, disabled `disabled_bg` with `ink_muted` label. Raised: `shadow_size` 3, `shadow_color` `ink` at 18 %. Akari has no input pad, so the only filled control is Next once the board is solved; before that Next is navigation and nothing on the screen is filled.
- **Tonal button (Undo):** the one tonal action in the row: `tonal` fill, 1 px `paper` border, `ink` label, the same 54 px height as the others; hover lightens and pressed darkens the fill a little; disabled uses `disabled_bg` with `ink_muted` label; focus 3 px `focus` ring.
- **Secondary button (Hint, Restart):** outline style in the same row as Undo: transparent fill, 2 px `paper` border, `paper` label; hover and pressed add a 8 % and 16 % `paper` veil; disabled border and label `ink_muted`; focus 3 px `focus` ring. Restart ends the row, not a fill.
- **Navigation (Previous, Next before a solve, Today's board in one flow row, 16 px apart; the row wraps rather than clipping at +30 % text; Copy challenge on its own):** quiet text style: no fill, no border, `ink_muted` label, 54 px tall hit area; hover and pressed add a faint veil; focus 3 px `focus` ring.
- **Reduce-motion check row:** `CheckButton` labelled "Reduce motion", 48 px tall, `paper` label, placed after the daily line and above the Sound and Vibration switches. Its order is fixed: the switches follow it.
- **Panels:** the status block is a `surface` panel with 12 px corners and `shadow_size` 2.
- **Status banner:** a text line in the panel; `success` with ✓ when solved, `error` with ⚠ when a rule is violated, `ink` otherwise.

## 6. States

- **Idle:** open squares slate; lit squares warm; lamps gold.
- **Selected (pressed/tapped):** the square dips to 92 % scale for 90 ms.
- **Related / peer highlight:** every lit square (the lamp's reach) takes the warm `lit` fill with the gold halo, the same signal lamps use.
- **Conflict:** a lamp that shines on another lamp gets a 3 px `ink` ring (a shape, so it is not colour alone) and is named "lamp, in conflict" for screen readers; the tapped square shakes; the status line names the conflict in text ("Two lamps see each other…"); no colour-only change.
- **Completed group:** not used; Akari has no row or column completion rule.
- **Hint:** the Hint button (disabled once solved) outlines one square with the 3 px accent border and writes the reason in the status line. It never places a lamp. Any move clears it. Two rules only: a numbered wall that needs every open neighbour that can still take a lamp (that square must hold a lamp), and a numbered wall already at its count (its other open neighbours must stay dark). Cross notes are ignored by the rules, so hints stay sound whatever the player noted. If neither rule applies, the status says so.
- **Progress line:** "x of y open squares lit • n lamp(s)". Each cell's screen-reader name says its state: lamp, cross note, lit, empty, or wall needing n.
- **Solved:** all open squares lit and no lamps see each other; the status reads "All open squares lit…" with ✓; one wave and a celebration burst.

## 7. Motion system

Timings come from the shared `motion.gd` module (unchanged).

| Name | Trigger | Duration (ms) | Easing | Property |
| --- | --- | ---: | --- | --- |
| press | tap any open cell | 90 | BACK / OUT | `offset_transform_scale` 0.92 → 1 |
| pop | lamp, note or blank placed | 180 | BACK / OUT | `offset_transform_scale` overshoot → 1 |
| shake | placement rejected (conflict) | 260 | SINE / IN_OUT | `offset_transform_position` x |
| lamp glow sweep | lamp placed; newly lit squares | 260 per square, 35 ms stagger | SINE / OUT then BACK / OUT | scale 1.08 + `self_modulate` gold → white |
| intro | level load or restart | 220, 16 ms stagger (cap 420 ms) | BACK / OUT and CUBIC / OUT | scale 0.86 → 1, offset y 10 → 0, alpha |
| slide | Next / Previous | 280 | CUBIC / OUT | board `offset_transform_position` ±48 px, alpha |
| celebrate | solved | ≤ 1100, 22 pieces | CUBIC / OUT | piece position, rotation, alpha |

**Signature moment:** the lamp glow. Newly illuminated squares are found with the existing `Rules.illuminated` before and after each placement (cheap, 16 cells), and only those squares receive the sweep, so the light visibly travels outward from the lamp.

## 8. Reduced motion

- A visible "Reduce motion" `CheckButton` sits in the controls area; its value is saved to `user://settings.json` as `{"reduced_motion": bool}` and applied on load and when toggled.
- With it on, every `Motion` call applies the final state synchronously: no tweens, no offsets, no alpha ramps, no sweep, no slide.
- The celebration burst is omitted entirely (the module already skips it).
- No flashing anywhere. Gold glows are single transitions, never repeated.

## 9. Haptics, accessibility and icon

- **Haptics:** light patterns for tap, place, mistakes and solve, each switchable with Vibration; see § Sound and haptics.
- **Accessibility checklist:** each cell has an `accessibility_name` ("Row r, column c, <state>"); all controls ≥ 48 px; no timers; Undo and Restart always visible; no colour-only state; status lines carry text; keyboard focus ring on every enabled control; 200 % text still requires a real phone audit.
- **Icon and screenshots:** the existing icon (navy night, amber tiles, glowing lamp) is kept untouched. Screenshot target: initial board, a legal intermediate placement with its glow, a conflict with its text cue, and a solved board. Captures are reviewed by eye; no store copy is claimed here.

## 10. QA checklist

1. Palette hexes in `scripts/main.gd` match section 2.
2. Every required contrast pair stays at or above 4.5:1 and the status text still matches its colour and glyph.
3. Tap a blank square: press then pop; a rejected lamp shakes and the text cue stays.
4. Restart and level changes run the intro; Next/Previous slide.
5. Reduce motion on: placements, shakes, slides and solved burst all instant; state matches reduced-off.
6. Reduce motion persists across relaunch via `user://settings.json`.
7. Layout fits 414×896 with no clipped text; the board stays centred.
8. All three test files and `test_motion.gd` exit 0 with no `SCRIPT ERROR`, `Parse Error` or `ERROR:` output.
9. Restart is undoable: Restart followed by Undo returns the exact pre-restart entries (`test_scene.gd`). A 300-step seeded tap/undo fuzz returns to the exact prior state each time (about 1.5 s locally; the QA G4 target of 1,000 is not met in the headless scene test because each step rebuilds the board UI).
10. Hint soundness: following hints from a blank board on every one of the 60 boards never contradicts the authored unique solution (`test_rules.gd`). Coverage (boards with at least one hinted deduction) is printed, not promised.
11. After a solve on a board that can advance, Next reads "Next puzzle"; the status line says Tap Next. Unsolved boards keep "Next".

## Sound and haptics

- **Voice:** glass family, CC0 clips from Kenney's sound library (kenney.nl), filtered and levelled by `tools/store_catalog/sfx.py`; exact clips in `assets/sfx/sources.json`. Mid-range only (high-pass 150 Hz, low-pass 6 kHz), soft attack, quiet peaks; the solve is the loudest moment, the tap the quietest.
- **Events** (fired from `scripts/motion.gd`, so they play even with Reduce motion on):

| Event | Sound | Vibration |
|---|---|---|
| tap | light glass tick | 8 ms, light |
| place | small glass ting | 14 ms |
| error | soft low cue, never a buzzer | two 22 ms pulses |
| row / region / word complete | glass ting | two short pulses |
| solved | confirmation with a glass shimmer | three pulses, the last strongest |
| next / previous level | quiet sweep | none |

- **Control:** separate **Sound** and **Vibration** switches sit under Reduce motion and are saved on the device (`user://feedback.json`). Both default on. The game is fully playable muted; on iOS the ring/silent switch is respected.

## Promise

Akari Evening gives an adult who likes a quiet logic puzzle one honest board with one answer, placed by hand, with no timer, for adults 40+ (primary band to test: 50–64, unverified).

## Core loop

```
read the board (walls with their numbers, lit squares, lamps already placed)
        |
        v
decide: pick an open square that must hold a lamp, or one that must stay dark
        |
        v
act: tap an open square  ->  lamp (☀)  ->  cross note (×)  ->  blank
     (Undo, Hint, Restart available at any time)
        |
        v
feedback: the lamp pops and a gold glow sweeps the squares it newly lights;
          a lamp that sees another lamp shakes and the status line says why
        |
        v
solve: every open square lit, no two lamps see each other, every wall
       has its count  --->  ✓ status line, one wave, amber burst
        |
        v
next: Next puzzle (journey), or Today's board (one shared board a day)
```

## Level plan

One hundred authored boards, read from `scripts/level_factory.gd`. The generator `tools/levelgen/akari-evening.py --write` writes that file deterministically, so it is the source of truth; never edit the boards by hand. Each board has exactly one solution, proven by the exhaustive solver in `scripts/rules.gd` (`count_solutions`) and checked for all 100 boards in `tests/test_levels.gd`. The rules never change: lamps light their row and column until a wall, no two lamps may see each other, and each numbered wall counts its lamps among its open sides.

**Sizes (size bands):** 4×4 for boards 1–18, 5×5 for 19–40, 6×6 for 41–84, 7×7 for 85–100. The size starts are fixed by the breather rule below.

**Ideas (one at a time, L5):** `scripts/level_plan.gd` (`LevelPlan.ideas_in`) computes each board's ideas from the board data: its size, its numbered walls and its reference lamps. Board 1 has none (4×4, clues 1 and 2 only). Every later board adds at most one idea not seen before. Each new idea is used again on the next two boards, then mixed with earlier ideas.

| Board | New idea | What it is | Used again on |
| ---: | --- | --- | --- |
| 2 | corner | a numbered wall in a corner square | 3, 4 |
| 10 | zero | a numbered wall with 0 (no lamp may touch it) | 11, 12 |
| 19 | big5 | the first 5×5 board | 20, 21 |
| 25 | touch | two numbered walls side by side | 26, 27 |
| 31 | three | a numbered wall with 3 lamps around it | 32, 33 |
| 37 | isolated | an open square boxed in by walls or the edge; its lamp is forced | 38, 39 |
| 41 | big6 | the first 6×6 board | 42, 43 |
| 47 | four | a numbered wall with 4 lamps around it | 48, 49 |
| 53 | corridor | a full row or column with no walls | 54, 55 |
| 59 | crowded | ten or more numbered walls | 60, 61 |
| 65 | many | eight or more lamps in the solution | 66, 67 |
| 77 | centre | a numbered wall in the middle 2×2 of a 6×6 or 7×7 board | 78, 79 |
| 85 | big7 | the first 7×7 board | 86, 87 |
| 97 | very_crowded | sixteen or more numbered walls | 98, 99 |

- **Gaps:** 8, 9, 6, 6, 6, 4, 6, 6, 6, 6, 12, 8, 12. No gap is above 12, and the last new idea (board 97) falls after board 88.
- **Not an idea:** unnumbered walls. The rules need every wall to carry a number, so that would be a rule change and is not in this round. A border wall is not an idea either, since on a 4×4 board every non-corner wall is on the border, and making it an idea would leave the first boards with no legal layout.
- **Supply:** the 4×4 band is small. The sampler finds 2 distinct tag-free boards, 12 with corners only, and about 65 with corners and zeros (counted up to the 8 symmetries). That is why the first idea arrives at board 2 and the second at board 10.
- **Breathers (QA checklist L6):** boards 9, 18, 27, 36, 45, 54, 63, 72, 81, 90, 99.
  - Difficulty score (`LevelPlan`, `tests/test_breathers.gd`): open squares + lamps + 2 per idea. Lower is easier. Board 1 scores 16, among the three easiest.
  - A breather scores below the mean of the four boards before it in the same size band, and below the board after it. Breathers and idea-introducing boards take the lowest-scoring candidate of their pool, while the other boards take the highest, so the easy boards form troughs.
  - Scores: 9 (17), 18 (18), 27 (29), 36 (28), 45 (42), 54 (45), 63 (42), 72 (43), 81 (43), 90 (60), 99 (52).
  - The score counts the data; it is not a playtested difficulty. In the 4×4 band it separates boards little (16 to 19), so the breathers at 9 and 18 are the weakest.
- **Names:** 100 names, each distinct (checked in `tests/test_levels.gd`), drawn from evening, household and seasonal things.
- **No duplicate boards (L3):** `tests/test_level_symmetry.gd` finds no pair equal under the 8 rotations and reflections, with the wall numbers compared as they are. All 100 keys are distinct.

## Content runway

Estimates only; no solve time has been measured in play.

| Board size | Boards | Estimated minutes per board (unmeasured) | Subtotal |
| --- | --- | --- | --- |
| 4×4 | 18 | 3 | 54 min |
| 5×5 | 22 | 5 | 110 min |
| 6×6 | 44 | 8 | 352 min |
| 7×7 | 16 | 10 | 160 min |
| **Total** | **100** | | **676 min ≈ 11.3 hours** |

The checklist target (L7) is 10 hours for a player who plays 15 minutes a day, which is 600 minutes. **The runway is about 76 minutes over the target** on these estimates. The 5×5 and 6×6 starts (19 and 41) are the earliest the breather rule allows, and moving the 7×7 start anywhere in its allowed range (82 to 86) changes the total by under 10 minutes, so the gap is not a scheduling choice. Closing it needs cheaper per-board estimates or fewer boards, which the data does not support. At 15 minutes a day the 100 boards last about 45 days. Today's board draws from the same 100, so it adds no new content.

**Content pipeline (L8).** `python3 tools/levelgen/akari-evening.py --fresh SEED [--count N] [--out PATH]` makes N new boards (default 20) from another seed, with the same board builder and the same checks as the shipped boards (unique solution, rules, no duplicate under the 8 symmetries, no board equal to a shipped one). It writes nothing under `games/`; `--out` writes JSON only to a path the caller names. Its last line is `FRESH akari-evening seed=<SEED> made=<N> verified=<N> shipped_duplicates=0 seconds=<T>`, and it exits 0 only when made equals verified equals N. A run with seed 20261201 gave `FRESH akari-evening seed=20261201 made=20 verified=20 shipped_duplicates=0 seconds=2.0`. Fresh boards use the size bands and every idea, but not the idea schedule or breather rule. Their names are built from words in the shipped names, which is a placeholder until the team writes new names; the boards are not in the game.

## Hints, daily board and badges

- **Hints** (`scripts/hints.gd`, `scripts/hint_log.gd`, `Rules.hint` in `scripts/rules.gd`): a two-press hint. Press one names a mistake (a lamp off the solution, or a cross on a lamp square) or the numbered wall that forces the next square; the board does not change, and the square is highlighted until the next move. `Rules.hint` is a calm deduction that never places a lamp by itself: a numbered wall still needing exactly as many lamps as it has open sides that can take one, or a wall already at its count whose open sides must stay dark. Press again on the same board and that one step is made through the normal tap path: a lamp, or a cross note for a square that must stay dark, so Undo removes it. When no forced deduction is visible, the second press falls back to `Hints`' next lamp. Hint is disabled once the board is solved. Reveals are counted per board on this device and shown as "Solved with N hints."; nudges are not counted. Journey hints use the board number as their key; daily hints use `Daily.level_key(today)` (`_level_key()` in `main.gd`).
- **Today's board** (`scripts/daily.gd`, `scripts/main.gd` `_toggle_daily`): one board per local date, `Daily.index_for(today, 100)`. Pressing it copies the journey state, plays the daily board in that copy, and disables Previous and Next. Only the copy changes; `_save()` writes the saved journey while the daily board is open, so its position and unlocked boards are never moved. Pressing **Back to my boards** returns to the journey board. The label under the button shows `Daily.status_text`, refreshed on every move. A solve calls `Daily.record_solve`; the streak forgives one missed day.
- **Badges and next goal** (`scripts/milestones.gd`): each journey solve calls `Milestones.record(board number, 100)`; a new milestone line is added to the solve message. A line under the heading shows the badges earned and the next goal, joined by "  •  ". Badges come at 10 (First Ten), 25 (Quarter Hundred), 50 (Half Hundred) and at all 100 boards (Every Board). Daily solves do not count toward badges. Every Board is the 100-board milestone of the checklist: it is earned only by solving all 100 boards.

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

- **Source of the order:** `tools/levelgen/akari-evening.py --write` writes `scripts/level_factory.gd` (boards and `COUNT`). Run it without `--write` to verify: unique solutions, no duplicate under the 8 symmetries, the idea schedule, the gaps and the breather rule. Its output is the schedule and runway shown above.
