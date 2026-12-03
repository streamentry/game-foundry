# Hidato Walk — design system (v0.2, icon-harmonized)

## Promise

Hidato Walk gives adults 40+ a calm number-path puzzle: every step is checked against one
visible rule, there is no timer, and a board ends with a clear "Complete!". Primary band to
test: 50–64, unverified.

## Core loop

```
READ the board: numbers, given squares, "PUZZLE 4 OF 130"
  |
  v
DECIDE which square and which number (Hint, first press: where to look)
  |
  v
ACT: tap an empty square, tap a number on the pad; Erase, Undo, Restart
  |
  v
FEEDBACK: "x of y squares filled"; a clash names the pair ("5 and 6 must touch")
  |
  v
SOLVE: the path lights 1 to N, "One continuous path ... Complete!", badge line updates
  |
  v
NEXT: Next puzzle on the journey, or Today's board; back to READ
```

## Level plan

130 boards, generated in order by `tools/levelgen/hidato-walk.py` (`--write` rewrites
`scripts/level_factory.gd`). Sizes: 35 boards at 4 × 4 (levels 1–35), 43 at 5 × 5 and 52 at 6 × 6.
Sizes mix from level 36 on, and `tests/test_level_plan.gd` checks the schedule from the data.

**Ideas.** An idea is a rule or a thing a board can add. Each board's ideas are computed from
its data (size, clues, reference path) by `ideas_of()` in the generator and `ideas_in()` in
`scripts/level_plan.gd`; the names are in `IDEA_NAMES`. The 14 ideas:

| Board | New idea | What the player meets |
| --- | --- | --- |
| 9 | diag | The path needs a diagonal step. |
| 18 | gap2 | Two missing numbers in a row between clues. |
| 27 | turnback | The path folds back along one axis. |
| 36 | size5 | A 5 × 5 board. |
| 45 | corner | Number 1 sits in a corner square. |
| 54 | clue_2 | Number 2 is shown as a clue. |
| 63 | size6 | A 6 × 6 board. |
| 72 | sparse | A third or fewer of the squares are clues. |
| 81 | gap4 | Four missing numbers in a row between clues. |
| 90 | gap6 | Six missing numbers in a row between clues. |
| 99 | zigzag | Two diagonal steps in a row. |
| 108 | clue_4 | Number 4 is shown as a clue. |
| 117 | corner_both | Number 1 and the last number both sit in corners. |
| 126 | clue_nm1 | The number before the last is shown as a clue. |

- **Board 1** ("Stone Orchard") uses no idea: 4 × 4, an orthogonal path, 13 clues, every gap one square.
- **Introduce → test → combine.** Every introduction is a breather board, so the new idea is first
  met on an easy board. Later boards reuse it and mix it with earlier ideas (for example, board 111,
  a 5 × 5 board, uses `diag`, `gap2`, `gap4`, `turnback` and `zigzag` together).
- **Spacing.** Each new idea arrives 9 boards after the last. The last one is at board 126, which
  is within the last 12 boards (118–130).
- **Breathers (L6).** Boards 9, 18, …, 126 (14 breathers, one per idea). Board 130 has no
  breather; the next multiple of 9 is 135, past the end. Each breather scores below the average of
  up to 4 earlier boards of its own size and below the next board. Scores (search nodes, see
  below) at the breathers: 9 = 17, 18 = 17, 27 = 19, 36 = 58, 45 = 51, 54 = 120, 63 = 1058,
  72 = 156, 81 = 90, 90 = 922, 99 = 117, 108 = 6777, 117 = 1127, 126 = 160.
  Board 1 scores 17, among the 3 easiest.
- **Not built.** Orthogonal-only steps, a hidden 1 or N, and void squares are not in the rules
  (the rules require 1 and N as clues and allow king steps only), so they are not ideas here.
  Adding any of them would be a rule change and needs its own tests.
- **Names.** 130 names, all distinct (checked by `test_levels.gd`), 1–3 words, 8–17 characters.

