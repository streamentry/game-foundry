# Kuromasu Windows — design system (v0.2, motion and palette upgrade)

## 1. Positioning and emotional promise

A quiet night-window puzzle: each numbered window counts what it can see, and the board
glows only where you have worked it out. No medical or cognitive outcome claims, no age
stereotypes, no timer, no streaks, no purchase prompt. The app stays offline with no account.

**Three adjectives:** nocturnal · exact · unhurried.

**Signature interaction:** a tapped cell flicks like a lamp: it overshoots, then settles.
Black and white read as shade and light, so a solved board looks like a lit window grid.

## 2. Color tokens

Palette taken from `icon.png` (deep plum ground, rose lit cells, dark shaded cells).

| Token | Hex | Use |
| --- | --- | --- |
| `bg` | `#2A0A31` | Screen background (deep plum) |
| `surface` | `#3B1442` | Unknown cells, panels, secondary controls |
| `surface_alt` | `#4F1E57` | Hover and pressed fills for unknown cells and secondary buttons |
| `shade` | `#12030F` | Black (shaded) cell fill |
| `ink` | `#FFF4F8` | Body text, clue captions, black-cell label |
| `ink_muted` | `#E3B9D2` | Eyebrow and secondary captions |
| `accent` | `#F58DB9` | White (lit) cell fill, primary button fill |
| `accent_ink` | `#2A0A31` | Text on `accent` and on clue cells |
| `clue` | `#FFD3E6` | Fixed numbered clue fill (lighter than `accent`) |
| `success` | `#9BE7C4` | Solved status and completed-board accent |
| `error` | `#FF9E8C` | Rule-violation text (always paired with a sentence) |
| `focus` | `#FFE3A3` | Keyboard and gamepad focus ring (warm gold, not used for state) |

Contrast ratios (WCAG 2.x, computed):

- `ink` on `surface`: **14.3 : 1** (passes 4.5)
- `accent_ink` on `accent`: **7.9 : 1** (passes 4.5)
- `error` on `surface`: **7.7 : 1** (passes 4.5)
- Supporting: `ink` on `bg` 16.5 : 1; `ink` on `shade` 18.7 : 1; `ink_muted` on `bg` 10.2 : 1;
  `focus` on `bg` 14.1 : 1; `accent` on `surface` 6.9 : 1 (non-text, passes 3 : 1).

State is never color-only: black shows the word **BLACK**, white shows **WHITE**, unknown shows
a dot, clues show their number, and violations show a sentence in the status line.

## 3. Typography scale (px, system sans, weight 600 for numerals and buttons)

| Role | Size | Weight |
| --- | --- | --- |
| Title (puzzle line "See around the corners.") | 28 | 700 |
| Heading (PUZZLE n OF 60 • name) | 16 | 600 |
| Body and rules | 15 | 400 |
| Status line | 15 | 600 |
| Button label | 16 | 600 |
| Cell caption (BLACK / WHITE / clue) | 21 | 600 |
| Eyebrow and footnote | 12–14 | 500 |

## 4. Spacing and layout

- Base unit 4 px. Screen gutters 16 px (left, right), 20 px top, 24 px bottom.
- Section rhythm 12 px between column items; 8 px between buttons in a row.
- Board cells 76 × 76 px with a 4 px grid gap (the 4 × 4 board is 316 px square, fits 382 px
  content width at 414 px).
- Minimum touch target 48 px; all buttons are 54 px tall; the reduce-motion toggle is 48 px.
- Scroll vertically on short screens. Never shrink targets to fit.

## 5. Components

- **Board cell (editable):** `surface` fill, 12 px radius, 1 px `ink_muted` at 30 % border.
  Normal: as listed. Hover: `surface_alt`. Pressed: `surface_alt` with 1 px darker border.
  Focus: 3 px `focus` ring, no fill change. Disabled (clue): see 6.
