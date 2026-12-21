# Kuromasu Windows — design system (v0.2, motion and palette upgrade)

> **Telemetry:** Configured native releases send minimal first-party usage statistics (such as app opens, sessions and active days) to count monthly active devices (a proxy for MAU). Collection is on by default with a Settings off switch; builds without telemetry configuration, Web exports and forks send nothing. No user content is sent. See [Game Foundry telemetry policy](../../docs/TELEMETRY.md).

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
| `tonal` | `#E8A9CB` | Undo, the one tonal button: accent tint (deeper than the clue pink), `accent_ink` label |
| `ink` | `#FFF4F8` | Body text, clue captions, black-cell label |
| `ink_muted` | `#E3B9D2` | Eyebrow and secondary captions |
| `accent` | `#F58DB9` | Primary button fill |
| `pane` | `#FFF1DC` | White (lit) cell: a window pane, cream |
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

State is never color-only. A black cell is a solid block, a white cell is a lit pane with a
window frame and mullions (drawn, `scripts/main.gd` `_paint_cell`), an unknown cell shows a faint drawn dot grid (no glyph),
clues show their number, and violations show a sentence in the status line. The words BLACK and
WHITE are not drawn; they are in each cell's accessibility name, with "unmarked" for an unknown cell.

## 3. Typography scale (px, system sans, weight 600 for numerals and buttons)

| Role | Size | Weight |
| --- | --- | --- |
| Title (puzzle line "See around the corners.") | 28 | 700 |
| Heading (PUZZLE n OF 110 • name) | 16 | 600 |
| Body and rules | 15 | 400 |
| Status line | 15 | 600 |
| Button label | 16 | 600 |
| Cell caption (clue number; unknown cells have none) | 21 | 600 |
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
  Black and white cells keep their own fill in every pointer state, so all shaded squares look the same.
  Focus: 3 px `focus` ring, no fill change. Disabled (clue): see 6.
- **Clue cell (fixed):** `clue` fill, `accent_ink` text, 12 px radius, no pointer response.
- **Black cell:** `shade` solid block, no text, 12 px radius, 1 px `accent` border.
- **White cell:** `pane` fill with a 2 px `accent_ink` window frame and a cross mullion, inset by about 11% of the cell side, no text, 12 px radius.
- **Primary button (Next puzzle, Copy):** `accent` fill with `accent_ink` label; hover lifts
  the fill 6 % lighter; pressed darkens 8 %; focus 3 px `focus` ring; disabled uses `surface`
  fill with `ink_muted` label at 60 % opacity. Shadow: `shadow_size` 4, `shadow_color` black 35 %.
- **Tonal button (Undo, the one tonal action in the row):** `tonal` fill, 1 px `ink` border,
  `accent_ink` label, 54 px tall; hover lightens and pressed darkens the fill slightly; disabled:
  `surface_alt` fill with `ink_muted` label; focus gold ring. Radius 12 px.
- **Secondary button (Hint, Restart):** one compact outline row beside Undo, in the order Undo, Hint, Restart: transparent fill,
  2 px `ink` border, `ink` label; hover and pressed add an 8 % and 16 % `ink` veil; disabled border
  and label `ink_muted`; focus gold ring. Radius 12 px.
- **Navigation (Previous, Next before a solve, Today's board in one flow row, 16 px apart, wrapping
  rather than clipping at +30 % text; Copy on its own):** quiet text style, no fill or border,
  `ink_muted` label, 54 px hit area, 8 % and 16 % `ink` veil on hover and press, gold focus ring.
- **Panels / status banner:** `surface` fill, 14 px radius, shadow 6 px at 30 %. The status
  line is inside a panel; success text uses `success`, violation text uses `error`.
- **Reduce-motion toggle:** `CheckButton` with `ink` text, 48 px tall, in the controls area.

## 6. States

| State | Visual |
| --- | --- |
| Idle unknown | `surface`, faint dot grid |
| Selected / focused | gold `focus` ring 3 px |
| Related / peer highlight | not used (no peer highlight in this puzzle) |
| Black | `shade` solid block |
| White | `pane` cream, drawn window frame and mullions |
| Conflict | `status` text in `error` with the rule sentence; the offending cell shakes once |
| Clue (fixed) | `clue`, number |
| Completed group | a numbered square whose four sight lines are closed (each ends at a black square or the edge, no blank on the way) and whose count is right gets a 3 px `accent_ink` inner ring and ", done" in its spoken name; it pulses once and plays the soft place cue when it first closes (`Rules.clue_done`) |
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
act: tap a blank square (black -> white -> unknown), or Undo, Hint, Restart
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