**Difficulty score (breathers).** `difficulty_of()` in `tools/levelgen/hidato-walk.py` counts
the search nodes of the full Hamiltonian search for each board: every call of the walk is
one node, with the same pruning and candidate order as `rules.gd` `_count()`.
`tests/test_breathers.gd` recomputes the same count in GDScript and matches every board.
Difficulty is otherwise measured only by blank squares here, not by solve time or player data.

## Content runway

Estimates below are **unmeasured** (no playtest or store timing exists yet):

| Band | Boards | Estimated minutes per board | Estimated minutes |
| --- | --- | --- | --- |
| 4 × 4 | 35 | about 2 | 70 |
| 5 × 5 | 43 | about 4 | 172 |
| 6 × 6 | 52 | about 7 | 364 |
| **Total** | **130** | | **606 ≈ 10.1 hours** |

The checklist target (L7) is 10 hours at 15 minutes a day. This meets it, by about six minutes.
Today's board draws from the same 130 boards, so it adds no new runway.

### Content pipeline (L8)

`python3 tools/levelgen/hidato-walk.py --fresh SEED [--count 20] [--out PATH]` makes new boards
from any seed with the same builder and checks (unique solution, king path, no shipped board
under rotation or reflection, unused names). It never writes into `games/`; `--out` writes JSON
only where the caller points. Fresh boards skip the idea schedule and breather rule, and use
sizes 4, 5 and 6 in turn. Result line, for seed 777001: `FRESH hidato-walk seed=777001 made=20
verified=20 shipped_duplicates=0 seconds=5.2`. Running without `--fresh` writes the same
factory file as before, byte for byte.

## Hints, daily board and badges

- **Hint (G8).** The Hint button calls `Hints.next_hint` (`scripts/hints.gd`, pure) and
  `HintLog.step` (`scripts/hint_log.gd`). The first press on a board is a nudge: a wrong number
  is named and its square focused ("This number does not belong here"), or the square where
  the next number belongs is pulsed with a sentence such as "Look around the 7: 2 free
  squares touch both 6 and 8." Nothing on the board changes. A second press, with the board
  unchanged, reveals that one number through `_set_entry`, so it can be undone. Hints are free
  and unlimited. Reveals are counted per board on this device and shown in the solve message
  ("Solved with 2 hints."); they are never scored.
- **Today's board (P3).** The button sits under the level navigation (54 pt tall). It plays
  `Daily.index_for(Daily.today(), 130)`, the same board for everyone on the same local date.
  While it is open, the game plays a copy of the state and keeps the journey in
  `journey_state`; `_save()` writes only the journey, and a daily solve restores `unlocked`, so
  the daily board never moves the journey or unlocks boards. Pressing the button again
  ("Back to my boards") returns to the journey board. A solve calls `Daily.record_solve` in
  `_on_solved()`. Below the button, `Daily.status_text` reads "A new board is ready today." or
  "Today's board is solved.", with a streak line from two days. One missed day is forgiven
  (`GRACE_DAYS`). Hints on the daily board use `Daily.level_key(today)`.
  A partly solved daily board is kept for the rest of that day (`scripts/daily_board.gd`), and a
  player who closed the app on it comes back to it. Entering the daily board starts from a copy
  with no journey work in it, so the daily board never opens pre-filled from a journey board.
- **Badges (P2, P4).** Each journey solve calls `Milestones.record(str(level_index), 130)`. The
  returned line ("10 boards solved. You earned the First Ten badge.") is appended to the solve
  message. Badges come at 10 ("First Ten"), 25 ("Quarter Hundred") and 50 ("Half Hundred"),
  and "Every Board" at 130. The 100 badge ("Full Hundred") is also earned on the way, so a full
  run gives five badges.
  A label under the heading shows `Milestones.badges_text` and `Milestones.next_text` joined
  by "  •  ", refreshed on every solve and level change. Daily solves never count toward badges.

## Saving and coming back (G7, U6, P1)

