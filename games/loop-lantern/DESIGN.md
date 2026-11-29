# Loop Lantern — visual and motion system (v0.2)

## 1. Positioning, promise, signature

**Positioning:** One line. One complete loop. A short, untimed Slitherlink-style deduction for competent adult players, lit like a lantern in a quiet plum night. It makes no claim to train, treat or improve memory or any cognitive or medical condition.

**Emotional promise:** calm focus, then a single quiet "closed" moment when the loop is complete.

**Three adjectives:** lantern-lit · geometric · gentle.

**Signature interaction:** tap a square, and the square lights up gold and gives a small press; tap a side and the edge draws in gold with a squash-and-settle, like a wick catching. When the loop closes, gold, mint and cream sparks rise once from the board centre and fade.

## 2. Color tokens

Icon-harmonised: the icon is a gold line with lavender dots on a deep plum ground, and the in-game palette uses the same hues and mood.

| Token | Hex | Use |
| --- | --- | --- |
| `bg` | `#2A0039` | Screen ground (matches icon background) |
| `surface` | `#3B1450` | Board fill, toggle row, pressed secondary |
| `surface_alt` | `#4D2366` | Secondary buttons (Undo, Restart, Previous, Copy) |
| `ink` | `#F7EFDC` | Headline, body, clue digits, labels |
| `ink_muted` | `#C9B3DE` | Helper text, disabled labels, board dots |
| `accent` | `#FDD241` | Primary buttons (Top/Right/Bottom/Left, Next), drawn loop, selection edge, focus ring |
| `accent_hover` | `#FFE68A` | Primary hover |
| `accent_pressed` | `#E0B530` | Primary pressed |
| `accent_ink` | `#2A0039` | Text on gold |
| `success` | `#9BE7B5` | Solved celebration accent (never the only cue; the status text says "One closed loop") |
| `error` | `#FF9A8A` | Rule-conflict cue colour (always with the text message) |
| `focus` | `#FDD241` | 3 px focus ring on every control |
| `guide` | `#8A6FA3` | Unused edges on the board (non-text, shown with thin weight) |

**WCAG contrast (computed):**

| Pair | Ratio | Requirement |
| --- | --- | --- |
| ink on bg | 15.84 : 1 | ≥ 4.5 pass |
| ink on surface | 13.08 : 1 | ≥ 4.5 pass |
| ink on surface_alt | 10.49 : 1 | ≥ 4.5 pass |
| ink_muted on surface | 7.84 : 1 | ≥ 4.5 pass |
| accent_ink on accent | 12.50 : 1 | ≥ 4.5 pass |
| error on surface | 7.31 : 1 | ≥ 4.5 pass |
| success on surface | 10.34 : 1 | ≥ 4.5 pass |
| focus (accent) on bg | 12.50 : 1 | ≥ 3 : 1 non-text pass |
| guide on surface | 3.48 : 1 | ≥ 3 : 1 non-text pass (decorative; the drawn loop is the state) |

**State is never colour-only.** A drawn edge is a thick gold line *and* counted in the status line; a conflict is a red-tinted message *and* a shake; a solve is a line of text *and* the sparks.

## 3. Typography scale

System font (no bundled font). Sizes in px at the 414 × 896 base.

| Role | Size | Weight | Use |
| --- | --- | --- | --- |
| Kicker | 12 | regular, gold | "LOOP LANTERN / FIND THE WAY AROUND" |
| Title | 27 | regular | "One line. One complete loop." |
| Body | 15 | regular | Instructions, status |
| Heading | 16 | regular | "LOOP n OF 60 • name", progress count |
| Button | 16 | regular | All buttons (min 54 px tall) |
| Caption | 13 | regular, ink_muted | Helper notes |
| Cell digit | 31 | regular | Clue numbers on the board |

## 4. Spacing and layout

- Base unit 4 px; column rhythm 12 px; row gaps 8 px.
- Side margin 17 px; top 23 px; bottom 24 px. Screen scrolls on short phones; nothing is squeezed below its minimum.
- Board: minimum 345 px tall, square, centred, 11 px inset.
- Minimum touch target 48 px (side and action buttons 54 px; the reduce-motion toggle 48 px).
- Layout is never driven by motion; motion uses `offset_transform_*` only.