- **Clue cell (fixed):** `clue` fill, `accent_ink` text, 12 px radius, no pointer response.
- **Black cell:** `shade` fill, `ink` text "BLACK", 12 px radius, 1 px `accent` border.
- **White cell:** `accent` fill, `accent_ink` text "WHITE", 12 px radius.
- **Primary button (Next puzzle, Copy):** `accent` fill with `accent_ink` label; hover lifts
  the fill 6 % lighter; pressed darkens 8 %; focus 3 px `focus` ring; disabled uses `surface`
  fill with `ink_muted` label at 60 % opacity. Shadow: `shadow_size` 4, `shadow_color` black 35 %.
- **Secondary button (Undo, Restart, Previous):** `surface` fill, `ink` label, 1 px `ink_muted`
  border; hover `surface_alt`; pressed `surface_alt` with `shade` border; focus gold ring;
  disabled 50 % opacity. Radius 12 px.
- **Panels / status banner:** `surface` fill, 14 px radius, shadow 6 px at 30 %. The status
  line is inside a panel; success text uses `success`, violation text uses `error`.
- **Reduce-motion toggle:** `CheckButton` with `ink` text, 48 px tall, in the controls area.

## 6. States

| State | Visual |
| --- | --- |
| Idle unknown | `surface`, dot "·" |
| Selected / focused | gold `focus` ring 3 px |
| Related / peer highlight | not used (no peer highlight in this puzzle) |
| Black | `shade`, "BLACK" |
| White | `accent`, "WHITE" |
| Conflict | `status` text in `error` with the rule sentence; the offending cell shakes once |
| Clue (fixed) | `clue`, number |
| Completed group | not used; a completed sight-line is not a clean event in this rule set |
| Solved | status in `success`; board sweep and celebration (section 7) |

## 7. Motion system

Shared module: `scripts/motion.gd` (copied from the store-catalog template; constants unchanged).

| Name | Trigger | Duration ms | Easing | Property |
| --- | --- | --- | --- | --- |
| Lamp flick | Tap that changes a cell (unknown → black → white) | 180 | TRANS_BACK / EASE_OUT | `offset_transform_scale` 1.16 × 0.90 → 1 |
| Conflict shake | Tap that makes two blacks touch | 260 | TRANS_SINE / EASE_IN_OUT | `offset_transform_position` x, damped |
| Board intro | Launch and Restart | 220 each, 16 ms stagger, capped at 420 ms | TRANS_BACK / TRANS_CUBIC | scale 0.86 → 1, y +10 → 0, alpha 0 → 1 |
| Window slide | Next or Previous puzzle | 280 | TRANS_CUBIC / EASE_OUT | `offset_transform_position` ±48 px x, alpha |
| Solved sweep | Board solved | 35 ms stagger, 260 | TRANS_SINE / BACK | scale 1.08 then 1, self_modulate glow |
| Solved celebration | Board solved | ≤ 1100 | TRANS_CUBIC / EASE_OUT | up to 22 soft tiles from board centre, freed after |

Signature moment: the lamp flick on every tap, and on a solve the board lights up cell by cell
(sweep) with a few rose and mint tiles drifting out of the grid.

`press` is not used: a tap is a toggle, so the flick (`pop`) carries the feedback.

Game state updates before any motion starts; animations only follow.

## 8. Reduced motion

- Setting: "Reduce motion" toggle, persisted to `user://settings.json` as
  `{"reduced_motion": bool}` (the progress file validates strictly, so it is not reused).
- When on, every `motion` call applies the final state instantly: no tweens, no intro, no slide.
- Solved celebration is omitted entirely (the module returns early).
- No flashing anywhere. The sweep uses a tint change only, and the tint is also
  shown by the status text.

## 9. Haptics, accessibility, icon and screenshots

- **Haptics:** light patterns for tap, place, mistakes and solve, each switchable with Vibration; see § Sound and haptics.
- **Accessibility checklist:** 48 px minimum targets (54 px buttons, 76 px cells); contrast
  table above; no timers; color never the only cue; accessibility names on every cell
  ("Row r, column c, fixed/editable, state"); keyboard and gamepad focus ring on every button;
  reduce-motion toggle visible; text scales to 200 % without clipping on a 414 px screen
  (verify on device).
