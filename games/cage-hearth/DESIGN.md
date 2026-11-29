# Cage Hearth — design system (v0.2, upgrade pass)

## 1. Positioning, promise, signature

- **Positioning:** A quiet arithmetic puzzle for adults who like a clean numbers-and-rules
  problem: fill 1–4 once per row and column so every colored cage meets its clue. Nothing is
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
| `selected` | `#C4E3DD` | Selected empty cell background (also carries a 3 px ink outline) |
| cage tints | `#EEDCD3` `#F5E9D2` `#E0E8D7` `#E3E4EE` `#F1DFE7` `#E6E2D9` | Cage group backgrounds, cycled by cage serial |

**WCAG 2.2 contrast ratios (computed):**
- `ink` on `surface` 14.12:1; `ink` on `bg` 13.03:1; `ink` on `surface_alt` 11.35:1 (all ≥ 4.5:1)
- `accent_ink` on `accent` 6.15:1 (≥ 4.5:1)
- `error` on `surface` 7.57:1; `success` on `surface` 6.35:1; `ink_muted` on `surface` 6.72:1
- `ink` on every cage tint 10.9–11.8:1; `ink` on `selected` 10.34:1; `ink` on fixed clue 9.68:1
- `accent` on `bg` 5.67:1 (kicker text, ≥ 4.5:1)

**State is never color-only:** a selected cell has a 3 px ink outline plus a text caption; a
conflict shows its sentence in the status line; a completed cage shows the seal sweep and its
status line; fixed clues are disabled and drawn in a warm tint.

## 3. Typography scale (px, system font)

| Role | Size | Weight |
| --- | --- | --- |
| Kicker (`CAGE HEARTH / QUIET ARITHMETIC`) | 12 | bold, letter-spaced caps |
| Title (headline) | 27 | bold |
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
- **Grid gaps:** 3 px between puzzle cells; 7 px between keypad keys; 8 px between action buttons.
- **Minimum touch target:** 48 px (all buttons 54 px tall; puzzle cells 75 px).
- **Scroll:** the whole column scrolls vertically; nothing is clipped at 414 × 896.

## 5. Components

- **Board cell:** 75 × 75 button. Empty: `surface`. Fixed clue: `surface_alt`, disabled.
  Cage tint behind the cell; cage target caption in the top-left cell of each cage.
- **Controls / keypad:** digits 1–4 in a 4-column grid, primary style; Undo, Erase, Restart
  in a row; Previous and Next puzzle in a row; "Copy this challenge"; a `CheckButton` labelled
  "Reduce motion" below them.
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

- **Idle:** empty cell `surface`; tinted cage background shows membership.
- **Cage edge:** a square whose neighbour is in another cage, or that sits on the board edge,
  has a 3 px border; squares inside one cage have 1 px. Cell borders use `ink_muted`, so cage
  groups read by shape as well as by tint and by the target label on the first square.
  Selected squares take a 3 px `ink` outline on all four sides.
- **Selected:** `selected` fill, 3 px `ink` outline, keypad enabled.
- **Related / peer highlight:** the other cells of the selected cell's cage share a 1 px
  `ink_muted` inner outline (no fill change, so cage tint still reads).
- **Conflict:** the new entry that repeats a row or column value, or breaks a cage total, shows
  the `error` status line; the entered cell shakes once (only when the conflict is new).
- **Completed cage:** the cage seal sweep (see §7); the status line names it.
- **Solved:** the status line reads "A complete little mosaic!"; all cells sweep and a restrained
  ember tile burst plays from the board center.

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

- **Voice:** wooden marimba in F major, original sounds synthesized by `tools/store_catalog/sfx.py` (no samples). Mid-range only (about 250 Hz to 4.5 kHz), soft attack, quiet peaks; the solve is the loudest moment, the tap the quietest.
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

Cage Hearth gives adults who like a quiet arithmetic puzzle sixty fair 4×4 boards, each with one answer, no timer and no score, for adults 40+ (primary band to test: 50–64, unverified).

## Core loop