## 5. Components

- **Board cell (3 × 3):** no border on empty cells; the selected cell gets a 22 % gold fill and a 3 px gold edge (cursor child). Clue cells show cream digits; blank cells show nothing.
- **Drawn edge:** unused = 2 px `guide`; used = 7 px `accent` with round caps. Vertices are 3.5 px `dots` (`#C9B3DE`).
- **Primary buttons (Top, Right, Bottom, Left, Next loop):** normal = gold with plum text; hover = `#FFE68A`; pressed = `#E0B530`; focus = 3 px gold ring with 14 px corners; disabled = surface with muted text.
- **Secondary buttons (Undo, Restart, Previous, Copy):** normal = `surface_alt`; hover = `#5C3078`; pressed = `surface`; focus and disabled as primary.
- **Reduce-motion toggle:** `CheckButton` labelled "Reduce motion", 48 px tall, cream text.
- **Status banner:** the status line under the board. Neutral text by default; conflict text is `error` plus the sentence; solved text is the sentence "One closed loop, every visible clue satisfied."

## 6. States

| State | Board | Text cue |
| --- | --- | --- |
| Idle | Gold cursor on the last selected square | "Select a square, then tap a side…" |
| Selected | Cursor on cell; press dip on tap | Heading shows `selected square r·c` |
| Related / peer | None (no peer highlighting in this game) | — |
| Conflict | Board shakes once; edge stays as drawn | "A square has more sides than its clue allows." / "The line branches…" |
| Completed group | Not used (no per-clue sweep) | — |
| Solved | Sparks from centre, loop stays gold | "One closed loop, every visible clue satisfied." |

## 7. Motion system

Shared timings from `scripts/motion.gd` (unchanged). Motion targets the cursor (a child Control that sits on the selected square) and the board; game state updates before any tween starts.

| Name | Trigger | Duration (ms) | Easing | Property |
| --- | --- | --- | --- | --- |
| press | Tap a square (select) | 90 | Back, out | cursor `offset_transform_scale` 0.92 → 1 |
| pop | Draw or erase an edge (no conflict) | 180 | Back, out | cursor `offset_transform_scale` squash 1.16 × 0.90 → 1 |
| shake | Rule conflict after a toggle | 260 | Sine, in-out | board `offset_transform_position` x, damped |
| stagger_in | Launch: board then Top/Right/Bottom/Left | 16 ms step, 220 | Back/Cubic, out | scale 0.86 → 1, position y 10 → 0, alpha |
| stagger_in | Restart | 220 | Back, out | board scale and alpha |
| slide_swap | Next (+1) or Previous (−1) | 280 | Cubic, out | board x ±48 → 0, alpha |
| celebrate | Solved (once per solve) | ≤ 1100 | Cubic, out | 22 soft pieces from the board centre, alpha fade at mid-life, freed after |

Signature moment: the solve sparks, which are the only large motion in the game.

## 8. Reduced motion

- A visible "Reduce motion" toggle sits in the controls area; the choice persists in `user://settings.json` as `{"reduced_motion": bool}`. It is read on launch and applied immediately when toggled.
- With reduced motion on, every call applies the final state synchronously: no tweens, no sparks, no shake, no slide, no stagger.
- Nothing in the game flashes. The sparks are not a flash and are omitted entirely in reduced motion.

## 9. Haptics, accessibility, icon and screenshots

- **Haptics:** light patterns for tap, place, mistakes and solve, each switchable with Vibration; see § Sound and haptics.
- **Sound:** none shipped.
- **Accessibility checklist:** every button has an `accessibility_name`; the board has one; state is text plus colour; 48 px minimum targets; reduce-motion toggle; scroll on short screens. Not yet verified: VoiceOver/TalkBack, 200 % system text, device contrast under real displays.
- **Icon:** the existing `icon.png` (gold line on plum with lavender dots) is the reference; do not reintroduce the terracotta palette from v0.1.
- **Screenshots:** untouched clue board (launch), one edge drawn (after taps), the status message after a conflict, and the solved state with sparks settling. Capture only in-engine scenes.