- **Icon:** keep the existing `icon.png`: deep plum ground, a 3 × 3 window grid with dark
  shaded corners and rose lit cells, the centre cell showing a "5". Do not recolour the icon
  to match the game; the in-game palette follows it.
- **Screenshots (store):** 1 launch board, 2 after taps showing black and white cells with a
  status message, 3 solved board with the sweep glow. Use the capture script at
  `tools/store_catalog/capture.gd`.

## 10. QA checklist

1. Each tap changes one cell and the status line matches the rules on that tap.
2. Two blacks touching produce the shake and the status sentence, and the state still updates.
3. Restart and launch run the board intro; with reduce motion on, nothing animates.
4. Next and Previous slide the board in the right direction; the state is correct immediately.
5. Reduce-motion setting survives a relaunch (`user://settings.json`).
6. Every button and cell can be reached with keyboard or gamepad focus; focus ring visible.
7. No overflow or clipped text at 320, 375, 414 px widths; no horizontal scroll.
8. Headless tests pass: rules, progress, scene and motion.

## Sound and haptics

- **Voice:** glass bell in E major, original sounds synthesized by `tools/store_catalog/sfx.py` (no samples). Mid-range only (about 250 Hz to 4.5 kHz), soft attack, quiet peaks; the solve is the loudest moment, the tap the quietest.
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

Kuromasu Windows gives an adult who enjoys exact logic a calm window puzzle with one answer per board, no timer and no account, for adults 40+ (primary band to test: 50–64, unverified).

## Core loop

```
read the board: 4 to 7 squares a side, numbers show how far each window sees
        |
        v
decide: shade or keep white? black squares may not touch, white must connect,
        and each number counts the white squares it can see, including itself
        |
        v
act: tap a blank square (black -> white -> unknown), or Hint, Undo, Restart
        |
        v
feedback: the tapped square flicks; a black next to black shakes and the status
          line names the clash; a count that disagrees is named in words
        |
        v
solve: every rule holds on the board  --> sweep, celebration, badge line updates
        |
        v
next: Next puzzle (journey), or Today's board (one shared board a day)
```

## Level plan

Sixty authored boards, read from `scripts/level_factory.gd`. The three rules (no two black squares share an edge, white stays connected, each number sees exactly its count) never change. Each board has exactly one solution (checked by `tests/test_levels.gd` and the solver in `tools/levelgen/`).

| Boards | Size | Clues per board | Clues ÷ squares | What is new |
| --- | --- | --- | --- | --- |
| 1–14 | 4×4 | 3–8 | 0.19–0.50 | Teaching range. All three rules are present from board 1. |
| 15–30 | 5×5 | 8–11 | 0.32–0.44 | 5×5 first appears at board 15. |
| 31–47 | 6×6 | 10–15 | 0.28–0.42 | 6×6 first appears at board 31; clue numbers reach 11. |
| 48–60 | 7×7 | 14–19 | 0.29–0.39 | 7×7 first appears at board 48; clue numbers reach 13. |

- **Introduce → test → combine:** not met. The rules never change and all three apply from board 1, so no rule is taught alone first. The only steps are board size and clue count. Each new size starts at its band's first board.
- **Breathers:** boards 9, 18, 27, 36, 45 and 54 are breathers, one in each window 8–10, 17–19, 26–28, 35–37, 44–46 and 53–55. Difficulty is solver effort: `difficulty()` in `tools/levelgen/kuromasu-windows.py` counts the legal partial placements of a row-major backtracking search over the whole board (clue cells fixed white, black refused beside black, a placement kept when every clue in its row or column can still reach its count; no early stop). A breather scores below the mean of the up to four same-band boards before it and below the next board. Scores: board 9 = 8 (before: 12–15), 18 = 15, 27 = 16, 36 = 23, 45 = 26, 54 = 44. Board 1 is Pale Pane (score 8); it replaced Quiet Sight (score 12), which is not among the three easiest. Size bands keep their positions (4×4 1–14, 5×5 15–30, 6×6 31–47, 7×7 48–60). The order is fixed in `breather_order()` and applied with `python3 tools/levelgen/kuromasu-windows.py --reorder`; `tests/test_breathers.gd` recomputes every score in GDScript and checks each window. Fewest clues: board 14 (Evening Light, 3 clues).
- **Names:** 60 names, all distinct (counted from `scripts/level_factory.gd`), 8 to 18 characters, drawn from window, light and garden words (Quiet Sight, Window Watch, Evening Light).