110 authored boards, read from `scripts/level_factory.gd`. The three rules (no two black squares share an edge, white stays connected, each number sees exactly its count) never change. Each board has exactly one solution (checked by `tests/test_levels.gd` and the solver in `tools/levelgen/kuromasu-windows.py`, which also writes the file).

Size bands run in ascending order, one band per size:

| Boards | Size | Clues per board | Clues ÷ squares | What is new |
| --- | --- | --- | --- | --- |
| 1–20 | 4×4 | 6–8 | 0.38–0.50 | Teaching range. Board 1 has no idea beyond the three rules. |
| 21–50 | 5×5 | 8–12 | 0.32–0.48 | 5×5 first appears at board 21. |
| 51–85 | 6×6 | 11–15 | 0.31–0.42 | 6×6 first appears at board 51. |
| 86–110 | 7×7 | 13–19 | 0.27–0.39 | 7×7 first appears at board 86. |

**Ideas (L5, G6).** An idea is a rule the board's unique solution needs, a clue type, a density or a board size. `scripts/level_plan.gd` `ideas_in()` computes each board's ideas from its size and clues, with the same solver as the generator. A rule idea is set when the solver with that rule switched off finds more than one answer. Eleven ideas, one introduced per board at most:

| Board | Idea introduced | Meaning |
| --- | --- | --- |
| 2 | clue2 | a clue of 2 (both neighbours are forced) |
| 10 | corner | a clue in a corner square |
| 16 | dense | half or more of the squares carry a clue |
| 21 | size5 | the 5×5 board |
| 31 | no_touch | black squares may not touch; the solution needs this rule |
| 41 | big_clue | a clue of n + 2 or more (a long sight line) |
| 51 | size6 | the 6×6 board |
| 62 | full_cross | a clue that sees its whole row and column (no black needed in its cross) |
| 74 | connected | white squares must form one region; the solution needs this rule |
| 86 | size7 | the 7×7 board |
| 98 | sparse | 30% or fewer of the squares carry a clue |

- Board 1 (Pale Pane, 4×4) has no idea. Board 1 has the fewest ideas of any board.
- "A clue that sees exactly its line" and "a clue at maximum reach" are one idea here: every square's maximum reach is its whole row and column, so a clue equal to 2n − 1 is both. Merged, not counted twice.
- Gaps between introductions: 8, 6, 5, 10, 10, 10, 11, 12, 12, 12. The largest is 12 and the last idea arrives at board 98 (N − 12). `tests/test_level_plan.gd` checks these rules, and the generator checks them too.
- **Introduce → test → combine:** each new idea is used on the next board in 10 of 11 cases; sparse is used on board 100, since board 99 is a breather. Later boards mix earlier ideas.
- Dense boards exist only on 4×4 and 5×5, sparse boards mostly on 7×7, and full crosses need a clue of n + 2 or more, which is why big_clue is introduced first. These placements follow the boards each idea can appear on.

**Deduction trace (G3).** `scripts/deduce.gd` applies only four local forced rules (a blank beside a black square is white; a clue that already sees its count closes each sight line with a black; a clue whose longest possible reach equals its count makes all of it white; a blank whose whitening would overshoot a clue is black) and never reads the solution. `tests/test_deduce.gd` checks on all 110 boards that every square it decides matches the unique solution. Measured 2026-12-04: these rules alone finish 75 of 110 boards (4×4 20/20, 5×5 23/30, 6×6 24/35, 7×7 8/25); median share decided 1.00, minimum 0.00 (some boards give no local opening). The remaining boards need connectivity or longer reasoning, which is where Hint falls back to naming one square from the solution.

**Breathers (L6).** Boards 9, 18, 27, 36, 45, 54, 63, 72, 81, 90, 99 and 108 are breathers, one in each window 8–10, 17–19, …, 107–109. Difficulty is solver effort: `difficulty()` in `tools/levelgen/kuromasu-windows.py` counts the legal partial placements of a row-major backtracking search over the whole board (clue cells fixed white, black refused beside black, a placement kept when every clue in its row or column can still reach its count; no early stop). A breather scores below the mean of the up to four same-band boards before it and below the next board. Scores: 9 = 12, 18 = 12, 27 = 14, 36 = 14, 45 = 13, 54 = 21, 63 = 21, 72 = 22, 81 = 22, 90 = 35, 99 = 35, 108 = 35. Board 1 scores 12 and is among the three easiest; the schedule keeps every later board at or above that score. `tests/test_breathers.gd` recomputes every score in GDScript and checks each window.

- **Names:** 110 names, all distinct (counted from `scripts/level_factory.gd`), 8 to 19 characters, drawn from window, light and garden words.
- **Original boards:** the six boards from the 60-board round are candidates in the generator, but none is in the 110-board schedule.

## Content runway

