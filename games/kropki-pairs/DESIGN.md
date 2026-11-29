# Kropki Pairs — design spec (v0.2, upgrade)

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

Derived from the icon: navy background `#242949`, slate tile `#4D547F`, gold dot `#EABB3A`.
The gold is too light for text on paper, so the focus ring uses a deepened gold.

| Token | Hex | Use |
| --- | --- | --- |
| `bg` | `#F3F4F8` | Page background (cool paper) |
| `surface` | `#FFFFFF` | Editable cells, keypad keys on white |
| `surface_alt` | `#E3E7F2` | Given (fixed) cells, secondary buttons |
| `ink` | `#242949` | Clues, body text, labels (icon navy) |
| `ink_muted` | `#4A5170` | Captions and helper text |
| `accent` | `#4D547F` | Primary buttons, selected-cell border, placed-digit marks |
| `accent_ink` | `#FFFFFF` | Text on accent |
| `success` | `#1E6B55` | "Sealed" and "Solved" status text (always with words) |
| `error` | `#A3322E` | Rule-conflict status text (always with words and shake) |
| `focus` | `#9A6A00` | 3 px focus ring (deepened gold; the icon's `#EABB3A` fails 3:1 on paper) |

**Contrast (WCAG 2.2, computed):**

- ink / surface **14.11:1**; ink / surface_alt 11.41:1 (both ≥ 4.5:1)
- accent_ink / accent **7.27:1** (≥ 4.5:1)
- error / surface **6.88:1** (≥ 4.5:1)
- success / surface 6.38:1; ink_muted / surface_alt 6.28:1
- focus / bg **4.31:1**, focus / surface 4.73:1 (non-text, ≥ 3:1)

**State is never color-only.** Conflict = red text "Repeated number..." + shake + outline.
Sealed = gold glow + the word "sealed" in the status line. Given = `surface_alt` fill,
the digit is never editable (disabled) and the caption says "fixed". A dot's ring is solid green
when its rule holds and dashed red when the rule is broken.

## 3. Typography scale (system font, px)

| Role | Size | Weight | Notes |
| --- | --- | --- | --- |
| Title | 28 | regular (system) | Screen title "Numbers in conversation." |
| Heading | 16 | regular | Puzzle line, buttons |
| Body | 15 | regular | Rules and status |
| Caption | 12–14 | regular | Eyebrow label 12, helper text 13–14 |
| Cell digit | 17 | regular | Editable and given digits; caption line 14 |

No custom font is shipped, so weight is carried by size and colour, not by bold faces.

## 4. Spacing and layout

- Base unit 4 px. Screen gutters 16 px. Section rhythm 12 px.
- Board cells 76 px square, grid gap 4 px. Keypad gap 7 px.
- Safe margins: 20 px top, 24 px bottom inside a scroll container; layout must fit 414×896.
- Minimum touch target 48 px; every button is 54 px tall.

## 5. Components

- **Board cell (editable):** `surface` fill, 1 px `#B5C2BE` border, radius 10. Selected: 3 px
  `accent` border and a 4 px soft shadow.
- **Given cell:** `surface_alt` fill, disabled but with full-contrast ink text.
- **Keypad (1–4):** primary style, 54 px. Erase and Restart use secondary style.
- **Primary button:** `accent` fill, `accent_ink` text, radius 12, shadow 4 px at 25 % `ink`.
  - normal: `accent`; hover: `accent` darkened 6 %; pressed: darkened 12 %, shadow 0;
  - focus: 3 px `focus` ring; disabled: `accent` at 40 % alpha (text stays readable).
- **Secondary button:** `surface_alt` fill, `ink` text, radius 12. Same state pattern with
  lightened/darkened fills.
- **Reduce-motion toggle:** `CheckButton` labelled "Reduce motion", 48 px tall, in the
  controls area under the action row.
- **Panels:** `surface` cards with radius 14 are not used; the layout stays on `bg`.
- **Status banner:** single 15 px line under the board; text carries the meaning.

## 6. States

- **Idle:** no selection; first editable cell is selected at load.
- **Selected:** accent border 3 px + shadow; inspector names the dots touching the square.
- **Related / peer:** dot-neighbour squares get the inspector text only (no colour change).
- **Conflict:** the placed cell shakes; status line "Repeated number or broken W/B dot rule."
- **Completed group:** a full valid row or column is "sealed" (gold wave, status says "sealed").
- **Solved:** all groups sealed, grid celebration, status "Solved!".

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

- **Voice:** soft piano in C major, original sounds synthesized by `tools/store_catalog/sfx.py` (no samples). Mid-range only (about 250 Hz to 4.5 kHz), soft attack, quiet peaks; the solve is the loudest moment, the tap the quietest.
- **Events** (fired from `scripts/motion.gd`, so they play even with Reduce motion on):

| Event | Sound | Vibration |
|---|---|---|
| tap | soft tick | 8 ms, light |
| place | one warm note | 14 ms |
| error | two gentle falling notes, never a buzzer | two 22 ms pulses |
| row / region / word complete | two rising notes | two short pulses |
| solved | rising major arpeggio with a soft tail | three pulses, the last strongest |
| next / previous level | quiet airy sweep | none |

- **Control:** separate **Sound** and **Vibration** switches sit under Reduce motion and are saved on the device (`user://feedback.json`). Both default on. The game is fully playable muted; on iOS the ring/silent switch is respected.

## Core loop

```
 read board  ->  decide  ->  act  ->  feedback  ->  solve  ->  next
 (W/B dots,      (tap a      (keypad 1-4,       (status line,   (sealed rows,   (Next puzzle,
  givens,         square;     Erase, Undo,       dot ring:       "Solved!",      or Today's
  inspector)      inspector   Hint twice)        solid green ok, badge line)     board)
                  names dots)                    dashed red bad,
                                                 shake, pop)
   ^                                                                              |
   '------------------------------------------------------------------------------'
```

## Level plan

All 60 boards are 4×4 with one unique solution (`test_levels.gd`), so difficulty is set by
clue count (givens + dots), not by board size. Clue counts are a rough proxy; no board has
been timed.

| Levels | Givens | Clues per board | Notes |
| --- | --- | --- | --- |
| 1 | 4 | 18 | Most clues in the catalogue; both dot kinds at once |
| 2–6 | 0 | 7–12 | Dots only; 2 is the nearest to a single rule (7 white, 1 black) |
| 7–12 | 3 | 9 | Givens return |
| 13–24 | 2 | 7–8 | |
| 25–36 | 1 | 5–6 | |
| 37–60 | 0 | 4–6 | 37–42: 6 clues; 43–54: 5; 55–60: 4 |

**Rules and twists, first appearance.** No rule is taught alone before it is combined:
- White dot (differs by 1): first on board 1, mixed with black dots. Board 2 is the nearest to
  a white-only lesson (7 white, 1 black).
- Black dot (one number doubles the other): first on board 1 with 9 black dots. It never
  appears alone; seven boards (2, 7, 8, 12, 21, 23, 35) have a single black dot.
- Givens: first on board 1, combined with dots. They are removed in steps at levels 7, 13,
  25 and 37, which is the only "new twist" rhythm the order has.

**Gap against introduce → test → combine.** Both dot kinds and the first givens arrive together
on board 1. A black-only lesson is not in the catalogue. A fix would add one or two boards with
black dots alone before level 7, but a board with only black dots may not have a unique
solution, so each candidate must pass `test_levels.gd` first. Not done in this pass.

**Breathers.** None named. The order has no board that is clearly easier than the one before it
after level 7: the clue count rises only at levels 3, 5, 6 and 37 (level 37 drops to zero
givens, so it is harder). The closest is level 7, Harbor Lamp: the first board with givens after
six give-free boards, with 9 clues against 12 on level 6. The 8–10 level breather rhythm (L6) is
not met.

**Names.** 60 names, all distinct (asserted in `test_levels.gd`), 1–3 words each (average 2.0).

## Content runway

- Estimate, not measured: about 5 minutes per first solve on a 4×4 board.
- 60 boards × 5 min ≈ **5 hours** of first solves.
- Target (L7): 10 hours at 15 minutes a day = 600 minutes. **Falls short by about 5 hours**, or
  about 60 more boards at the same length.
- Today's board repeats the same 60 boards (the index cycles every 60 days), so it adds no new
  content to the runway.

## Hints, daily board and badges

- **Hints** (`scripts/hints.gd`, `scripts/hint_log.gd`). Free and unlimited. The first press on a
  board either points at a wrong number ("mistake") or highlights the square with the fewest
  possible numbers and says why (row, column, dot neighbours). The second press on the same board
  fills that one square through the normal move path, so Undo takes it back. Reveals are counted
  per board and shown only in the solve message ("Solved with 2 hints."). Nothing is scored.
- **Today's board** (`scripts/daily.gd`, `main.gd` `_toggle_daily`). The button sits under Next /
  Previous. It opens the board `Daily.index_for(today, 60)`, the same for everyone on that local
  date. Opening it does not change the journey level, the unlocked boards or the journey
  entries; Next and Previous are off while it is open; `Back to my boards` returns to the
  journey board. Today's entries are kept in memory for the app session only. A solve calls
  `Daily.record_solve`, and the label under the button reads "Today's board is solved." (with
  the streak once it is two or more). Hints on today's board use `Daily.level_key(today)`.
- **Streak.** One missed day is forgiven; two or more start a new streak. Solved dates and the
  streak are saved in `user://daily.json`.
- **Badges** (`scripts/milestones.gd`). Each journey solve calls `Milestones.record`
  with the board's index. Badges: First Ten (10), Quarter Hundred (25), Half Hundred (50) and
  Every Board (all 60). Checklist P4 lists 100; the 60-board catalogue cannot reach it, so Every
  Board stands in. The line under the heading shows earned badges and the next goal, joined by
  "  •  ". A badge is never removed, even if a solve is undone.

## Events

The checklist (E2) names six events. None is sent anywhere: the game has no analytics SDK and
makes no network calls. Measurement comes from App Store Connect and Play Console reports.

| Event | Where it happens in code |
| --- | --- |
| First launch | `main.gd` `_ready()`: `Progress.load_saved()` returns a fresh state when `user://kropki_pairs_v1.json` does not exist |
| Level start | `main.gd` `_load_level()` (journey boards, Today's board, Next, Previous, `?level=` links) |
| Level solve | `main.gd` `_set_entry()` when the board first becomes complete (also reached by a Hint reveal); `_on_solved()` records the badge or the daily solve |
| Level quit | No single hook. Leaving a board happens in `_next()`, `_previous()` and `_toggle_daily()`. Closing the app has no handler. Not instrumented |
| Hint | `main.gd` `_hint()`; `HintLog.step()` decides nudge, reveal or mistake |
| Daily play | `main.gd` `_toggle_daily()` opens today's board; `_on_solved()` records a daily solve |