## 10. QA checklist

1. Launch: board and side buttons rise in order; nothing overlaps at 414 × 896.
2. Tap a square: cursor dips and returns; state updates before the animation.
3. Draw a conflicting edge: board shakes once, the red conflict sentence appears, and the edge is still undoable.
4. Solve board 1: sparks rise once and fade; the status line reads the solved sentence.
5. Next and Previous slide the board in the correct direction and stop at rest.
6. Toggle reduce motion on: repeat 2–5 and confirm no motion; relaunch and confirm the toggle is still on.
7. Keyboard/gamepad focus ring is visible on every control; no control is unreachable.
8. Run `tests/test_motion.gd` alongside the rules, progress and scene tests; all exit 0 with no `SCRIPT ERROR`.

## Sound and haptics

- **Voice:** glass bell in C major, original sounds synthesized by `tools/store_catalog/sfx.py` (no samples). Mid-range only (about 250 Hz to 4.5 kHz), soft attack, quiet peaks; the solve is the loudest moment, the tap the quietest.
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

Adults 40+ get one calm, untimed Slitherlink-style loop puzzle with sixty verified boards that works offline with no account; the primary age band to test is 50–64, unverified.

## Core loop

```
read the clue numbers
        |
        v
decide which sides belong to the one loop
        |
        v
act: tap a square, then Top / Right / Bottom / Left (draws or erases that side)
        |
        v
feedback: the status line names a conflict (board shakes) or,
          when complete, "One closed loop" with the solve sparks
        |
        v
solve: badge or streak line updates under the heading
        |
        v
Next loop (journey)  or  Back to my boards (today's board)
        ^
        |__ Undo, Restart and Hint can return to any earlier step
```

## Level plan

Read from `scripts/level_factory.gd` (60 boards; sizes are square grids, clues 0 to 3 on the board; the `4` clue is never used).

| Boards | Grid | Count | Unclued squares | Notes |
| --- | --- | --- | --- | --- |
| 1–14 | 3 × 3 | 14 | 2–5 | Board 1 has clue 3 and 3 unclued squares; a 0 clue first at board 3 |
| 15–26 | 4 × 4 | 12 | 6–8 | First 4 × 4 at board 15 |
| 27–40 | 5 × 5 | 14 | 11–14 | First 5 × 5 at board 27 |
| 41–52 | 6 × 6 | 12 | 18–21 | First 6 × 6 at board 41 |
| 53–60 | 7 × 7 | 8 | 25–30 | First 7 × 7 at board 53 |