- **Each journey board keeps its work.** `Progress.set_level` remembers the board being left in
  `state["boards"]` (board index → entries) and restores the board entered. Previous and Next
  never wipe a half-finished board; Restart is the way to clear one. Blank boards are not stored.
  Old saves without `boards` load unchanged (save version stays 1); stored boards that fail
  `Rules.valid_entries` are dropped one by one, never the whole save.
- **Backup.** Before replacing `user://hidato_walk_v1.json`, `Progress.save` copies the current
  valid save to `.bak`. `Progress.load_saved` uses the backup when the main file is missing,
  unreadable or invalid, and the status line then says "Your last saved progress was restored."
  until the next move. If a save fails, the status line adds "Progress could not be saved on this
  device. Your board is still here." Tests: `test_board_memory.gd`, `test_save_recovery.gd`.

## 1. Positioning and emotional promise

A quiet walk along a path of numbers. Every step you place has to touch the next one, so the
board reads as a trail you are laying down, not a grid you are grading. The promise is calm
agency: the rules are visible, a wrong step is named in words, nothing ticks, and finishing
the trail feels like arriving somewhere.

**Adjectives:** trail-lit · tactile · unhurried.

**Signature interaction:** on solve, the gold trail lights cell by cell in path order, 1 to 16,
so the player watches their own route get walked. Reduced motion shows the same solved board
without the sweep.

## 2. Colour tokens

Palette sampled from the icon: deep violet background `#3E026D`, gold trail `#FECB38`,
cream numerals `#FDF9D9`. The UI uses the same family, lightened for paper-like reading.

| Token | Hex | Use |
| --- | --- | --- |
| `bg` | `#FBF6E6` | Scene background (cream paper, from the numerals) |
| `surface` | `#FFFDF6` | Editable cells, status panel |
| `surface_alt` | `#E9DDF5` | Given/clue cells (lavender tint of the tile violet) |
| `ink` | `#2B0A52` | Numbers, headings, body text (deep icon violet) |
| `ink_muted` | `#5E4C7A` | Captions, disabled labels |
| `accent` | `#4B1487` | Primary buttons, eyebrow label, focus ring |
| `accent_ink` | `#FFF8E1` | Text on accent |
| `trail` | `#FECB38` | Selected cell fill and solve sweep (always with a 3 px ink border) |
| `trail_soft` | `#FFEFB0` | Editable cells once the path is solved |
| `success` | `#1E6B45` | "Complete!" status text |
| `error` | `#A3263A` | Conflict status text |
| `focus` | `#4B1487` | 3 px focus ring on every control |
| `disabled_bg` | `#E2DAEA` | Disabled buttons (Next when locked, Undo with no history) |
| `disabled_ink` | `#5E4C7A` | Disabled button text |
| `border` | `#B9A8D0` | 1 px control borders |

**Contrast (WCAG 2.x, computed):**

- `ink` on `bg` 15.3:1; `ink` on `surface` 16.3:1; `ink` on `surface_alt` 12.7:1
- `accent_ink` on `accent` 11.3:1
- `ink` on `trail` 9.3:1
- `error` on `bg` 6.7:1; `error` on `surface` 7.1:1
- `success` on `bg` 6.0:1
- `disabled_ink` on `disabled_bg` 5.5:1
- `ink_muted` on `bg` 7.0:1

**Colour is never the only cue.** Selected = gold fill + 3 px ink border. Given = lavender
fill + 2 px ink border + disabled (not tappable). Conflict = red text sentence naming the
numbers. Solved = "Complete!" text, not just the colour change.

## 3. Typography (px, system font)

| Role | Size | Weight | Notes |
| --- | --- | --- | --- |
| Eyebrow | 16 | regular | accent colour, uppercase label |
| Headline | 27 | regular | "Every step touches the next." |
| Heading (puzzle name) | 16 | regular | "PUZZLE n OF 130 • name" |
| Body / status | 16 | regular | instructions, progress, status |
| Button label | 17 | regular | keypad, actions |
| Cell digit | 23 | regular | number inside a 71 px square |
| Caption / help | 16 | regular | footer rule note |

