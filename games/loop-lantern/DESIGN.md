# Loop Lantern — visual and motion system (v0.3)

> **Telemetry:** Configured native releases send minimal first-party usage statistics (such as app opens, sessions and active days) to count monthly active devices (a proxy for MAU). Collection is on by default with a Settings off switch; builds without telemetry configuration, Web exports and forks send nothing. No user content is sent. See [Game Foundry telemetry policy](../../docs/TELEMETRY.md).

## 1. Positioning, promise, signature

**Positioning:** One line. One complete loop. A short, untimed Slitherlink-style deduction for competent adult players, lit like a lantern in a quiet plum night. It makes no claim to train, treat or improve memory or any cognitive or medical condition.

**Emotional promise:** calm focus, then a single quiet "closed" moment when the loop is complete.

**Three adjectives:** lantern-lit · geometric · gentle.

**Signature interaction:** tap a square, and the square lights up gold and gives a small press; tap a side and the edge draws in lantern orange with a squash-and-settle, like a wick catching. When the loop closes, gold, mint and cream sparks rise once from the board centre and fade.

## 2. Color tokens

Icon-harmonised: the icon is a gold line with lavender dots on a deep plum ground, and the in-game palette uses the same hues and mood.

| Token | Hex | Use |
| --- | --- | --- |
| `bg` | `#2A0039` | Screen ground (matches icon background) |
| `surface` | `#3B1450` | Board fill, toggle row, pressed secondary |
| `surface_alt` | `#4D2366` | Undo's tonal fill (the one tonal button, 1 px ink edge); pressed secondary fills |
| `tonal_hover` | `#5C2F7A` | Undo hover (ink text 8.3 : 1) |
| `ink` | `#F7EFDC` | Headline, body, clue digits, labels |
| `ink_muted` | `#C9B3DE` | Helper text, quiet navigation text, board dots |
| `ink_disabled` | `#9A84B0` | Disabled quiet navigation text (5.44 : 1 on bg, dimmer than the enabled link, still legible) |
| `accent` | `#FDD241` | Selection edge (the gold ring), focus ring (no button is filled with it) |
| `loop` | `#FF8F3F` | Drawn loop only: a 6 px lantern-flame bar with round caps. Its own token and weight, so it never reads as the gold selection |
| `accent_hover` | `#FFE68A` | Reduce-motion toggle text on hover (no control is filled with gold any more) |
| `accent_pressed` | `#E0B530` | Reserved; no control on the current screen uses it |
| `accent_ink` | `#2A0039` | Reserved; text on gold, no gold-filled control on the current screen |
| `success` | `#9BE7B5` | Solved celebration accent (never the only cue; the status text says "One closed loop") |
| `error` | `#FF9A8A` | Rule-conflict cue colour (always with the text message) |
| `focus` | `#FDD241` | 3 px focus ring on every control |
| `guide` | `#8A6FA3` | Unused sides on the board: a faint dotted wick (non-text) |

**WCAG contrast (computed):**

| Pair | Ratio | Requirement |
| --- | --- | --- |
| ink on bg | 15.84 : 1 | ≥ 4.5 pass |
| ink on surface | 13.08 : 1 | ≥ 4.5 pass |
| ink on surface_alt | 10.49 : 1 | ≥ 4.5 pass |
| ink_muted on surface | 7.84 : 1 | ≥ 4.5 pass |
| ink_disabled on bg | 5.44 : 1 | ≥ 3 : 1 pass (disabled navigation) |
| accent_ink on accent | 12.50 : 1 | ≥ 4.5 pass |
| error on surface | 7.31 : 1 | ≥ 4.5 pass |
| success on surface | 10.34 : 1 | ≥ 4.5 pass |
| focus (accent) on bg | 12.50 : 1 | ≥ 3 : 1 non-text pass |
| guide on surface | 3.48 : 1 | ≥ 3 : 1 non-text pass (decorative; the drawn loop is the state) |
| ink_muted outline on bg (side buttons) | 9.49 : 1 | ≥ 3 : 1 non-text pass |
| ink 3 px outline on bg (drawn side) | 15.84 : 1 | ≥ 3 : 1 non-text pass |
| ink clue digit on the selected square `#62427A` | 7.11 : 1 | ≥ 4.5 pass |
| loop on surface (drawn edge) | 6.60 : 1 | ≥ 3 : 1 non-text pass |

**State is never colour-only.** A drawn edge is a thick gold line *and* counted in the status line; a conflict is a red-tinted message *and* a shake; a solve is a line of text *and* the sparks.

## 3. Typography scale

System font (no bundled font). Sizes in px at the 414 × 896 base.