- **Introduce, test, combine: not followed.** Each band is a size step; the rules that make a board harder (unclued squares, 0 and 3 clues) are already present on board 1 or appear at board 3 alongside existing features. No board isolates one new rule.
- **Breathers (L6): designed.** Difficulty is solver effort: the number of nodes of the uniqueness search (`difficulty()` in `tools/levelgen/loop-lantern.py`, the same DFS over sides in row-major order as the generator's `count_loops`, stopping after two loops, root and leaf counted). `tests/test_breathers.gd` counts the same nodes. Scores are in the test output; the 3 × 3 band runs from about 30 to 380 nodes and the 7 × 7 band from about 500 to 34,600.
  - Order: `--reorder` (no board content changes; names travel with boards). Within each size band, which stays ascending, board 1 is the band's easiest board (kept at 1 only if it is among the three easiest). The next easiest boards fill that band's breather slots and the rest keep ascending score order. Ties break by name.
  - Breathers at boards **9, 18, 26, 36, 45, 55** (scores 35, 59, 63, 170, 364, 522). Gaps are 8 to 10 boards, one per window 8–10, 17–19, 26–28, 35–37, 44–46 and 53–55.
  - Band rule: a breather is below the mean of up to four earlier boards in its own band (at least one) and below the next board in its band. Two windows cannot meet the four-board rule inside their band: board 18 has three earlier 4 × 4 boards, board 26 is the last 4 × 4 board (no next board in its band), and board 55 has two earlier 7 × 7 boards. Those breathers use the shorter comparison.
  - Board order changed (old → new; boards not listed kept their number: 8, 17, 38, 40, 43, 55, 57, 60): 9→1, 10→2, 7→3, 6→4, 11→5, 2→6, 4→7, 14→9, 13→10, 12→11, 3→12, 1→13, 5→14, 19→15, 15→16, 21→18, 25→19, 16→20, 23→21, 18→22, 24→23, 26→24, 22→25, 20→26, 37→27, 29→28, 33→29, 31→30, 28→31, 36→32, 34→33, 27→34, 39→35, 30→36, 32→37, 35→39, 48→41, 47→42, 45→44, 42→45, 51→46, 41→47, 46→48, 50→49, 44→50, 52→51, 49→52, 54→53, 58→54, 53→56, 59→58, 56→59. Tests that pinned board 1's content were updated: `tests/test_motion.gd` now uses cell 3 (clue 3) for the normal-motion place, since cell 0 (clue 1) would conflict.
- **Breathers are a proxy.** Solver effort is not measured play time; confirm with median solve times from real play before relying on the sawtooth.
- **Milestones (P4):** badges at 10, 25, 50 and all 60 boards (see the badges section).
- **Names:** 60 names, all distinct, the longest 14 characters and at most two words (for example "Copper Window", "Great Circuit").
- **Distinct boards:** all 60 clue grids differ under the eight rotations and reflections (`tests/test_level_symmetry.gd`); no duplicate pairs were found.

## Content runway

Estimates are **unmeasured**, set by grid size for planning only: 3 × 3 about 3 min, 4 × 4 about 5 min, 5 × 5 about 8 min, 6 × 6 about 12 min, 7 × 7 about 18 min.

- 14 × 3 + 12 × 5 + 14 × 8 + 12 × 12 + 8 × 18 = 502 min, about **8.4 hours** of play for the 60 journey boards.
- Target (checklist L7): 10 hours at 15 minutes a day, which is 600 min.
- **Falls short by about 100 minutes** (roughly five or six more 7 × 7 boards at the estimate). Today's board draws from the same 60 boards, so it adds days of variety but no new runway.
- Replace these estimates with the median solve time from real play before relying on them.

## Hints, daily board and badges

- **Hints (G8):** the Hint button works in two presses on the same board. The first press points at a drawn side the loop does not use, or at the clue with the fewest open sides left to decide, and changes nothing on the board. The second press, on an unchanged board, draws one side through the normal move path, so Undo reverses it. Hints are free and unlimited. `HintLog` counts reveals per key and the solve line says "Solved with N hints." Journey key: the board number. Daily key: `Daily.level_key(Daily.today())`.
- **Today's board (P3):** the "Today's board" button loads `Daily.index_for(Daily.today(), 60)` in a copy of the state. The journey is saved in `journey_state` and is not written while the daily board is open, so the daily board cannot unlock or move journey boards. Previous and Next are disabled there. The same button reads "Back to my boards" and returns to the journey board. A daily solve calls `Daily.record_solve`, and the line under the button shows `Daily.status_text`, for example "Today's board is solved." The streak forgives one missed day.
- **Badges (P2, P4):** a journey solve calls `Milestones.record(str(level), 60)`; a new badge adds one line to the solve message. A daily solve does not count toward badges. The line under the heading joins `Milestones.badges_text(60)` and `Milestones.next_text(60)` with "  •  ".

## Events

Measured in App Store Connect and Play Console reports. The game collects no analytics and has no event-logging code.

| Event (E2) | Where it happens in code |
| --- | --- |
| First launch | `main.gd` `_ready()` on a fresh install: `Progress.load_saved()` finds no `user://loop_lantern_v1.json` and returns the first-board state |
| Level start | `main.gd` `_load_level()` (journey, next, previous, daily entry) |
| Level solve | `main.gd` `_set_entry()` when `Rules.complete` turns true, which calls `_on_solved()` |
| Level quit | No explicit event. Leaving a board happens in `_next()`, `_previous()` and `_toggle_daily()`; closing the app is not hooked |
| Hint | `main.gd` `_hint()`, nudge and reveal through `HintLog.step()` |
| Daily play | `main.gd` `_enter_daily()` and `_leave_daily()`; the solve is recorded in `_on_solved()` through `Daily.record_solve` |
