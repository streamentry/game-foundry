# Futoshiki Terrace — visual and motion system (v0.2)

## 1. Positioning and emotional promise

A quiet, untimed inequality puzzle for adults who enjoy deduction. Each number has one place, and the
board tells you plainly when a rule is broken. Solving a terrace should feel like a neat row closing,
not like a reward machine. This game makes no claim to train or improve memory, cognition or health.

**Adjectives:** orderly · botanical · warm.
**Signature interaction:** a completed row or column is brushed gold from its first cell to its last
(the "terrace sweep"). It is the only bright moment during play; the solved board then settles into
the palette with a short burst of soft tiles.

## 2. Color tokens

The palette is drawn from the icon: its deep olive ground (`#202F03`), gold trim (`#DAB047`) and
ivory squares (`#F9EFCF`). Paper is the ivory family; accent is the icon's moss, pushed lighter so the
text on it reads well.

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
| `gold` | `#DAB047` | Terrace sweep glow, solved burst |
| `success` | `#2F6018` | Solved status text (always with the words "solved" or a check) |
| `error` | `#9E3E40` | Conflict status text and conflict icon |
| `focus` | `#3F5A17` | 3 px focus ring on every control |

**Contrast (WCAG 2.x, computed):** `ink`/`surface` 13.67:1 · `ink`/`bg` 12.65:1 · `ink`/`surface_alt`
10.63:1 · `accent_ink`/`accent` 7.82:1 · `error`/`surface` 6.29:1 · `success`/`bg` 6.67:1 ·
`ink_muted`/`bg` 6.97:1 · `focus`/`bg` 6.97:1. All text pairs are at least 4.5:1.

**Color is never the only signal.** Selection has a 3 px border plus a fill change. A conflict shows the
word "contradicts" in the status line and shakes the cell. A solved state shows "Every inequality and
row/column is satisfied." Fixed clues are identified by a 2 px ink frame, their accessibility description and the
disabled state, not only by tint. Chevron states differ by shape as well as colour (see §5).

## 3. Typography scale

| Role | Size | Weight | Notes |
| --- | --- | --- | --- |
| Kicker | 12 px | regular | Uppercase, `accent` |
| Title | 27 px | bold (system) | "Every number has its place." |
| Heading (terrace name) | 16 px | bold | Board title |
| Body / instructions | 15 px | regular | Line height default |
| Button label | 17 px | semi-bold | Min height 54 px |
| Cell digit | 19 px | bold | Editable and fixed |
| Inequality chevrons | ~26 % of cell (≈18 px) | bold stroke 4.5 px, 1 px darker outline | Drawn in the 14 px gap between related cells, not inside cells |
| Status / feedback | 14 px | regular | Minimum readable size on 414 px width |
| Helper | 13 px | regular | `ink_muted` |

Font: system default. Text scales with the system setting; no fixed-height text containers.

## 4. Spacing and layout

- Base unit 4 px. Screen margins 16 px left and right; 22 px top, 24 px bottom.
- Vertical rhythm 12 px between blocks, 8 px between buttons in a row.
- Board: 4 × 4 cells at 70 × 70 px minimum with 5 px gaps. Board fits 414 px width with margins.
- Minimum touch target 48 px (controls are 54 px high, cells 70 px).
- The whole column scrolls on short screens; no essential control is shrunk below 48 px.

## 5. Components

- **Board cell (editable):** `surface` fill, 1 px `#B5C3AC` border, radius 12 px. Digit in `ink` only. Each inequality is a
  chevron centred in the gap between its two cells, pointing toward the smaller number. Three states, told apart by
  shape as well as colour: solid gold while unknown; solid `success` with a pale centre line when satisfied; a
  dashed `error` stroke when broken (status text still states the conflict).
  Cell tooltips and accessibility descriptions list the relations in words.
  - normal: as above · hover: unchanged fill with border `accent` · pressed: fill `pale` · focus: 3 px
    `focus` ring · disabled (fixed): `surface_alt` fill with a 2 px `ink` frame (the frame, not the tint, marks
    a clue against a player digit), not tappable.
