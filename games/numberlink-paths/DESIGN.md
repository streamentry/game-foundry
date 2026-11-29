# Numberlink Paths — independent game design system (v0.3)

## 1. Positioning & emotional promise

A calm, exact Numberlink where every route has a clear reason to exist. The promise: you see each
pair settle into its path, and the board tells you plainly when something branches. No health,
memory or cognition claims, no timer, no streak, no purchase prompt.

**Three adjectives:** woven · directional · grounded.
**Signature interaction:** a route that closes seals itself with a light wave that runs along the
line from its first endpoint to its second, in path order, in that route's colour.
**Pen palette:** the player picks a numbered pen chip, then paints squares with it.

## 2. Colour tokens

Palette taken from the icon: deep teal ground and an orange route, on paper.

| Token | Hex | Use |
| --- | --- | --- |
| `bg` | `#FAF8F0` | Screen background (paper) |
| `surface` | `#FFFFFF` | Empty cells, high-contrast text on accent |
| `surface_alt` | `#DFEDEA` | Secondary buttons, Undo/Restart/Previous |
| `ink` | `#1D3F46` | Headings, body text, clue captions |
| `ink_muted` | `#4D6670` | Secondary captions (AA on bg and surface_alt) |
| `accent` | `#1E5F68` | Pen 1 (route 1), primary button, eyebrow label |
| `accent_ink` | `#FFFFFF` | Text on accent and on route B |
| `success` | `#2D6A4F` | Solved celebration sparks (text reads "Solved!") |
| `error` | `#A23B2C` | Conflict outline and conflict warning text |
| `focus` | `#A6520E` | Keyboard focus ring (3 px, route B tone) |
| `route_b` | `#A6520E` | Pen 2 (route 2) fill (same as focus) |
| `pen_3` | `#5B3F9E` | Pen 3 fill, white number |
| `pen_4` | `#A8345E` | Pen 4 fill, white number |
| `pen_5` | `#4C6B12` | Pen 5 fill, white number |
| `border` | `#7A9493` | Idle cell and control outline (3.2:1 on white) |

Contrast (WCAG 2.x, computed):
- ink on surface **11.34:1**; ink on bg 10.67:1
- accent_ink on accent **7.26:1**
- accent_ink on route_b **5.48:1**
- error on surface **6.57:1**
- focus on bg **5.15:1**

State is never colour-only: every pen chip is labelled "Pen N", every painted square shows its
number, endpoints carry a "●" marker, conflicts carry a "!" after the number plus a warning
sentence (and "branch conflict" in the accessibility name), and the solved state carries "Solved!".

## 3. Typography scale (px, system font, regular weight)

| Role | Size | Notes |
| --- | --- | --- |
| Eyebrow | 12 | Uppercase, accent |
| Title | 28 | Two-line max |
| Heading (puzzle name) | 16 | |
| Body / status | 15 | Line height left at engine default |
| Info / rules note | 14 | |
| Button label | 16 | |
| Cell number | 21 (4×4, 5×5), 16 (6×6, 7×7) | Endpoints add a `●` line under the number |
| Pen chip label | 16 | `Pen N`, one chip per pair |
| Fine print | 13 | |

## 4. Spacing & layout

- Base unit 4 px. Screen gutter 16 px left and right; column rhythm 12 px.
- Grid gap 4 px between cells. Cell side 76 px (4×4), 73 (5×5), 60 (6×6), 51 px (7×7); never below 44 px.
- Pen palette: one row of chips above the board, expanding to the screen width, 54 px tall.
- Buttons 54 px tall minimum (above the 48 px target floor). Two-column action rows, 8 px gap.
- Scrolls vertically on short screens; no horizontal scroll. Checked at 414×896.

## 5. Components

- **Board cell (empty):** white surface, 1 px `border`, radius 12, shadow 4 px at 16 % ink,
  no label. Hover darkens fill 5 %; pressed darkens 12 % with no shadow.