Estimates only; no solve time has been measured in play.

| Board size | Boards | Estimated minutes per board (unmeasured) | Subtotal |
| --- | --- | --- | --- |
| 4×4 | 20 | 2 | 40 min |
| 5×5 | 30 | 4 | 120 min |
| 6×6 | 35 | 7 | 245 min |
| 7×7 | 25 | 10 | 250 min |
| **Total** | **110** | | **655 min ≈ 10.9 hours** |

The checklist target (L7) is about 600 minutes (10 hours at 15 minutes a day). The runway is 55 minutes (9%) over that target. At 15 minutes a day, the 110 boards last about 44 days. Today's board draws from the same 110, so it adds no new content.

## Content pipeline (L8)

New boards: `python3 tools/levelgen/kuromasu-windows.py --fresh SEED [--count 20] [--out PATH]`. It uses the same board builder and checks as the shipped set (unique solution re-proven, canonical duplicates against shipped and earlier boards rejected), skips any board equal to a shipped one, and writes nothing under `games/`; `--out PATH` writes JSON to that path only. The last line is `FRESH kuromasu-windows seed=<SEED> made=<N> verified=<N> shipped_duplicates=0 seconds=<T>`, with exit 0 only when made equals verified equals N. Fresh boards are not placed on the idea schedule, and their names ("Fresh 5x5 001") are placeholders for the content team.

## Hints, daily board and badges

- **Hints** (`scripts/hints.gd`, `scripts/hint_log.gd`): a two-press hint. The first press names the next step without changing the board: a wrong mark is pointed out first; otherwise a clue whose sight line is full (the next square must be black) or whose open squares all have to be white is named; then a white square beside a black one; last, the clue with the fewest open squares. The second press on the same board fills in that one square through `_set_entry`, so Undo removes it. Hint is disabled once the board is solved. Reveals are counted per board on this device and shown as "Solved with N hints." Journey hints use the board number as their key; daily hints use `Daily.level_key(today)`.
- **Today's board** (`scripts/daily.gd`, `scripts/main.gd` `_toggle_daily`): one board per local date, `Daily.index_for(today, 110)`. Pressing it copies the journey state, plays the daily board in that copy, and disables Previous and Next. The saved journey, its position and its unlocked boards are never written while the daily board is open. **Back to my boards** returns to the journey board. The label under the button shows `Daily.status_text`, refreshed after each solve. A solve calls `Daily.record_solve`; the streak forgives one missed day. The daily board's marks are kept only for the session (as in Star Atlas); the solve itself is saved in `user://daily.json`.
- **Badges and next goal** (`scripts/milestones.gd`): each journey solve calls `Milestones.record(board number, 110)`, and a new milestone line is added to the solve message. A line under the heading shows the badges earned and the next goal, joined by "  •  ". Badges come at 10 (First Ten), 25 (Quarter Hundred), 50 (Half Hundred) and at all 110 boards (Every Board). Daily solves do not count toward badges.
- **Undo of the solving move (G4):** Undo restores the board and the unlocked count, so Next disables again; badges earned stay. `tests/test_undo_fuzz.gd` covers 55 completing-tap undos plus 1,000 random taps.
- **Night skyline** (`scripts/skyline.gd`): a facade under the badge line with 11 towers, one per chapter of ten journey boards, and ten near-square windows per tower, two per floor on five floors, filled from the bottom left (board 1 of a chapter is the bottom-left window). A solved board's window is lit, so a lit window is the rose fill with a dark mullion cross and an unsolved one is dark plum with no cross. The shape cue keeps lit and dark distinct without colour. The current board's window has a 2 px gold frame. `lit_windows` marks boards below `unlocked - 1` and any key in `milestones.json`. The skyline reads that file only, never writes it, and is hidden on Today's board.

## Events

The game collects no game-specific event-funnel analytics. Store reports provide installs and crashes; shared first-party telemetry provides monthly active device counts. The events below are named by the checklist (E2); the game does not send any of them.

| Event | Where it happens in code |
| --- | --- |
| First launch | `main.gd` `_ready()`: the save file is absent, so `Progress.load_saved()` returns a fresh state. |
| Level start | `main.gd` `_load_level()`, called on launch, Previous, Next, Today's board and Back to my boards. |
| Level solve | `main.gd` `_set_entry()` calls `_on_solved()` on the move that completes a board; `_refresh()` shows the solve message. |
| Level quit | No hook. The app has no quit handler, and Previous and Next change the board without a separate quit event. |
| Hint | `main.gd` `_hint()`, with the `HintLog.step()` result: mistake, nudge or reveal. |
| Daily play | `main.gd` `_enter_daily()` (start) and the daily branch of `_on_solved()` (solve, `Daily.record_solve`). |