```
read the board: a 4×4 grid of coloured cages, each with a clue such as 6× or 2÷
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

Sixty authored boards, read from `scripts/level_factory.gd` (cage layouts and clues only; the reference solutions are checked by `tests/test_levels.gd`). The file is generated by `tools/levelgen/cage-hearth.py` (fixed seed), which also sets the order. Every board is 4×4, so board size never changes.

**Difficulty score (solver effort).** A row-major backtracking search fills cells 0–15 in order, trying values 1–4. A value is legal when it repeats nothing in its row or column and, if it completes a cage, that cage holds. Each legal placement counts one node. The search runs over the whole board with no early stop. The score is the node count. `breather_order()` in the generator and `tests/test_breathers.gd` compute the same count.

**Order.** Board 1 is the easiest board by score. Boards 9, 18, 27, 36, 45 and 54 are breathers, taking the next easiest boards. All other boards keep score order, so the curve rises in blocks with a drop at each breather. The order is a fixed permutation, with no randomness at runtime.

| Breather board | Score | Previous four boards (mean) | Next board |
| --- | --- | --- | --- |
| 9 | 39 | 64.8 | 67 |
| 18 | 41 | 90.5 | 96 |
| 27 | 45 | 102.0 | 108 |
| 36 | 45 | 132.8 | 143 |
| 45 | 46 | 167.3 | 182 |
| 54 | 48 | 196.8 | 218 |

Board 1 is now Kettle Song (score 27), which is generated, not authored. First Ember (score 108) moves to board 28. Board 1 used to be the 31st easiest of 60, so it no longer fits the rule. Cage counts are unchanged in total: 9 cages on 10 boards, 8 on 22, 7 on 19, 6 on 9. They are no longer grouped by board number, and they range 6–9 across the order. Single-square `=` clues are on 54 boards and range 0–5.

- **Introduce → test → combine:** not met. Board 1 has `+`, `=` and `×` with one-, two- and three-square cages. The full operator set (+ × − ÷ =) first appears on board 28 (First Ember) and was not staged before that. The old staging by cage count no longer holds after the reorder.
- **Breathers:** six, at boards 9, 18, 27, 36, 45 and 54. Each sits in its window (8–10, 17–19, 26–28, 35–37, 44–46, 53–55), and each scores below the mean of the four boards before it and below the board after it. Checked by `tests/test_breathers.gd`.
- **Names:** 60 names, all distinct (checked from `scripts/level_factory.gd`), 8 to 15 characters, one to three words (e.g. "First Ember", "Hearthlight", "Hayloft Warmth").

## Content runway

Estimates only; no solve time has been measured in play.

| Cages per board | Boards | Estimated minutes per board (unmeasured) | Subtotal |
| --- | --- | --- | --- |
| 9 | 10 | 6 | 60 min |
| 8 | 22 | 5 | 110 min |
| 7 | 19 | 4 | 76 min |
| 6 | 9 | 5 | 45 min |
| **Total** | **60** | | **291 min ≈ 4.9 hours** |

The checklist target (L7) is 10 hours for a player who plays 15 minutes a day, which is 600 minutes. **The runway falls short:** about 309 minutes (5.1 hours) short on these estimates. At 15 minutes a day, the 60 boards last about 19 to 20 days. Matching the target at this mix would need about 124 boards, roughly 64 more. Today's board draws from the same 60, so it adds no new content.

## Hints, daily board and badges

- **Hints** (`scripts/hints.gd`, `scripts/hint_log.gd`): a two-press hint on the same board. The first press changes nothing: a wrong number is pointed out first; otherwise the empty square with the fewest numbers still allowed by its row, column and cage is chosen, and its cage is named ("Look at the cage marked 6× in the top row…"). The second press fills that one square through `_set_entry`, so Undo removes it. Hint is disabled once the board is solved. Reveals are counted per board on this device and shown as "Solved with N hints." Journey hints use the board number as their key (`_level_key()`); daily hints use `Daily.level_key(today)`.
- **Today's board** (`scripts/daily.gd`, `scripts/main.gd` `_toggle_daily`): one board per local date, `Daily.index_for(today, 60)`. `_enter_daily` copies the journey state and plays the daily board in that copy. Previous and Next are disabled while it is open, `_save` writes only the journey copy, and **Back to my boards** (`_leave_daily`) restores the journey board with its unlocked boards unchanged. The label under the button shows `Daily.status_text`, refreshed on every move. A solve calls `Daily.record_solve`; `_set_entry` resets `unlocked` to the journey value, so a daily board never unlocks journey boards. The streak forgives one missed day.
- **Badges and next goal** (`scripts/milestones.gd`): `_on_solved` calls `Milestones.record(board number, 60)` once per journey board, and a new milestone line is added to the solve message. The line under the heading (`badge_label`) shows the badges earned and the next goal, joined by "  •  ". Badges come at 10 (First Ten), 25 (Quarter Hundred), 50 (Half Hundred) and at all 60 boards (Every Board). Daily solves do not count toward badges.
- **Known gap (G4):** Undo restores the squares, not the unlocked count, the streak or a badge. So undoing the move that solves a board leaves the next board unlocked, and a badge or streak day already earned stays earned (badges are never lost by design). `tests/test_undo_fuzz.gd` starts each random board with at most 14 of its 16 squares correct, so none of its 1,000 moves completes a board and it does not reach this case. Undo also does not restore the selected square. Not changed here.

## Events

The game collects no analytics. Measurement uses App Store Connect and Play Console reports. The events below are named by the checklist (E2); the game does not send any of them.

| Event | Where it happens in code |
| --- | --- |
| First launch | `main.gd` `_ready()`: the save file is absent, so `Progress.load_saved()` returns a fresh state. |
| Level start | `main.gd` `_load_level()`, called on launch, Previous, Next, Today's board and Back to my boards. |
| Level solve | `main.gd` `_set_entry()` calls `_on_solved()` on the move that completes the board; the solved branch of `_refresh()` shows it. |
| Level quit | No hook. The app has no quit handler, and Previous and Next change the board without a separate quit event. |
| Hint | `main.gd` `_hint()`, with the `HintLog.step()` result: nudge, reveal or mistake. |
| Daily play | `main.gd` `_enter_daily()` (start) and the daily branch of `_on_solved()` (solve, `Daily.record_solve`). |