- **Pen chip:** 54 px tall, filled with its pen colour, white `Pen N` label. The selected pen has a 4 px
  `ink` ring. Chips are reachable by keyboard and carry accessibility names with their selected state.
- **Board cell (painted):** the fill of its pen with a white number; endpoints add a `●` line.
- **Conflict cell:** the same fill, 3 px `error` outline, and a `!` after the number.
- **Focus:** 3 px `focus` outline on any control, radius 12.
- **Primary button (Next puzzle):** `accent` fill, white label. States: normal, hover (5 % darker),
  pressed (12 % darker, flush), focus (3 px `focus` ring), disabled (surface_alt, muted label).
- **Secondary button (Undo, Restart, Previous, Copy):** `surface_alt` fill, `ink` label, same states.
- **Reduce-motion switch:** a `CheckButton` labelled "Reduce motion", 54 px tall, in the controls.
- **Panels:** no card panels; text sits on paper. **Status banner:** the status line, 16 px.
  Neutral `ink` normally; `error` while a route branches.

## 6. States

- **Idle:** empty cell, `border` outline.
- **Selected:** the chosen pen is ringed; the tapped square presses in before it is painted.
- **Related / peer highlight:** none; the two routes are distinguished by letters and colour.
- **Conflict:** the square whose route degree exceeds its allowance gets the `error` outline, a `!` after its
  number, and the status line turns `error`. Pure rule check (`Rules.branches_at`), no input is blocked.
- **Completed group (a route closed):** the route's cells sweep in path order.
- **Solved:** every cell sweeps, then a celebration of 22 soft pieces from the board centre.

## 7. Motion system

Shared timings from the motion module. The signature moment is the route seal.

| Name | Trigger | Duration (ms) | Easing | Property |
| --- | --- | --- | --- | --- |
| press | tap a blank cell | 90 | back, ease-out | scale 0.92 → 1 |
| pop | a mark is placed | 180 | back, ease-out | scale overshoot to 1.16 × 0.90, settles at 1 |
| shake | placed cell branches | 260 | sine, ease-in-out | position x, ±7 px damped |
| stagger_in | level load, restart | 16 ms per cell (max 420) + 220 | back / cubic | scale 0.86 → 1, y +10 → 0, alpha 0 → 1 |
| sweep (route seal) | route closes | 35 ms per cell + 260 | sine / back | scale 1.08 → 1, self-modulate glow → white, cells in path order |
| sweep (solved) | board solved | 35 ms per cell + 260 | sine / back | same, all cells in reading order |
| slide_swap | next / previous | 280 | cubic, ease-out | board x ±48 px, alpha 0 → 1 |
| celebrate | board solved | ≤ 1100 | cubic, ease-out | 22 pieces, position, rotation, alpha |

Game state updates first; every animation only follows it.

## 8. Reduced motion

With "Reduce motion" on, every call above applies its final state at once: no tweens, no shake, no
sweep glow, and no celebration pieces. Nothing flashes at any setting. The setting is saved to
`user://settings.json` as `{"reduced_motion": bool}`, separate from progress.

## 9. Haptics, accessibility, icon & screenshots

- **Haptics:** light patterns for tap, place, mistakes and solve, each switchable with Vibration; see § Sound and haptics.
- **Accessibility checklist:** 54 px targets; each cell has a row/column accessibility label with
  its fixed/editable state; colour is always paired with a number, outline or sentence; focus ring
  on every control; reduce-motion switch; no timer. Still unverified: VoiceOver/TalkBack and 200 %
  text on real devices.
- **Icon:** teal ground, orange route, cream route (the existing icon, unchanged). Palette chosen to
  match its family of hues.
- **Screenshots:** the board at rest with paper background; a midway board with routes A and B; a
  branch conflict showing the error outline and sentence; and a completed partition.

## 10. QA checklist