- **Board cell (selected):** `pale` fill, 3 px `accent` border.
- **Digit keypad (1 2 3 4):** primary buttons, `accent` fill, `accent_ink` text, radius 12 px,
  `shadow_size` 4 px, `shadow_color` black 12%. Hover `#2E4410`; pressed `#243610`; focus ring 3 px
  `focus`; disabled `pale` fill with `ink_muted` text.
- **Secondary buttons (Undo, Erase, Restart, Previous, Copy):** `pale` fill, `ink` text, radius 12 px,
  same shadow. Hover `#D0DEB0`; pressed `#C4D49C`; disabled `surface_alt` with `ink_muted` text.
- **Reduce motion switch:** a `CheckButton` labelled "Reduce motion", 48 px high, in the controls area.
- **Status banner (feedback line):** 14 px text, no fill. Prefix text states the result: "contradicts"
  (error colour) or "satisfied" (success colour). Never colour alone.
- **Panels:** the board sits directly on `bg` with no card; cells carry the surface treatment.
  No panel shadow is shipped.

## 6. States

- **Idle:** all editable cells `surface`; no selection highlight until a cell is tapped.
- **Selected:** `pale` fill, 3 px `accent` border; inspector lists possible digits.
- **Related / peer:** the inspector lists each inequality touching the selected cell, in text.
- **Conflict:** the entered cell shakes; status says "A repeated number or inequality contradicts the rules."
- **Completed group (row/column):** a gold sweep runs across that group; it stays in its normal fill.
- **Solved:** the sweep runs across all 16 cells, then a burst of 22 soft tiles in `accent`, `success`
  and `surface`; status says "Every inequality and row/column is satisfied."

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

**Signature moment:** the terrace sweep, a gold brushstroke that runs along the completed line.

## 8. Reduced motion

- Every motion becomes instant: the final state is applied at once, no tween is created.
- The celebration (burst of tiles) is omitted entirely; the sweep and shake are not played.
- Nothing flashes at any setting. Gold is a tint on the cell, shown and removed without blinking.
- The setting is saved in `user://settings.json` as `{"reduced_motion": true|false}` and applied on launch.
- The game state, status text and keyboard focus behave identically with motion on or off.

## 9. Haptics, accessibility, icon and screenshots

- **Haptics:** light patterns for tap, place, mistakes and solve, each switchable with Vibration; see § Sound and haptics.
- **Sound:** none shipped.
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

- **Voice:** kalimba in F major, original sounds synthesized by `tools/store_catalog/sfx.py` (no samples). Mid-range only (about 250 Hz to 4.5 kHz), soft attack, quiet peaks; the solve is the loudest moment, the tap the quietest.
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
feedback: a broken chevron turns dashed red and the status line says "contradicts";
          a finished row or column sweeps gold; the inspector lists possible numbers
        |
        v
solve: every row and column holds 1–4 once and every chevron holds  --> sweep, celebration
        |
        v
