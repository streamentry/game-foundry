# Hidato Walk — design system (v0.2, icon-harmonized)

> **Telemetry:** Configured native releases send minimal first-party usage statistics (such as app opens, sessions and active days) to count monthly active installs (a proxy for MAU). Collection is on by default with a Settings off switch; builds without telemetry configuration, Web exports and forks send nothing. No user content is sent. See [Game Foundry telemetry policy](../../docs/TELEMETRY.md).

## Promise

Hidato Walk gives adults 40+ a calm number-path puzzle: every step is checked against one
visible rule, there is no timer, and a board ends with a clear "Complete.". Primary band to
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
SOLVE: the path lights 1 to N, "One continuous path ... Complete.", meta line updates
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
  The meta line under the heading shows the chapter (journey boards only), then `Milestones.badges_text`
  and `Milestones.next_text`, joined by "  •  ", refreshed on every solve and level change. Daily solves never count toward badges.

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

The board is the icon: a deep violet plate `#3E026D` holds violet tiles, cream numerals
`#FDF9D9` and a gold trail `#FECB38` that runs under the numerals, as on the icon. The page
around the board stays cream paper, so the screen reads as a calm sheet with one object on it.

| Token | Hex | Use |
| --- | --- | --- |
| `bg` | `#FBF6E6` | Scene background (cream paper) |
| `surface` | `#FFFDF6` | Status panel |
| `surface_alt` | `#E9DDF5` | Undo fill: the one tonal button in the utility row |
| `board` | `#3E026D` | The board plate behind the tiles (icon violet) |
| `tile` | `#4B1487` | Empty and entered tiles |
| `tile_selected` | `#5C2AA3` | The selected tile fill |
| `given` | `#2B0A52` | Given (clue) tile fill, with a cream frame |
| `numeral` | `#FDF9D9` | Numerals on tiles (cream, from the icon) |
| `numeral_muted` | `#C9B8E6` | The dot grid on an empty tile |
| `ink` | `#2B0A52` | Headings, body text (deep icon violet) |
| `ink_muted` | `#5E4C7A` | Captions, disabled labels |
| `accent` | `#4B1487` | The filled number pad keys, eyebrow label |
| `accent_ink` | `#FFF8E1` | Text on accent |
| `trail` | `#FECB38` | The gold trail, the selected tile's frame, the focus ring and the solve sweep |
| `success` | `#1E6B45` | "Complete." status text |
| `error` | `#A3263A` | Conflict status text |
| `focus` | `#FECB38` | 3 px focus ring on a tile (gold, on the violet board) |
| `disabled_bg` | `#E2DAEA` | Reserved: no visible control uses it since round 4. Disabled keys and actions are quiet outlines (`ink_muted` 1 px border, `ink_muted` label) |
| `disabled_ink` | `#5E4C7A` | Disabled button text |
| `border` | `#B9A8D0` | 1 px control borders |

**Contrast (WCAG 2.x, computed):**

- `ink` on `bg` 15.3:1; `ink` on `surface` 16.3:1
- `numeral` on `tile` 11.3:1; `numeral` on `board` 13.8:1; `numeral` on `given` 15.6:1
- `numeral` on `tile_selected` 8.5:1; `numeral_muted` on `tile` 6.6:1
- `trail` on `board` 9.6:1 (the trail is a shape cue too, not a text colour)
- `accent_ink` on `accent` 11.3:1
- `error` on `bg` 6.7:1; `error` on `surface` 7.1:1
- `success` on `bg` 6.0:1
- `disabled_ink` on `disabled_bg` 5.5:1
- `ink_muted` on `bg` 7.0:1

The trail never crosses a numeral: stones sit on the shared edge or corner between two squares,
not in the centre, and the numerals keep their 4 px `board`-coloured outline on top.

**Colour is never the only cue.** Selected = 3 px gold frame on a lighter tile. Given = dark
`given` tile with a 3 px cream frame, and not tappable. Entered = plain tile, no frame. Empty =
tile with a faint dot grid. Conflict = red text sentence naming the numbers. Trail = a gold stone
on the edge between two placed numbers one step apart, so a missing or wrong link shows as no stone.
Solved = "Complete." text, not just the colour change.

## 3. Typography (px, system font)

| Role | Size | Weight | Notes |
| --- | --- | --- | --- |
| Eyebrow | 16 | regular | accent colour, uppercase label |
| Headline | 27 | regular | "Every step touches the next." |
| Heading (puzzle name) | 16 | regular | "PUZZLE n OF 130 • name" |
| Body / status | 16 | regular | instructions, progress, status |
| Button label | 17 | regular | keypad, actions |
| Cell digit | 23 | regular | numeral inside a 71 px tile, 4 px `board` outline (60 px tiles on 6 × 6) |
| Caption / help | 16 | regular | footer rule note (the 16 px floor applies) |

No bold face is shipped; hierarchy comes from scale and colour. Text reflows (autowrap) and the
screen scrolls rather than shrinking type.

## 4. Spacing and layout

- Base unit 4 px. Screen margins 17 px left/right, 21 px top, 22 px bottom.
- Column separation 12 px; utility row gaps 8 px; keypad gaps 5 px; grid gutter 3 px.
- Grid cells 71 × 71 px (4 × 4 board). Keypad keys are 44 px tall with 5 px gaps so the pad and the utility row fit a 375 × 667 screen without scrolling; utility buttons are 54 px tall, 78 px wide at least. **Touch targets:** keys 44 px (the A4 minimum), actions 54 px.
- Layout tested at 414 × 896 (portrait). Vertical scroll is the overflow strategy; nothing
  overlaps or clips horizontally.