| Role | Size | Weight | Use |
| --- | --- | --- | --- |
| Kicker | 12 | regular, gold | "LOOP LANTERN / FIND THE WAY AROUND" |
| Title | 27 | regular | "One line. One complete loop." |
| Body | 15 | regular | Instructions, status |
| Heading | 16 | regular | "LOOP n OF 100 • name", progress count |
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

- **Board cell (3 × 3):** no border on empty cells; the selected cell gets a 50 % `guide` lilac fill (`#62427A`) and a 3 px gold edge (cursor child). Clue cells show cream digits; blank cells show nothing.
- **Selected square:** the `guide` token at 50 % alpha (`#62427A` over the surface), with the 3 px gold ring as its edge. The gold tint it replaces read as muddy brown on the plum board.
- **Clue marks:** a clue with exactly its count of drawn sides drops to `ink_muted` and gets a 2 px `ink_muted` ring (radius 0.36 of the square); a clue with too many sides keeps `ink` and gets a 3 px `error` bar under the digit. Open, finished and over-full clues therefore differ by shape, not colour only (`scripts/clue_marks.gd`).
- **Lantern glow:** when the loop is complete, the squares inside it (ray parity, `scripts/lantern_fill.gd`) get a `#FDD241` wash at 16 % alpha under the digits.
- **First-loop coach:** on journey board 1 of a fresh install, a gold kicker ("FIRST LOOP · n OF 3") and a cream line sit above the board. Steps advance on real actions: select a square, draw a side, close the loop. Finishing saves `user://coach.json` and the coach never returns. Players who already unlocked board 2 never see it. It is hidden on today's board.
- **Drawn edge:** used = 6 px `loop` (lantern flame) with round caps, heavier than the 3 px gold selection ring. Unused = a dotted wick: 1.6 px `guide` dots every 9 px along the side, so the board reads as a plain grid until a side is drawn. Vertices are 3.5 px `dots` (`#C9B3DE`).
- **Tonal button (Undo, the one tonal control):** normal = `surface_alt` fill with a 1 px `ink` edge and ink text; hover = `tonal_hover`; pressed = `surface_alt`; focus = 3 px gold ring; disabled = the same tonal fill with a 1 px `ink_muted` edge and muted text (the tonal shape stays visible on first view). Nothing on the board screen is filled with gold.
- **Side segments (Top, Right, Bottom, Left): one outline segmented control, not filled.** Each segment: transparent fill at rest, 1 px `ink_muted` edge; the four share one outline and only the outer corners round (14 px). The state is the side of the selected square: a side that is drawn shows a 3 px `ink` edge and bold text (weight and shape, so it reads in grayscale); an undrawn side keeps the thin edge. Hover = `surface`; pressed = `surface_alt`; focus = 3 px gold ring; text ink. Screen readers say "Drawn on this square" or "Not drawn on this square". The segments stay the quiet control, so Undo remains the only tonal fill.
- **Button order:** Undo, Hint, Restart. Restart is always last.
- **Secondary buttons (Hint, Restart):** outline; transparent fill, 2 px `ink` border, ink text, 14 px corners; hover = `surface` fill; pressed = `surface_alt`; disabled = 2 px `ink_muted` border with muted text. Hint is never filled: a help button must not look like the main action.
- **Quiet navigation (Previous, Next loop, Today's board):** one centred text row, no fill, no border, `ink_muted` text (`ink` on hover, pressed and focus), 54 px tall. Disabled = `ink_disabled` text, so it looks unavailable without becoming unreadable. Copy this challenge stays a text-style line of its own.
- **Reduce-motion toggle:** `CheckButton` labelled "Reduce motion", 48 px tall, cream text.
- **Status banner:** the status line under the board. Neutral text by default; conflict text is `error` plus the sentence; solved text is the sentence "One closed loop, every visible clue satisfied."

## 6. States

| State | Board | Text cue |
| --- | --- | --- |
| Idle | Gold cursor on the last selected square | the progress count line ("N line segments"); no status sentence |
| Selected | Cursor on cell; press dip on tap | Progress line gives the segment count only; the row and column are in the board's screen-reader description |
| Related / peer | None (no peer highlighting in this game) | — |
| Conflict | Board shakes once; edge stays as drawn | "A square has more sides than its clue allows." / "The line branches…" |
| Completed group | Finished clue: muted digit with a ring; over-full clue: error bar under the digit | Status line names the conflict |
| Solved | Sparks from centre, loop stays lit, squares inside the loop glow | "One closed loop, every visible clue satisfied." |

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
| glow | Solved on the same board | 400 after a 150 delay | linear | board `glow_alpha` 0 → 1 (fade only, never a flash); instant on a board change or with reduced motion |
| celebrate | Solved (once per solve) | ≤ 1100 | Cubic, out | 22 soft pieces from the board centre, alpha fade at mid-life, freed after |

Signature moment: the solve sparks, which are the only large motion in the game.

## 8. Reduced motion

- A visible "Reduce motion" toggle sits in the controls area; the choice persists in `user://settings.json` as `{"reduced_motion": bool}`. It is read on launch and applied immediately when toggled.
- With reduced motion on, every call applies the final state synchronously: no tweens, no sparks, no shake, no slide, no stagger.
- Nothing in the game flashes. The sparks are not a flash and are omitted entirely in reduced motion.

## 9. Haptics, accessibility, icon and screenshots

- **Haptics:** light patterns for tap, place, mistakes and solve, each switchable with Vibration; see § Sound and haptics.
- **Sound:** a CC0 glass set ships with the game; see § Sound and haptics.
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

Adults 40+ get one calm, untimed Slitherlink-style loop puzzle with one hundred verified boards that works offline with no account; the primary age band to test is 50–64, unverified.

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
solve: the meta line under the heading updates with the next badge goal
        |
        v
Next loop (journey)  or  Back to my boards (today's board)
        ^
        |__ Undo, Restart and Hint can return to any earlier step
```

## Level plan

Read from `scripts/level_factory.gd` (100 boards; square grids 3 × 3 to 7 × 7; clues 0 to 3; the `4` clue is never used). Generated and checked by `tools/levelgen/loop-lantern.py` (`--write` writes boards in planned order). After building, a seeded reorder step moves boards within their size band so no board is a ramp spike (more than 1.25 times the largest of the five boards after it, and more than that plus one); a board that cannot be placed is regenerated at its slot with the same size and ideas. Breathers stay where the window rule needs them.

| Boards | Grid | Count | Notes |
| --- | --- | --- | --- |
| 1–40 | 3 × 3 | 40 | Board 1 is the easiest 3 × 3 board with a single idea (a corner clue) |
| 41–70 | 4 × 4 | 30 | First 4 × 4 at board 41 |
| 71–82 | 5 × 5 | 12 | First 5 × 5 at board 71 |
| 83–94 | 6 × 6 | 12 | First 6 × 6 at board 83 |
| 95–100 | 7 × 7 | 6 | First 7 × 7 at board 95 |

Ideas are tags computed from the board's size and visible clues (`ideas_in` in `scripts/level_plan.gd`, `tags_of` in the generator). Board 1 has one idea, which is the core one. Each board after it adds at most one new idea, and a new idea appears every 12 boards or sooner.

**Idea schedule (board → new idea):**

| Board | Idea | Meaning |
| --- | --- | --- |
| 1 | corner | a clue in a corner square (core) |
| 2 | zero | a clue of 0 |
| 10 | three | a clue of 3 |
| 16 | three_zero | a 3 and a 0 side by side |
| 22 | sparse | 40% or fewer squares show a clue |
| 28 | three_pair | two 3s side by side |
| 34 | very_sparse | 30% or fewer squares show a clue |
| 40 | corner2 | a 2 in a corner |
| 41 | size4 | the 4 × 4 board |
| 48 | zero_pair | two 0s side by side |
| 56 | corner3 | a 3 in a corner |
| 64 | corner0 | a 0 in a corner |
| 71 | size5 | the 5 × 5 board |
| 83 | size6 | the 6 × 6 board |
| 95 | size7 | the 7 × 7 board |

- **Ideas one at a time (L5): followed by construction.** Every board's ideas are a subset of the ideas introduced up to it, and each intro board shows its new idea. Introduction, use and combination are not separated by a test; boards after an intro may or may not use it.
- **Gaps (G6):** the largest gap between new ideas is 12 boards (71 → 83 and 83 → 95). The last new idea is at board 95, which is inside the last 12 boards.
- **Ideas are clue features, not required solving techniques.** A full technique solver was not built for this round, so the ideas do not prove that a board needs them. Tests check the schedule, not solving technique.
- **Breathers (L6):** boards **9, 18, 27, 36, 45, 54, 63, 72, 81, 90, 99** (one window each: 8–10, 17–19, …, 98–100). Scores (search nodes): 39, 51, 76, 96, 75, 174, 179, 109, 160, 416, 4051. Each is below the mean of up to four earlier boards in its own band and below the next board. Board 1 (score 28) is the easiest board overall; no later board is lower.
- **Difficulty** is solver effort: the number of nodes of the uniqueness search (`difficulty()` in `tools/levelgen/loop-lantern.py`, the same DFS as `tests/test_breathers.gd`).
- **Deduction trace (G3):** `scripts/deduce.gd` applies six local rules (finished clue, needed clue, full corner, extend a corner, dead corner, no early loop) and, when they stall, a single-step contradiction probe (try a side on and off; keep the side whose other value breaks a rule after propagation). `tests/test_deduction.gd` checks that every decision agrees with the reference on all 100 boards. Fully solved by these rules: **77 of 100** (3 × 3 38/40, 4 × 4 22/30, 5 × 5 10/12, 6 × 6 5/12, 7 × 7 2/6). Board 1 is solved in 24 steps. The other 23 boards still have a unique solution but need deeper reasoning than this trace; the probe is a trial step, not a named human technique.
- **Breathers are a proxy.** Solver effort is not measured play time; confirm with median solve times from real play before relying on the sawtooth.
- **Milestones (P4):** badges at 10, 25, 50 and all 100 boards (see the badges section).
- **Names:** 100 names, all distinct, the longest 14 characters and at most two words (for example "Copper Window", "Great Circuit").
- **Distinct boards:** all 100 clue grids differ under the eight rotations and reflections (`tests/test_level_symmetry.gd`).
- **Dropped from the previous round:** the six original named boards (Warming Up, Copper Window, Paper Trail, Roundabout, Garden Ring, Last Light) and the 54 generated boards of the old list are replaced. Old progress saved by board number maps to different boards now.

## Content runway

Estimates are **unmeasured**, set by grid size for planning only: 3 × 3 about 3 min, 4 × 4 about 5 min, 5 × 5 about 8 min, 6 × 6 about 12 min, 7 × 7 about 18 min.

- 40 × 3 + 30 × 5 + 12 × 8 + 12 × 12 + 6 × 18 = 618 min, about **10.3 hours** of play for the 100 journey boards.
- Target (checklist L7): 10 hours at 15 minutes a day, which is 600 min. The plan meets it within about 20 minutes.
- Replace these estimates with the median solve time from real play before relying on them.

## Content pipeline (L8)

New boards: `python3 tools/levelgen/loop-lantern.py --fresh SEED [--count 20] [--out PATH]`. It uses the generator's own candidate search and the same solver proof of a single loop, skips any board equal to a shipped one (same symmetry key), re-verifies every kept board, and writes nothing under `games/`; `--out PATH` writes JSON to that path only. The last line is `FRESH loop-lantern seed=<SEED> made=<N> verified=<N> shipped_duplicates=0 seconds=<T>`, with exit 0 only when made equals verified equals N. Fresh boards are not placed on the idea schedule, and their names ("Fresh 5x5 001") are placeholders for the content team.

## Hints, daily board and badges

- **Undo and Restart (G4):** Restart puts the cleared drawing on the undo history, so Undo brings it back. Restart on a blank board adds no step. Undoing back to a solved drawing does not record a second solve.
- **Hints (G8):** the Hint button works in two presses on the same board. The first press points at a drawn side the loop does not use, or at the clue with the fewest open sides left to decide, and changes nothing on the board. The second press, on an unchanged board, draws one side through the normal move path, so Undo reverses it. Hints are free and unlimited. `HintLog` counts reveals per key and the solve line says "Solved with N hints." Journey key: the board number. Daily key: `Daily.level_key(Daily.today())`.
- **Today's board (P3):** the "Today's board" button loads `Daily.index_for(Daily.today(), 100)` in a copy of the state. The journey is saved in `journey_state` and is not written while the daily board is open, so the daily board cannot unlock or move journey boards. Previous and Next are disabled there. The same button reads "Back to my boards" and returns to the journey board. A daily solve calls `Daily.record_solve`, and the line under the button shows `Daily.status_text`, for example "Today's board is solved." The streak forgives one missed day.
- **Meta line:** one muted line under the heading: the chapter (journey boards only), then the badges and next goal.
- **Help line:** "A 0 means no sides..." shows on the first journey board only.
- **Badges (P2, P4):** a journey solve calls `Milestones.record(str(level), 100)`; a new badge adds one line to the solve message. A daily solve does not count toward badges. The line under the heading joins `Milestones.badges_text(100)` and `Milestones.next_text(100)` with "  •  ".

## Events

Measured in App Store Connect and Play Console reports. The game collects no game-specific event-funnel analytics and has no event-logging code.

| Event (E2) | Where it happens in code |
| --- | --- |
| First launch | `main.gd` `_ready()` on a fresh install: `Progress.load_saved()` finds no `user://loop_lantern_v1.json` and returns the first-board state |
| Level start | `main.gd` `_load_level()` (journey, next, previous, daily entry) |
| Level solve | `main.gd` `_set_entry()` when `Rules.complete` turns true, which calls `_on_solved()` |
| Level quit | No explicit event. Leaving a board happens in `_next()`, `_previous()` and `_toggle_daily()`; closing the app is not hooked |
| Hint | `main.gd` `_hint()`, nudge and reveal through `HintLog.step()` |
| Daily play | `main.gd` `_enter_daily()` and `_leave_daily()`; the solve is recorded in `_on_solved()` through `Daily.record_solve` |