next: Next (journey), or Today's board (one shared board a day)
```

## Level plan

Sixty authored boards, read from `scripts/level_factory.gd`. Every board is 4 × 4. The rules never change: each row and column uses 1–4 once, and every inequality holds. Each board has one solution (checked by `tests/test_levels.gd`).

| Boards | Givens (fixed numbers) | Inequalities | Board size | What changes |
| --- | --- | --- | --- | --- |
| 1–4, 6 | 4 | 10–12 | 4 × 4 | Most numbers are given; the chevrons do the work. |
| 5, 7–14 | 3 | 10–11 | 4 × 4 | One fewer given. Board 6 is an easier board in this run. |
| 15–25 | 2 | 10 | 4 × 4 | Two givens. |
| 26–41 | 1 | 8–10 | 4 × 4 | One given. |
| 42–60 | 0 | 7–9 | 4 × 4 | No givens: every number comes from the chevrons and the Latin rule. |

- **Introduce → test → combine:** not met as the checklist describes. Inequalities appear on board 1, so no rule is introduced alone and then combined. The only dials are the number of givens (4 down to 0) and the number of inequalities (12 down to 7), and they move together.
- **Breathers:** none are designated. The checklist asks for an easier board every 8–10 levels, and the order does not have that. Board 6 (4 givens, 10 inequalities) and board 14 (10 inequalities against 11 on board 13) are easier than their neighbours, but they are not spaced as breathers.
- **Names:** 60 names, all distinct (checked by `tests/test_levels.gd`), 9 to 16 characters, for example "First Steps", "Mint Terrace" and "Stillwater Court". Names are plain and short but not all short.

## Content runway

Estimates only; no solve time has been measured in play. Minutes per board are assumed from the number of givens: 4 givens 3 min, 3 givens 4 min, 2 givens 6 min, 1 given 8 min, 0 givens 10 min.

| Givens | Boards | Estimated minutes per board (unmeasured) | Subtotal |
| --- | --- | --- | --- |
| 4 | 5 | 3 | 15 min |
| 3 | 9 | 4 | 36 min |
| 2 | 11 | 6 | 66 min |
| 1 | 16 | 8 | 128 min |
| 0 | 19 | 10 | 190 min |
| **Total** | **60** | | **435 min ≈ 7.25 hours** |

The checklist target (L7) is 10 hours for a player who plays 15 minutes a day, which is 600 minutes. **The runway falls short:** about 165 minutes (2.75 hours) short on these estimates. At 15 minutes a day, the 60 boards last about 29 days. At this mix, reaching the target would need about 83 boards. Today's board draws from the same 60, so it adds no new content.

## Hints, daily board and badges

- **Hints** (`scripts/hints.gd`, `scripts/hint_log.gd`): a two-press hint. The first press names one step without changing the board: a number that differs from the solution is pointed out first; otherwise the empty square with the fewest numbers that still fit is named, with the reason in plain words (its row and column already use some numbers, and how many neighbours it must be smaller or larger than). The second press on the same board fills that one number through `_set_entry`, so Undo removes it. Hint is disabled once the board is solved. Reveals are counted per board on this device and shown as "Solved with N hints." Journey hints use the board number as their key; daily hints use `Daily.level_key(today)`.
- **Today's board** (`scripts/daily.gd`, `scripts/main.gd` `_toggle_daily`): one board per local date, `Daily.index_for(today, 60)`. Pressing it copies the journey state and plays the daily board in that copy; Previous and Next are disabled. The saved journey, its position and its unlocked boards are never written while the daily board is open. **Back to my boards** returns to the journey board. The label under the button shows `Daily.status_text`, refreshed after each solve. A solve calls `Daily.record_solve`; the streak forgives one missed day.
- **Badges and next goal** (`scripts/milestones.gd`): each journey solve calls `Milestones.record(board number, 60)`, and a new milestone line is added to the solve message. The label under the heading shows the badges earned and the next goal, joined by "  •  ". Badges come at 10 (First Ten), 25 (Quarter Hundred), 50 (Half Hundred) and at all 60 boards (Every Board). Daily solves do not count toward badges.
- **Known gap (G4):** Undo after the move that completes a journey board restores the board, but not the unlocked count, so the next board stays unlocked. Undo restores the board in every other case. `tests/test_undo_fuzz.gd` makes each random move on a board that keeps at least three squares open, so its 1,000 moves never complete a board and do not reach this case. Not changed here.

## Events

The game collects no analytics. Measurement uses App Store Connect and Play Console reports. The events below are named by the checklist (E2); the game does not send any of them.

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
- `tests/test_level_symmetry.gd`: all 60 boards have distinct keys under the eight rotations and reflections. Digits are not renamed, because the inequalities order them. No duplicates were found.
- `tests/test_undo_fuzz.gd`: 1,000 random moves on the real scene, each undone, with the full state compared after every undo.