1. `test_rules`, `test_levels`, `test_progress`, `test_scene`, `test_motion`, `test_safe_area` all exit 0 with no `ERROR:` output.
2. Reduce motion on: placing a mark leaves no tween on the cell.
3. Reduce motion off: a mark overshoots and settles at scale 1 within 0.6 s.
4. A branch shows the error outline and the warning sentence together.
5. Closing a route sweeps its cells in path order, not reading order.
8. Pen chips are at least 44 px tall and their text at least 16 px; a 7×7 caption fits its 51 px cell.
6. Next / previous slide the board; the level state is correct before the slide ends.
7. Screenshots at 414×896 show no clipped text and no overlap; the reduce-motion switch is reachable
   by scrolling.

## Sound and haptics

- **Voice:** kalimba in C major, original sounds synthesized by `tools/store_catalog/sfx.py` (no samples). Mid-range only (about 250 Hz to 4.5 kHz), soft attack, quiet peaks; the solve is the loudest moment, the tap the quietest.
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

Numberlink Paths gives an adult who enjoys quiet logic a clear route puzzle with one fair answer, no timer and no hidden solution, for adults 40+ (primary band to test: 50–64, unverified).

## Core loop

```
read the board: 4 to 7 squares a side, numbered endpoints mark each pair
        |
        v
decide: which route joins this pair without branching, touching itself or another route?
        |
        v
act: choose a pen chip, tap a square to paint it (same pen again clears it), or Hint, Undo, Restart
        |
        v
feedback: a branching square shows "!" and a red outline and the status line names the branch;
          a route that closes sweeps its cells in path order; a placed mark pops
        |
        v
solve: every pair joined, every square covered  -->  sweep, celebration, badge or streak line
        |
        v
next: Next puzzle (journey), or Today's board (one shared board a day)
```

## Level plan

Sixty authored boards, read from `scripts/level_factory.gd`. The rules never change: one route per pair, every square covered, no branches, no route touching itself, and routes never sharing squares. Each board has exactly one solution (checked by `tests/test_levels.gd` and the generator in `tools/levelgen/numberlink-paths.py`).

| Boards | Size | Pairs | What is new |
| --- | --- | --- | --- |
| 1–2 | 4×4 | 2 | Smallest boards; the only 4×4 boards. |
| 3–5 | 5×5 | 2 | Board size steps up alone; still two pairs. |
| 6–22 | 5×5 | 3 | Pair count steps up alone; 17 boards at this step. |
| 23–31 | 6×6 | 3 | Board size steps up alone. |
| 32–40 | 6×6 | 4 | Pair count steps up alone. |
| 41–50 | 7×7 | 4 | Board size steps up alone. |
| 51–60 | 7×7 | 5 | Pair count steps up alone; the largest and most combined boards. |

- **Introduce → test → combine:** each step changes one thing: size (boards 3, 23, 41) or pair count (6, 32, 51). Size and pair count are never introduced together. The combined case is the last band (7×7 with 5 pairs), which is the hardest. Testing whether a combined step is easier to learn is not done here.
- **Difficulty score:** solver effort, the number of search nodes of the exhaustive route solver (`difficulty()` in `tools/levelgen/numberlink-paths.py`; `tests/test_breathers.gd` counts the same nodes). Every board has one solution, so the count is the whole search tree. A board's score is compared only with boards in the same plan step (same size and pair count).
- **Breathers:** boards 9, 18, 27, 36, 45 and 54 are breathers. Each is the easiest board of its step by score, or the second or third easiest where a step has several breathers. Scores: 9 = 150 (steps 6–22 at 5×5/3 pairs, before 174, 180, 181; after 223), 18 = 168 (before 253–281; after 283), 27 = 2482 (6×6/3 pairs, before 3150–3581; after 4159), 36 = 733 (6×6/4 pairs, before 1250–1510; after 1637), 45 = 24706 (7×7/4 pairs, before 37006–42211; after 46361), 54 = 9551 (7×7/5 pairs, before 11025–13115; after 14332). Board 1 stays the easiest 4×4 board (score 64). The step order is unchanged: boards are only reordered inside their steps, and names travel with their boards. The order is set by `breather_order()` in the generator, so the generator output is the source of truth.
- **Names:** 60 names, all distinct (counted from `scripts/level_factory.gd`), 9 to 15 characters, drawn from path, place and weather words (Two Trails, Quiet Bridge, Winter Hedge).