No bold face is shipped; hierarchy comes from scale and colour. Text reflows (autowrap) and the
screen scrolls rather than shrinking type.

## 4. Spacing and layout

- Base unit 4 px. Screen margins 17 px left/right, 21 px top, 22 px bottom.
- Column separation 12 px; action row and keypad gaps 7–8 px; grid gutter 3 px.
- Grid cells 71 × 71 px (4 × 4 board). Keypad buttons and action buttons are at least
  54 px tall, and full width of their column. **Minimum touch target 48 px**, met everywhere.
- Layout tested at 414 × 896 (portrait). Vertical scroll is the overflow strategy; nothing
  overlaps or clips horizontally.

## 5. Components

- **Board cell (editable):** `surface` fill, 1 px `border`, radius 12. Hover lifts shadow
  (2 → 3 px) and lightens fill 5 %. Pressed darkens 8 % and drops shadow. Focus = 3 px
  `focus` ring, transparent fill. Empty shows a middle dot `·`.
- **Given / clue cell:** `surface_alt` fill, 2 px `ink` border, radius 12, always disabled
  (not tappable), same disabled look in all states.
- **Keypad (1 to the board's last number, 16/25/36) buttons:** a number not yet on the board
  uses the primary style (`accent` fill, `accent_ink` text). A number already on the board turns
  into an outlined key (`surface` fill, 1 px `border`, `ink` text, 16.3:1) with the accessibility
  description "Already on the board". Keys stay enabled, so a number can still be moved. Filled
  versus outlined differs in fill and luminance, so it reads in greyscale (`test_pad_state.gd`).
- **Trail stones:** between every two consecutive numbers that are each placed once and touch,
  a stone sits on their shared edge or corner: a 5 px `trail` dot inside a 7 px `ink` ring, drawn by
  an input-ignoring layer over the grid from the pure `Rules.links()`. A clashing or repeated
  number gets no stone. The stones are static (nothing to reduce) and sit in the 3 px gutter, clear
  of the digits (checked in a 414 × 896 capture of board 64). Tests: `test_trail_links.gd`.
- **Secondary buttons (Undo, Erase, Restart, Previous, Copy challenge):** `surface_alt` fill,
  1 px `border`, `ink` text, radius 10.
- **Primary navigation (Next puzzle):** primary style when available; `disabled_bg`/
  `disabled_ink` when locked.
- **Button states:** normal, hover (fill +5 %, shadow +1), pressed (fill −8 %, no shadow),
  focus (3 px `focus` ring), disabled (`disabled_bg`, `disabled_ink`, no shadow).
- **Reduce-motion control:** `CheckButton` labelled "Reduce motion", 16 px, 48 px tall, below
  the navigation row.
- **Panels / status banner:** the status line under the grid, 15 px. Text colour: `success`
  when solved, `error` on conflict, `ink` otherwise.

## 6. States

| State | Look | Non-colour cue |
| --- | --- | --- |
| Idle editable | `surface`, 1 px border | empty dot or number |
| Selected | `trail` fill, 3 px ink border | border thickness |
| Related / peer highlight | **not shipped**: the status sentence names the conflicting pair instead | text |
| Conflict | status text in `error`; the entered cell shakes once | sentence naming the numbers |
| Linked pair | a trail stone on the shared edge or corner of n and n+1 | stone shape |
| Completed group | not used. Completion is judged on the whole path | — |
| Solved | non-given cells `trail_soft`, status "Complete!" in `success`; solve sweep plays once | text (the sentence "Complete!") |
| Given | `surface_alt`, 2 px border, disabled | border + disabled |

## 7. Motion system

Shared module timings from `tools/store_catalog/templates/motion.gd`.

| Name | Trigger | Duration ms | Easing | Property |
| --- | --- | --- | --- | --- |
| press | select an editable cell | 90 | back, ease-out | `offset_transform_scale` 0.92 → 1 |
| pop | place / erase a number | 180 | back, ease-out | `offset_transform_scale` 1.16×0.90 → 1 |
| shake | conflict after placing | 260 | sine, ease-in-out | `offset_transform_position.x` damped ±7 px |
| intro | level load and Restart | 220 (16 ms stagger, max 420) | back / cubic | scale 0.86 → 1, y 10 → 0, alpha |
| slide | Next / Previous puzzle | 280 | cubic, ease-out | board x ±48 px, alpha |
| sweep | solved (path order 1 → 16) | 35 ms stagger over 260 | sine / back | scale 1.08 → 1, `self_modulate` to `trail` and back |
| celebrate | solved | ≤ 1100 | cubic, ease-out | up to 22 soft pieces (ink-violet, gold, success), freed after |

**Signature moment:** the sweep follows path order (the cell holding 1, then 2 … 16), not
reading order. This is the only place the path itself is animated.

## 8. Reduced motion

A visible "Reduce motion" toggle persists in `user://settings.json` as
`{"reduced_motion": bool}` and sets `motion.reduced_motion` on load and on change.
With it on, every motion call applies its final state synchronously: no press, pop, shake,
intro, slide, sweep, or celebration pieces. Solved state stays visible through `trail_soft`
and "Complete!" text. Nothing flashes at any setting.

## 9. Haptics, accessibility, icon and screenshots

- **Haptics:** light patterns for tap, place, mistakes and solve, each switchable with Vibration; see § Sound and haptics.
- **Accessibility:** every cell has an accessibility name ("Row r, column c, n or empty");
  every control is focusable; text is 16 px or larger; all touch targets ≥ 48 px; conflict and
  completion are announced as text. Real VoiceOver, Dynamic Type and 200 % scaling are **not
  verified** on device.
- **Icon:** keep the existing violet tile icon; this palette was matched to it, so no icon
  change is needed.
- **Store screenshots:** launch board (intro settled), a selected cell with the keypad, a
  conflict sentence, and the solved board with "Complete!".

## 10. QA checklist

1. Each colour pair in §2 stays at or above 4.5:1; re-run the contrast list if a hex changes.
2. Every state in §6 is recognisable with the colour removed (greyscale check).
3. Tap a cell, place a number, undo, restart: state updates before any animation ends.
4. Solve board 1 by taps: sweep plays in path order and ends at rest; celebration frees itself.
5. Reduce motion on: no tween starts (`Motion.running` == 0) and the solved board looks the same.
6. Next / Previous slide in and out; locked Next shows the disabled style.
7. Layout at 414 × 896 and a smaller phone width: no clipped number, no button under 48 px.
8. Real-device check on iOS and Android before any claim about comfort or readability.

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

## Events (E2)

The game collects no analytics and sends nothing. Measurement uses App Store Connect and
Play Console reports only. The events the checklist names, and where each one happens in code:

| Event | Where in code | Recorded |
| --- | --- | --- |
| First launch | `main.gd _ready()`, first run with no `user://hidato_walk_v1.json` (`Progress.load_saved()` returns a fresh state) | nothing (no event call) |
| Level start | `main.gd _load_level()`: journey boards, Next, Previous, Today's board | nothing |
| Level solve | `main.gd _set_entry()`, when a move completes the path, via `_on_solved()` | nothing |
| Level quit | not implemented: the game has no quit or background hook | nothing |
| Hint | `main.gd _hint()`, actions `nudge`, `reveal`, `mistake`, `none` (`HintLog.step`). `test_hint_walk.gd` plays every one of the 130 boards from blank by hints alone: every reveal is correct and the nudge area always contains the revealed square | nothing |
| Daily play | `main.gd _enter_daily()`; daily solve in `_on_solved()` | nothing |

Level quit is the gap: without a hook, drop-off per board cannot be seen in the app. Add one
only if the measurement plan needs it.