## 5. Components

- **Board plate:** a `board` panel with radius 18, a 4 px shadow and 10 px inner padding around
  the tile grid. The grid gutter is 3 px, so the trail stones sit in the gutter.
- **Board tile (editable, empty or entered):** `tile` fill, radius 12, no frame. Pressed darkens
  8 %. Focus = 3 px `focus` ring, transparent fill. Empty shows a faint drawn dot grid in
  `numeral_muted` (no glyph); an entered number shows in `numeral`.
- **Numeral:** a child label on each tile, so it draws above the tile's blank dots; 23 px,
  `numeral`, 4 px `board` outline. Its accessibility name lives on the tile.
- **Given / clue tile:** `given` fill, 3 px `numeral` frame, radius 12, always disabled (not
  tappable), same look in all states.
- **Selected tile:** `tile_selected` fill, 3 px `trail` frame.
- **Keypad (1 to the board's last number, 16/25/36) buttons: the one filled group.** A number not
  yet on the board uses the primary style (`accent` fill, `accent_ink` text, 44 px tall, 5 px gaps).
  A number already on the board turns into an outlined key (`surface` fill, 1 px `border`, `ink`
  text, 16.3:1) with the accessibility description "Already on the board". Keys stay enabled, so a
  number can still be moved. Filled versus outlined differs in fill and luminance, so it reads in
  greyscale (`test_pad_state.gd`).
- **Trail stones:** between every two consecutive numbers that are each placed once and touch,
  a stone sits on their shared edge or corner: a 5 px `trail` dot inside a 7 px `ink` ring, drawn by
  an input-ignoring layer over the grid from the pure `Rules.links()`. A clashing or repeated
  number gets no stone. The stones are static (nothing to reduce) and sit in the 3 px gutter, clear
  of the digits (checked in a 414 × 896 capture of board 64). Tests: `test_trail_links.gd`.
- **Utility row, one row directly under the pad, in the order Undo, Erase, Hint, Restart** (Restart
  always last). It is a flow row, so at Larger text an item wraps rather than pushing the column off
  screen. Every item is 78 px wide at least and 54 px tall. Undo is the one tonal button (`surface_alt`
  fill, 2 px `ink` border, `ink` text). Erase, Hint and Restart are outlines of the same size
  (`paper` fill, 2 px `ink` border, `ink` text). Disabled: a quiet outline with `ink_muted` text and
  no fill.
- **Quiet navigation (Previous, Next puzzle, Today's board in one wrapping row):** no fill, no
  border, `ink_muted` text (`ink` on hover, pressed and focus), at least 54 px tall. Disabled: text
  only, `ink_muted` label (7.0:1 on `bg`), no fill. Copy challenge is a quiet text line of its own.
- **Help line (first journey board only):** the footnote "A diagonal corner counts as touching.
  Every number from 1 through N belongs exactly once. No timer or forced assistance." shows only on
  the first journey board (state level 0, not Today's board), so later boards stay uncluttered.
- **Button states:** normal, hover (fill +5 %, shadow +1), pressed (fill −8 %, no shadow),
  focus (3 px `focus` ring), disabled (quiet outline, `ink_muted` label, no fill, no shadow).
- **Reduce-motion control:** `CheckButton` labelled "Reduce motion", 16 px, 48 px tall, below
  the navigation row.
- **Panels / status banner:** the status line under the grid, 15 px. Text colour: `success`
  when solved, `error` on conflict, `ink` otherwise.

## 6. States

| State | Look | Non-colour cue |
| --- | --- | --- |
| Idle editable | `tile`, no frame | empty dot grid or number |
| Selected | `tile_selected`, 3 px `trail` frame | frame |
| Trail stone | a 5 px `trail` dot in a 7 px `ink` ring on the shared edge of two placed numbers one step apart | stone shape; no stone where the path does not yet touch |
| Related / peer highlight | **not shipped**: the status sentence names the conflicting pair instead | text |
| Conflict | status text in `error`; the entered tile shakes once | sentence naming the numbers |
| Linked pair | a trail stone on the shared edge or corner of n and n+1 | stone shape |
| Completed group | not used. Completion is judged on the whole path | — |
| Solved | status "Complete." in `success`; the trail is whole and the solve sweep plays once | text (the sentence "Complete.") |
| Given | `given`, 3 px `numeral` frame, disabled | frame + disabled |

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
intro, slide, sweep, or celebration pieces. Solved state stays visible through the whole gold trail
and "Complete." text. Nothing flashes at any setting.

## 9. Haptics, accessibility, icon and screenshots

- **Haptics:** light patterns for tap, place, mistakes and solve, each switchable with Vibration; see § Sound and haptics.
- **Accessibility:** every cell has an accessibility name ("Row r, column c, n or empty");
  every control is focusable; text is 16 px or larger; all touch targets ≥ 48 px; conflict and
  completion are announced as text. Real VoiceOver, Dynamic Type and 200 % scaling are **not
  verified** on device.
- **Icon:** keep the existing violet tile icon; this palette was matched to it, so no icon
  change is needed.
- **Store screenshots:** launch board (intro settled), a selected cell with the keypad, a
  conflict sentence, and the solved board with "Complete.".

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

The game sends no game-specific event funnel. Store reports provide installs and crashes; shared first-party telemetry provides monthly active install counts. The events the checklist names, and where each one happens in code:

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
