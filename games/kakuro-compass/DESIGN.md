# Kakuro Compass — design specification (v0.2, upgrade pass)

## 1. Positioning, promise, signature

Kakuro Compass is a quiet crossing-sums puzzle: the two clues on each white square are always
readable, so the player reasons with the numbers rather than against the screen. The promise is
an honest puzzle, with no hidden answer filled in and no timer, and it respects an adult's
competence. No health, memory or cognitive-benefit claim is made.

- **Three adjectives:** navigable · scholarly · reassuring.
- **Signature interaction:** tap a white cell and its two crossing sums light up as a "compass"
  on the same card, with the digits that can still fit each run. The selected run's peers are
  tinted, so the eye follows the sum, not the grid.
- **Icon link:** the icon is a navy field, cream cells and one gold compass star, with a navy
  clue cell holding cream numerals. The in-game palette reuses that exact family: navy clue
  tiles with cream numerals, cream open cells, and gold as the single warm accent.

## 2. Color tokens

| Token | Hex | Use |
| --- | --- | --- |
| `bg` | `#F2E9D2` | Page background (cream, close to the icon's cells) |
| `surface` | `#FBF6E8` | Open (white) board cells, inspector card |
| `surface_alt` | `#E6D9B8` | Secondary buttons, pale controls |
| `ink` | `#0B1A3B` | Primary text, entered digits, navy focus ring (icon navy) |
| `ink_muted` | `#4B4F63` | Helper text, captions |
| `accent` | `#C9A24B` | Primary button fill, progress glow (icon gold) |
| `accent_ink` | `#0B1A3B` | Text on the accent fill |
| `clue` | `#0E2550` | Non-editable clue tiles (icon navy) |
| `clue_ink` | `#F6EDD2` | Clue sums on the navy tile |
| `selected` | `#F4DE95` | Active cell fill (gold tint), with a 3 px navy border |
| `peer` | `#EDE3C8` | Cells in the selected cell's across or down run |
| `success` | `#2F6B4A` | Solved status text, always with a check mark |
| `error` | `#9C2F2A` | Conflict status text, always with a "!" prefix |
| `focus` | `#0B1A3B` | 3 px focus ring on every control |

**Contrast (WCAG 2.x, computed):**

- `ink` on `bg` 14.17:1; `ink` on `surface` 15.88:1
- `ink_muted` on `surface` 7.49:1
- `accent_ink` on `accent` 7.14:1
- `clue_ink` on `clue` 12.84:1
- `error` on `surface` 6.82:1; `success` on `surface` 5.85:1
- `focus` on `surface` 15.88:1 (non-text 3:1 met)

The gold `accent` is never used as a border or icon on cream (2.22:1, below 3:1). State is
never color-only: a selected cell has a thicker border, conflicts say "!" and solved says
"All crossing sums…", and completed runs are announced in text.

## 3. Typography

| Role | Face | Size px | Weight |
| --- | --- | --- | --- |
| Kicker | system sans | 12 | semibold, tracking via caps |
| Title | serif (Georgia, Times New Roman fallback) | 29 | bold |
| Heading / inspector title | serif | 17 | bold |
| Body / helper | system sans | 15 | regular |
| Caption / legal line | system sans | 13 | regular |
| Button label | system sans | 17 | semibold |
| Cell digit (entry) | serif | 24 | bold |
| Clue sum in tile | serif | 15 | semibold, two lines |

The serif is a deliberate choice: its numerals echo the icon's "7" and "4" and read as
printed-puzzle, not as default UI.

## 4. Spacing and layout

- Base unit 4 px; section rhythm 10 px; page gutters 16 px horizontal, 17 px top, 25 px bottom.
- Board gap 3 px; cell 69 × 69 logical px on 5×5, 58 × 58 on 6×6 and 50 × 50 on 7×7 boards, on a 414 × 896 base (scroll on short screens).
- Keypad gap 7 px; action row gap 8 px.
- Minimum touch target 48 px; all buttons are 52 px tall.
- Corner radius: 12 px for buttons and panels, 7 px for board cells (cells stay flatter than
  controls so the grid reads as paper).
- Shadows: a 4 px soft shadow under the inspector card only; no shadows on the grid.

## 5. Components

- **Board cell (open):** `surface` fill, 1 px `#A7B3BD`-family hairline border; entered digit in
  `ink` serif. Normal, hover (`#F6F0DE` fill), pressed (`selected`), focus (3 px navy ring),
  disabled not used (open cells are always selectable).
- **Selected cell:** `selected` fill, 3 px navy border.
- **Peer cell:** `peer` fill plus a 2 px `ink_muted` outline (a shape cue, not tint alone); applies to the selected cell's across and down runs.
- **Clue tile (non-editable):** `clue` fill, `clue_ink` text, no border; the sums stacked as
  "↓ n" over "→ n".
- **Keypad digit:** primary style: `accent` fill, `accent_ink` text. Hover `#D9B25E`, pressed
  `#B8903A`, focus 3 px navy ring, disabled `surface_alt` with `ink_muted` text.
- **Secondary button** (Undo, Erase, Restart, Previous, Copy): `surface_alt` fill, `ink` text.
  Hover `#DCCBA6`, pressed `#CDB98E`, focus 3 px navy ring, disabled 45 % opacity.
- **Reduce-motion toggle:** a `CheckButton` labelled "Reduce motion", in the action area, with
  `ink` text and the same focus ring.
- **Inspector card:** `surface`, 12 px radius, 4 px shadow; holds the across, down and both-sums
  lines.
- **Status banner:** the feedback label. Neutral text in `ink_muted`; conflict in `error` with a
  "!" prefix; solved in `success` with a check mark.

## 6. States

- **Idle:** first open cell selected, all others `surface`.
- **Selected:** gold tint, thick navy border; inspector shows its runs.
- **Related / peer:** `peer` fill on the cells of the selected across and down runs.
- **Conflict:** the cell's run text turns `error` with "!"; the selected cell shakes once.
- **Completed group:** a run whose cells are all filled and sum correctly gets a gold sweep
  across its cells and the status line says "Across N complete" or "Down N complete".
- **Solved:** all runs complete, banner "All crossing sums agree. You solved this puzzle!",
  board sweep, and one celebration burst.

## 7. Motion system

Shared timings from `scripts/motion.gd` (unchanged template).

| Name | Trigger | Duration ms | Easing | Property |
| --- | --- | --- | --- | --- |
| press | select a white cell | 90 | back-out | offset scale 0.92 → 1 |
| pop | digit placed, changed or erased | 180 | back-out | offset scale 1.16 × 0.90 → 1 (squash) |
| shake | placement conflicts with a run | 260 | sine in-out | offset position x, damped |
| intro | level load / restart | 16 stagger, 220 | back / cubic out | offset scale 0.86 → 1, y +10 → 0, alpha |
| sweep | a run completes; solved sweeps all | 35 stagger, 260 | sine / back out | offset scale 1.08 → 1, self modulate glow |
| slide | next / previous board | 280 | cubic out | offset x ±48 → 0, alpha |
| celebrate | solved | ≤ 1100 | cubic out | up to 22 soft tiles, then freed |

**Signature moment:** the completed run's gold sweep travels along its cells in reading order,
as if the sum "lights up" on the compass. Solved adds the restrained burst from the centre of
the board; nothing flashes.

## 8. Reduced motion

- Every call becomes instant: `motion.reduced_motion = true` applies the final state
  synchronously, creates no tweens.
- The celebration burst is omitted entirely; solved shows the banner only.
- Conflicts still show the "!" text and the `error` color; no shake.
- The setting persists in `user://settings.json` as `{"reduced_motion": bool}` and applies on
  launch.
- No flashing anywhere (WCAG 2.3.1 is respected; no full-screen or strobing effect exists).

## 9. Haptics, accessibility, icon and screenshots

- **Haptics:** light patterns for tap, place, mistakes and solve, each switchable with Vibration; see § Sound and haptics.
- **Sound:** none shipped.
- **Accessibility checklist:** each cell has a text label with row, column and digit; each clue
  has direction and target; focus rings on every control; keyboard digits and Backspace; no
  timers; contrast figures in section 2; reduce-motion toggle; text sized to 16 px minimum for
  body.
- **Icon:** keep the existing icon; it is the palette reference (navy, cream, gold).
- **Screenshots:** untouched board showing the selected cell and both run inspectors; a
  conflict shot showing "!" text; a completed run with its gold sweep; and the solved board.
  Captured with `tools/store_catalog/capture.gd`.

## 10. QA checklist

1. Each cell is tappable at 48 px or more on a 414 × 896 base, and nothing clips at 320 px width.
2. Focus ring is visible on every control, and the keypad reaches every digit with the keyboard.
3. Every state is readable without color: selected (border), conflict ("!"), solved (text).
4. Reduce motion on: placing a digit shows the final value with no tween; `Motion.running()` is 0.
5. Reduce motion off: a placement returns to rest within about 0.6 s; no offset drift.
6. Undo, erase, restart and board navigation still update state immediately during animation.
7. Solved board: the celebration frees all its pieces and the status line is correct.
8. Existing rule, progress and scene tests stay green.

## Sound and haptics

- **Voice:** soft piano in G major, original sounds synthesized by `tools/store_catalog/sfx.py` (no samples). Mid-range only (about 250 Hz to 4.5 kHz), soft attack, quiet peaks; the solve is the loudest moment, the tap the quietest.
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

Kakuro Compass gives an adult who enjoys crossing sums a calm, honest puzzle with one fair answer, no timer and no hidden solution, for adults 40+ (primary band to test: 50–64, unverified).

## Core loop

```
read the two sums on a crossing  (clue tiles: ↓ down, → across)
        |
        v
decide: tap a white square  --->  Compass lists the digits still possible
        |                         for its across and down runs
        v
act: type 1–9 (keypad or keyboard), Erase, Undo or Restart
        |
        v
feedback: the digit pops; a run that can no longer work shakes and
          its status line says so; a finished run sweeps gold
        |
        v
solve: every run is complete and correct  --->  banner, sweep, burst
        |
        v
next: Next puzzle (journey), or Today's board (one shared board a day)
```

## Level plan

Sixty authored boards, read from `scripts/level_factory.gd` (the only rules are the sums and "no repeated digit within one run", both on from board 1). The order changes board size and run length, not the rules.

| Boards | Size | Open squares | Longest run | What is new |
| --- | --- | --- | --- | --- |
| 1–8 | 5×5 | 7–8 | 3 | Teaching range. 3-square runs first appear at board 1 (Pale harbor). |
| 9–14 | 6×6 | 8 | 4 | 6×6 board and 4-square runs first appear at board 9 (Gilded gate), together. Board 9 is a breather. |
| 15–17 | 6×6 | 9–10 | 4 | The largest 6×6 boards, 9 and 10 squares (Copper bell, Wide meadow, River knot). |
| 18 | 6×6 | 8 | 2 | Pair-only (Tin roof): every run is two squares. Breather. |
| 19–26 | 6×6 | 8–10 | 3–4 | Mixed run lengths. |
| 27 | 6×6 | 8 | 2 | Pair-only (Long shadow). Breather. |
| 28–32 | 6×6 | 8–9 | 3–4 | Mixed run lengths. |
| 33–35 | 7×7 | 12 | 4–5 | 7×7 first appears at board 33 (Clover field); 5-square runs first appear at board 35 (Ember road). |
| 36 | 7×7 | 12 | 2 | Pair-only (Field of sums). Breather. |
| 37–44 | 7×7 | 12–16 | 3–5 | Board 44 (Compass rose) has 16 squares. |
| 45 | 7×7 | 12 | 2 | Pair-only (Owl hollow). Breather. |
| 46–53 | 7×7 | 12–18 | 4–5 | Board 53 (Dawn crossing) is the largest at 18 squares. |
| 54–60 | 7×7 | 12–14 | 4–5 | Board 54 (Deep forest) is a breather. |

- **Difficulty score** (`tools/levelgen/kakuro-compass.py`, `difficulty()`; checked in `tests/test_breathers.gd`): `1000 × (open squares + links) + 10 × longest run + total of clue targets`, where links = the sum over runs of (run length − 1). The first term is the main one. Open squares alone would rank every 6×6 board above every 5×5 board, so the links term keeps the size bands apart. The longest run and the target total break ties.
- **Order:** the 60 boards are a fixed permutation, written by `python3 tools/levelgen/kakuro-compass.py --reorder`. Board content and names are unchanged. Board 1 is the easiest board (score 15074, Pale harbor); First crossing moved to board 5. Size bands stay ascending (5×5, then 6×6, then 7×7).
- **Breathers:** boards 9, 18, 27, 36, 45 and 54, each with a score below the average of the four boards before it and below the board after it. Their scores are 17096, 16116, 16088, 24154, 24178 and 25158. Four of the six are pair-only boards (18, 27, 36, 45). Each window (8–10, 17–19, 26–28, 35–37, 44–46, 53–55) holds one.
- **Introduce → test → combine:** not met as the checklist describes. The new run length and the new board size arrive with other changes in the same board, never alone. Pair-only boards come after their size is already in use.
- **Depth (one new idea every 8–12 levels):** met for 1–9 (run length 3 at board 1; 6×6 and run length 4 at board 9). Not met from board 10 to 32 (23 boards with no new size or run length) or from board 36 to 60 (no new run length after board 35, and no new size after board 33).
- **Names:** 60 names, each distinct (checked in `tests/test_levels.gd`), 8–14 characters, drawn from everyday places and seasons (harbor, orchard, meadow, lantern, winter). The data has no named packs, so there is no chapter structure yet.

## Content runway

Estimates only; no solve time has been measured in play.

| Board size | Boards | Estimated minutes per board (unmeasured) | Subtotal |
| --- | --- | --- | --- |
| 5×5 | 8 | 3 | 24 min |
| 6×6 | 24 | 5 | 120 min |
| 7×7 | 28 | 7 | 196 min |
| **Total** | **60** | | **340 min ≈ 5.7 hours** |

The checklist target (L7) is 10 hours for a player who plays 15 minutes a day, which is 600 minutes. **The runway falls short:** about 4.3 hours (roughly 260 minutes) short on these estimates. At 15 minutes a day, the 60 boards last about 23 days. Matching the target at this mix would need about 106 boards, or about 10 minutes on average per board. Today's board draws from the same 60, so it adds no new content.

## Hints, daily board and badges

- **Hints** (`scripts/hints.gd`, `scripts/hint_log.gd`): a two-press hint. Press one shows a mistake (a wrong digit is named, the board does not change), or else the run to look at (its target and row or column), or, on a second press of the same board, fills one correct square through the normal move path, so Undo removes it. Hint is disabled once the board is solved. Reveals are counted per board on this device and shown as "Solved with N hints." Journey hints use the board number as their key; daily hints use `Daily.level_key(today)`.
- **Today's board** (`scripts/daily.gd`, `scripts/main.gd` `_toggle_daily`): one board per local date, `Daily.index_for(today, 60)`. Pressing it copies the journey state, plays the daily board in that copy, and disables Previous and Next. Only the copy changes; the saved journey, its position and its unlocked boards are never written while the daily board is open. Pressing **Back to my boards** returns to the journey board. The label under the button shows `Daily.status_text`, refreshed after each solve. A solve calls `Daily.record_solve`; the streak forgives one missed day.
- **Badges and next goal** (`scripts/milestones.gd`): each journey solve calls `Milestones.record(board number, 60)`; a new milestone line is added to the solve message. A line under the heading shows the badges earned and the next goal, joined by "  •  ". Badges come at 10 (First Ten), 25 (Quarter Hundred), 50 (Half Hundred) and at all 60 boards (Every Board). Daily solves do not count toward badges. The checklist's 100-board milestone is not reachable with 60 boards, so Every Board stands in for it.

## Events

The game collects no analytics. Measurement uses App Store Connect and Play Console reports. The events below are named by the checklist (E2); the game does not send any of them.

| Event | Where it happens in code |
| --- | --- |
| First launch | `main.gd` `_ready()`: the save file is absent, so `Progress.load_saved()` returns a fresh state. |
| Level start | `main.gd` `_load_level()`, called on launch, Previous, Next, Today's board and Back to my boards. |
| Level solve | `main.gd` `_set_entry()` when `_on_solved()` runs (once per solve); the solved branch of `_refresh()`. |
| Level quit | No hook. The app has no quit handler, and Previous and Next change the board without a separate quit event. |
| Hint | `main.gd` `_hint()`, with the `HintLog.step()` result: nudge, reveal or mistake. |
| Daily play | `main.gd` `_enter_daily()` (start) and the daily branch of `_on_solved()` (solve, `Daily.record_solve`). |