## Content runway

Estimates only; no solve time has been measured in play.

| Board size | Boards | Estimated minutes per board (unmeasured) | Subtotal |
| --- | --- | --- | --- |
| 4×4 | 14 | 2 | 28 min |
| 5×5 | 16 | 4 | 64 min |
| 6×6 | 17 | 7 | 119 min |
| 7×7 | 13 | 10 | 130 min |
| **Total** | **60** | | **341 min ≈ 5.7 hours** |

The checklist target (L7) is 10 hours for a player who plays 15 minutes a day, which is 600 minutes. **The runway falls short:** about 259 minutes (4.3 hours) short on these estimates. At 15 minutes a day, the 60 boards last about 23 days. At this size mix, matching the target would need about 106 boards. Today's board draws from the same 60, so it adds no new content.

## Hints, daily board and badges

- **Hints** (`scripts/hints.gd`, `scripts/hint_log.gd`): a two-press hint. The first press names the next step without changing the board: a wrong mark is pointed out first; otherwise a clue whose sight line is full (the next square must be black) or whose open squares all have to be white is named; then a white square beside a black one; last, the clue with the fewest open squares. The second press on the same board fills in that one square through `_set_entry`, so Undo removes it. Hint is disabled once the board is solved. Reveals are counted per board on this device and shown as "Solved with N hints." Journey hints use the board number as their key; daily hints use `Daily.level_key(today)`.
- **Today's board** (`scripts/daily.gd`, `scripts/main.gd` `_toggle_daily`): one board per local date, `Daily.index_for(today, 60)`. Pressing it copies the journey state, plays the daily board in that copy, and disables Previous and Next. The saved journey, its position and its unlocked boards are never written while the daily board is open. **Back to my boards** returns to the journey board. The label under the button shows `Daily.status_text`, refreshed after each solve. A solve calls `Daily.record_solve`; the streak forgives one missed day. The daily board's marks are kept only for the session (as in Star Atlas); the solve itself is saved in `user://daily.json`.
- **Badges and next goal** (`scripts/milestones.gd`): each journey solve calls `Milestones.record(board number, 60)`, and a new milestone line is added to the solve message. A line under the heading shows the badges earned and the next goal, joined by "  •  ". Badges come at 10 (First Ten), 25 (Quarter Hundred), 50 (Half Hundred) and at all 60 boards (Every Board). Daily solves do not count toward badges.
- **Known gap (G4):** Undo after the move that solves a journey board restores the board, but not the unlocked count, so the next board stays unlocked. Undo restores the board in every other case. `tests/test_undo_fuzz.gd` starts each random board with at most n−2 correct squares committed (leaving at least two open), so its 1,000 taps never complete a board and do not reach this case. Not changed here.

## Events

The game collects no analytics. Measurement uses App Store Connect and Play Console reports. The events below are named by the checklist (E2); the game does not send any of them.

| Event | Where it happens in code |
| --- | --- |
| First launch | `main.gd` `_ready()`: the save file is absent, so `Progress.load_saved()` returns a fresh state. |
| Level start | `main.gd` `_load_level()`, called on launch, Previous, Next, Today's board and Back to my boards. |
| Level solve | `main.gd` `_set_entry()` calls `_on_solved()` on the move that completes a board; `_refresh()` shows the solve message. |
| Level quit | No hook. The app has no quit handler, and Previous and Next change the board without a separate quit event. |
| Hint | `main.gd` `_hint()`, with the `HintLog.step()` result: mistake, nudge or reveal. |
| Daily play | `main.gd` `_enter_daily()` (start) and the daily branch of `_on_solved()` (solve, `Daily.record_solve`). |