## Content runway

Estimates only; no solve time has been measured in play. Estimated minutes per board: 4×4 2 min, 5×5 4 min, 6×6 6 min, 7×7 8 min.

| Board size | Boards | Estimated minutes per board (unmeasured) | Subtotal |
| --- | --- | --- | --- |
| 4×4 | 2 | 2 | 4 min |
| 5×5 | 20 | 4 | 80 min |
| 6×6 | 18 | 6 | 108 min |
| 7×7 | 20 | 8 | 160 min |
| **Total** | **60** | | **352 min ≈ 5.9 hours** |

The checklist target (L7) is 10 hours for a player who plays 15 minutes a day, which is 600 minutes. **The runway falls short:** about 248 minutes (4.1 hours) short on these estimates. At 15 minutes a day, the 60 boards last about 23 days. Matching the target at this mix would need about 31 more 7×7 boards at the estimated 8 minutes each. Today's board draws from the same 60, so it adds no new content.

## Hints, daily board and badges

- **Hints** (`scripts/hints.gd`, `scripts/hint_log.gd`): a two-press hint. The first press changes nothing on the board. A wrong pen on a square is pointed out first; otherwise the route end with the fewest open neighbours is highlighted and named, with the number of open squares. The second press on the same board paints that one square through `_set_entry`, so Undo removes it. Hint is disabled once the board is solved. Reveals are counted per board on this device and shown as "Solved with N hints." Journey hints use the board number as their key; daily hints use `Daily.level_key(today)`.
- **Today's board** (`scripts/daily.gd`, `scripts/main.gd` `_toggle_daily`): one board per local date, `Daily.index_for(today, 60)`. Pressing it copies the journey state and plays the daily board in that copy, with Previous and Next disabled. The saved journey, its position and its unlocked boards are never written while the daily board is open (`_save` writes the journey copy). **Back to my boards** returns to the journey board. The label under the button shows `Daily.status_text`, refreshed after each solve. A solve calls `Daily.record_solve` once; the streak forgives one missed day.
- **Badges and next goal** (`scripts/milestones.gd`): each journey solve calls `Milestones.record(board number, 60)`, and a new milestone line is added to the solve message. A line under the heading shows the badges earned and the next goal, joined by "  •  ". Badges come at 10 (First Ten), 25 (Quarter Hundred), 50 (Half Hundred) and at all 60 boards (Every Board). Daily solves do not count toward badges.
- **Solves are recorded once.** A solve counts when it happens. Undo afterwards restores the board but does not remove the solve, its badge count, or the daily streak.
- **Known gap (G4):** Undo after the move that solves a journey board restores the board, but not the unlocked count, so the next board stays unlocked; the badge count also stays. Undo restores the board in every other case. `tests/test_undo_fuzz.gd` keeps at least two squares empty before every move, so its 1,000 moves never complete a board and do not reach this case. Not changed here.

## Events

The game collects no analytics. Measurement uses App Store Connect and Play Console reports. The events below are named by the checklist (E2); the game does not send any of them.

| Event | Where it happens in code |
| --- | --- |
| First launch | `main.gd` `_ready()`: the save file is absent, so `Progress.load_saved()` returns a fresh state. |
| Level start | `main.gd` `_load_level()`, called on launch, Previous, Next, Today's board and Back to my boards. |
| Level solve | `main.gd` `_set_entry()` calls `_on_solved()` on the move that completes the board; the solved branch of `_refresh()` shows the message. |
| Level quit | No hook. The app has no quit handler, and Previous and Next change the board without a separate quit event. |
| Hint | `main.gd` `_hint()`, with the `HintLog.step()` result: nudge, reveal or mistake. |
| Daily play | `main.gd` `_enter_daily()` (start) and the daily branch of `_on_solved()` (solve, `Daily.record_solve`). |
