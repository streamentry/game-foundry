# Nurikabe Bay — game design spec (upgrade v0.2)

> **Telemetry:** Configured native releases send minimal first-party usage statistics (such as app opens, sessions and active days) to count monthly active devices (a proxy for MAU). Collection is on by default with a Settings off switch; builds without telemetry configuration, Web exports and forks send nothing. No user content is sent. See [Game Foundry telemetry policy](../../docs/TELEMETRY.md).

## 1. Positioning and emotional promise

A quiet sea-and-island deduction puzzle for adults who like reasoning on a small board. Every square is sea or island; islands match their numbers, sea stays connected, no 2×2 all-sea block. The promise: calm, legible progress with no timer, no penalty and no health claim.

**Adjectives:** tidal · quiet · precise.

**Signature interaction:** an island "reaches its number" and its squares lift in a single sweep of light, so the player sees the rule satisfied at the moment it happens.

## 2. Color tokens

| Token | Hex | Use |
|---|---|---|
| bg | `#F7F6EE` | Page background (warm paper) |
| surface | `#FFFFFF` | Unknown (blank) squares |
| surface_alt | `#F1DFB9` | Fixed clue squares, island squares, secondary buttons (sand, from the icon) |
| ink | `#304543` | Body text, numbers, island glyph |
| ink_muted | `#4D5F5D` | Eyebrow, captions, help text, disabled button text |
| accent | `#28617A` | Primary button, focus ring, eyebrow emphasis |
| accent_ink | `#FFFFFF` | Text on accent buttons and sea squares |
| sea | `#315D79` | Sea squares (deep blue, matches the icon field) |
| success | `#2E6B4E` | Solved message |
| error | `#9B2D2D` | Rule-conflict message |
| focus | `#28617A` on paper/sand/white; `#FFFFFF` on sea | 3 px focus ring, always the contrast partner of its tile |
| border | `#BBC8BB` | Hairline outline on unknown squares |
| tonal | `#CFE0E8` | Undo, the one tonal button: pale accent-blue tint (kept off the sand islands), `ink` label |
| tray | `#304543` (ink) | Dark frame around the board, a 6 px edge with a soft shadow |
| glow | rgb(1.15, 1.20, 1.30) | Brief lift on a completed island (multiplier, not a fill) |

**Contrast (WCAG 2.x, computed):**
- ink on surface 10.20:1; ink on bg 9.41:1; ink on surface_alt 7.77:1
- accent_ink on accent 6.82:1; accent_ink on sea 7.06:1
- error on surface 7.48:1; error on bg 6.90:1
- success on surface 6.31:1; success on bg 5.82:1
- ink_muted on bg 6.23:1; ink_muted on surface_alt 5.14:1
- focus on surface 6.82:1; focus on bg 6.29:1

Every ratio is at least 4.5:1. State is never color-only: sea is a dark square with a "≈" glyph, island is sand with "◆", fixed clue is its number, empty is a white hairline square with "·", and every state has a text or accessibility label. In grayscale, sea is the darkest field, island the light sand field with its diamond, and empty is white with its dot.

## 3. Typography scale

System font, all weights regular (no bundled font file). Sizes in px:

| Role | Size | Weight |
|---|---|---|
| Eyebrow | 12 | regular, uppercase, ink_muted |
| Title | 28 | regular |
| Body / heading / status | 16 | regular |
| Caption / help | 13–14 | regular, ink_muted |
| Button label | 16 | regular |
| Cell digit / glyph | 27 | regular |

Text reflows; the screen scrolls vertically rather than shrinking type.

## 4. Spacing and layout

- Base unit 4 px. Side margins 18 px; top 24 px; bottom 22 px.
- Column rhythm 13 px. Board cells sit edge to edge (gap 0) inside the 6 px tray; the board is 360 px wide before the tray. Button gap 8 px.
- Minimum touch target 48 px. Cells 76 × 76 px; buttons 54 px tall; the reduce-motion toggle 48 px tall.
- Designed for 414 × 896 portrait; the board stays centred.

## 5. Components

- **Board cell (unknown):** white fill, 2 px hairline border (border token) on every side, square corners, "·" glyph. Hover: same. Pressed: motion dip. Focus: 3 px focus ring.
- **Clue cell (fixed):** surface_alt fill, number in ink, disabled (not tappable), 2 px hairline border.
- **Sea cell:** sea fill, white "≈" glyph, 2 px hairline border. A bad sea square (conflict) carries a "!" and a 3 px error outline.
- **Island cell:** surface_alt fill, ink "◆", 2 px hairline border. A bad island (conflict) carries a "!" and a 3 px error outline.
- **Board tray:** ink frame, 6 px, 14 px radius, soft shadow. The board is an object on the paper, not a grid of boxes.
- **Primary button (Next bay, only after a solve):** accent fill, white label, 12 px radius, 3 px shadow. Normal / hover (+8% lightness) / pressed (−12%, 1 px shadow) / focus (3 px accent ring) / disabled (faded sand, no shadow).
- **Tonal button (Undo, the one tonal action in the row):** `tonal` fill, 1 px ink border, ink label, 12 px radius, 54 px tall; hover lightens and pressed darkens the fill slightly; disabled: 50 % `tonal` fill with `ink_muted` border and label; focus 3 px accent ring.
- **Secondary button (Hint, Restart):** outline, in the same row as Undo, in the order Undo, Hint, Restart: transparent fill, 2 px ink border, ink label, 12 px radius. Hover and pressed add an 8 % and 16 % ink veil; focus 3 px accent ring; disabled border `ink_muted`.
- **Navigation (Previous, Next before a solve, Today's board in one flow row, 16 px apart, wrapping rather than clipping at +30 % text; Copy this challenge on its own):** quiet text style: no fill or border, `ink_muted` label, 54 px hit area, a faint ink veil on hover and press, focus ring.
- **Layout order:** headline and the one rule paragraph; heading; the chapter line, then the badge line (muted, hidden when empty); the board; the progress line; the feedback line (blank when there is nothing to report); the help line on journey bay 1 only; the action row (Undo, Hint, Restart); the navigation row (Previous, Next, Today's board); the Reduce motion switch; Copy this challenge; the privacy line.
- **Reduce-motion toggle:** CheckButton, "Reduce motion", 48 px tall, in the controls area.
- **Status:** heading line, progress line, feedback line (blank when there is nothing to report; the rules are not restated here). Feedback is ink normally, error when a rule conflicts, success when solved. Conflicts also keep their text, so color is never the only cue.

## 6. States

- **Idle:** unknown cells are white; clues are sand.
- **Selected (just tapped):** press dip, then the new value pops in.
- **Related/peer highlight:** none shipped; no highlighting of unrelated cells.
- **Conflict:** tapped cell shakes; feedback line turns error red and names the rule ("A 2×2 sea square is not allowed.", "Two numbered islands are touching.", "An island has more cells than its number."). The squares of that conflict (`Rules.conflict_cells`: the 2×2 block, the joined island or the oversized island) carry a "!" after their glyph, a 3 px error-red outline and ", breaks a rule" in their accessibility name, so the cue is never colour-only. The mark clears on the next move that removes the conflict.
- **Completed island:** the island's squares sweep with the glow when the island first reaches its number.
- **Solved:** the whole board sweeps and a restrained burst of 22 soft tiles falls from the board (accent, success, white). Feedback line reads "One connected sea, correctly sized islands. The bay is complete." in success green.

## 7. Motion system

Timings use the shared `motion.gd` module without change.

| Name | Trigger | Duration (ms) | Easing | Property |
|---|---|---|---|---|
| press | tap on an editable square | 90 | back-out | offset scale 0.92 → 1 |
| pop | value changes (sea / island / empty) | 180 | back-out | offset scale (1.16, 0.90) → 1 |
| shake | rule conflict on the tapped square | 260 | sine in-out | offset x ±7 px, damped |
| sweep | an island first reaches its number; or solved (whole board) | 35 stagger, 260 | sine / back-out | offset scale 1.08 → 1, self_modulate → glow → white |
| intro | level load and restart | 16 stagger (max 420), 220 | back-out / cubic | offset scale 0.86 → 1, offset y 10 → 0, alpha 0 → 1 |
| slide | next / previous bay | 280 | cubic-out | offset x ±48 px, alpha 0 → 1 |
| celebrate | solved | ≤ 1100 | cubic-out | 22 soft tiles move and fade, freed after |

**Game state never waits for motion.** Every tap updates the board, the rule text and the saved progress immediately; motion only follows.

**Signature moment:** the sweep on an island that reaches its number. It is the only motion tied to a rule, so it teaches the player what counts as correct.

## 8. Reduced motion

- A visible **Reduce motion** toggle is persisted in `user://settings.json` as `{"reduced_motion": bool}`. It is read on launch and applied on change.
- When on, every motion call completes instantly: squares settle at rest, no shake, no sweep, no slide, no intro stagger.
- The solved celebration (falling tiles) is omitted entirely.
- No flashing: the glow is a single brief multiplier, never repeated or strobing.

## 9. Haptics, accessibility, icon and screenshots

- **Haptics:** light patterns for tap, place, mistakes and solve, each switchable with Vibration; see § Sound and haptics.
- **Accessibility checklist:** squares carry row/column/state accessibility names; buttons are 48 px or more; focus ring on every control with contrast partner; reduce-motion toggle; no timer; state never color-only; text reflows.
- **Icon:** deep blue sea field with warm sand islands and a single large numeral, matching the palette above. Do not add copied iconography.
- **Screenshots (planned):** untouched numbered shore; an island reaching its number mid-sweep; a 2×2 conflict message; the solved bay.

## 10. QA checklist

1. Each motion ends exactly at rest (scale ONE, offset zero, alpha 1); `test_motion.gd` checks this for the tapped square.
2. With reduced motion on, no tweens run after a tap and the celebration does not appear.
3. Game state (entries, saved progress, rule text) is correct immediately after each tap, before any motion finishes.
4. Every tile remains readable at 414 × 896 with no clipped text, in both states of the reduce-motion toggle.
5. Focus ring is visible on sea squares (white) and on sand or white squares (accent) when navigating with a keyboard.
6. Physical-phone checks (VoiceOver, device safe areas, 200% text) are **not yet done**; they require real hardware.

## Sound and haptics

- **Voice:** plucked family, CC0 clips from Kenney's sound library (kenney.nl), filtered and levelled by `tools/store_catalog/sfx.py`; exact clips in `assets/sfx/sources.json`. Mid-range only (high-pass 150 Hz, low-pass 6 kHz), soft attack, quiet peaks; the solve is the loudest moment, the tap the quietest.
- **Events** (fired from `scripts/motion.gd`, so they play even with Reduce motion on):

| Event | Sound | Vibration |
|---|---|---|
| tap | soft rollover tick | 8 ms, light |
| place | light pluck | 14 ms |
| error | soft low cue, never a buzzer | two 22 ms pulses |
| row / region / word complete | gentle rising tone | two short pulses |
| solved | confirmation with a pluck | three pulses, the last strongest |
| next / previous level | quiet sweep | none |

- **Control:** separate **Sound** and **Vibration** switches sit under Reduce motion and are saved on the device (`user://feedback.json`). Both default on. The game is fully playable muted; on iOS the ring/silent switch is respected. Every sound and vibration is raised by a touch (tap, press, board change), so nothing plays on launch (QA checklist S2).

## Promise

Nurikabe Bay gives players 100 solver-checked island puzzles with no timer and no penalty, so adults 40+ who enjoy careful reasoning can solve one calm bay at a time (adults 40+; primary band to test: 50–64, unverified).

## Core loop

```
 read the board (numbers fixed, rules line)
        |
        v
 decide one square: sea, island, or leave it blank
        |  tap (cycles sea -> island -> blank; Undo steps back)
        v
 feedback: count line, rule message, or a sweep when an island reaches its number
        |
        v
 solved? --no--> read the board again   (Hint: nudge, then reveal one square)
        |
       yes
        v
 "The bay is complete." + hint note + badge line + streak line --> Next bay, or Today's board
```

## Level plan

Source: `scripts/level_factory.gd` (100 fixtures), written by `python3 tools/levelgen/nurikabe-bay.py --write`
(seed 20261129, deterministic). The generator proves each board has exactly one solution, rejects
boards equal under the 8 rotations and reflections, and runs the idea-plan and breather checks
before writing. Tests re-check every board.

| Bays | Board | Clues per board | Island squares | Solver score |
|---|---|---|---|---|
| 1–27 | 4×4 | 3–3 | 5–6 | 25–126 |
| 28–63 | 5×5 | 4–5 | 9–10 | 33–292 |
| 64–100 | 6×6 | 5–6 | 12–16 | 41–1858 |

- **Ideas, one at a time (QA L5, G6).** An idea is either a solving technique a board *requires*
  (the deduction solver cannot finish the board without it) or a visible feature (board size, a clue
  of 1, many islands, a dense answer, a big clue, an island of four or more squares in a straight line).
  `scripts/level_plan.gd` computes each board's tags from its clues and answer; `tests/test_level_plan.gd`
  checks that board 1 uses only the core, the first new idea comes on bay 2 or 3 (H4), each board adds
  at most one new idea, a new idea arrives every 12 boards, and the last one lands at board 88 or later.
  The schedule is fixed in the generator (`FORCED`):

| Bay | Idea | Meaning |
|---|---|---|
| 1 | `core` | the basic island rule (finished islands, one open neighbour, exact fit, no 2×2 sea, connected sea) |
| 2 | `ones` | a clue of 1: a one-square island |
| 11 | `reach` | a square no numbered island can reach is sea |
| 23 | `line4` | an island of four or more squares in one straight row or column |
| 28 | `size5` | a 5×5 bay |
| 40 | `many` | five or more numbered islands |
| 52 | `between` | a square touching two different islands is sea |
| 64 | `size6` | a 6×6 bay |
| 76 | `dense` | the answer is at least 42% island |
| 88 | `big` | a clue of 6 or more |

  "Many islands" follows the 5×5 bay because most 5×5 and 6×6 boards have five or more islands.
  Six of the ten arrivals are used again on one of the next two bays (a preference, not a check).
  Why this order: H4 asks for the first new idea on bay 2 or 3, and the 8 earlier ideas could not
  all fit (the last idea must land on bay 88 or later, so the first had to be bay 4 or later). `line4`
  is the ninth idea, so `ones` moves to bay 2 and `reach` to bay 11 (the 4×4 pool has only 14 bays with
  core and `ones` alone, so `reach` cannot wait until bay 14). Board 1 stays the cheapest core-only bay
  (score 30); the three easiest bays must include it, so at most two bays below its score are allowed.
- **Ramp (QA L4).** No bay is a spike: no bay scores more than max(1.25 × next, next + 1), where next is the hardest of the five bays after it. `tests/test_breathers.gd` prints `ramp spikes=0 worst_ratio=1.21` on the regenerated set. The generator anneals the order inside each size band; if a spike remains it brings a harder unused board into the five bays after it.
- **Breathers (QA L6)** at bays 9, 18, 26, 36, 45, 54, 62, 72, 81, 90 and 99 (26 and 62 move one bay
  earlier because 27 and 63 end a size band). Difficulty score = solver effort: the search nodes of
  the full exhaustive solver search (row-major, land before sea, each partial board checked by the
  rules, no early stop), the same count as `difficulty()` in the generator and `tests/test_breathers.gd`.
  Each breather scores below the mean of up to four earlier boards in its band and below the next board:
  - bay 9 Reed Shore: 29 (mean of 4 before: 43.2; next 63)
  - bay 18 Pilot Reach: 54 (mean of 4 before: 60.2; next 57)
  - bay 26 Sunny Shallows: 38 (mean of 4 before: 57.5; next 126)
  - bay 36 Ember Cove: 65 (mean of 4 before: 101.2; next 214)
  - bay 45 Lamp Isle: 72 (mean of 4 before: 136.5; next 94)
  - bay 54 Willow Spit: 56 (mean of 4 before: 93.5; next 88)
  - bay 62 Boathouse Reach: 51 (mean of 4 before: 127.0; next 90)
  - bay 72 Willowmere: 227 (mean of 4 before: 376.0; next 230)
  - bay 81 Cedar Shore: 198 (mean of 4 before: 329.0; next 714)
  - bay 90 Gull Crossing: 41 (mean of 4 before: 900.5; next 351)
  - bay 99 Wren Point: 221 (mean of 4 before: 807.2; next 1082)

  Between breathers the pick rises gently through the band's pool. The score is a solver-effort
  proxy, not playtest data.
- **Names:** 100 distinct names (shores, bays, islands), checked by `tests/test_levels.gd`.
- **Duplicates:** `tests/test_level_symmetry.gd` checks the 100 boards under the 8 rotations and
  reflections. All 100 are distinct.

## Content runway

Estimates, not measurements: 4×4 about 2 min, 5×5 about 5 min, 6×6 about 10 min per bay.

- 27 × 2 min + 36 × 5 min + 37 × 10 min = 604 min, about **10.1 hours** of content, meeting the
  L7 target of 10 hours at 15 min per day.
- Today's board repeats bays from the same 100, so it adds no new content.

## Content pipeline (L8)

`python3 tools/levelgen/nurikabe-bay.py --fresh 20261201 --count 20` makes 20 new bays from a seed the shipped set does not use. Each bay passes the same checks as the shipped bays (the deduction rules decide every square, and the solution is the only one), and any bay equal to a shipped one up to symmetry is rejected. Nothing is written to `games/` (`--out PATH` writes JSON to a path you give). Result line: `FRESH nurikabe-bay seed=20261201 made=20 verified=20 shipped_duplicates=0 seconds=103.1`. The generator exits 0 only when made = verified = count. It uses a small pool (4,000 seeds per size) and does not follow the idea schedule. Names come from the existing name lists, minus the shipped names.

## Hints, daily board and badges

- **Hints** (`scripts/hints.gd`, `scripts/hint_log.gd`): a mistake is named first ("This sea square is part of an island"). Otherwise the first press nudges toward the next forced square (a numbered island with one open square left, a square no island can reach, and so on). A second press on the same board fills in that one square through the normal undoable tap. Hints are free and unlimited. The count of reveals is kept per bay on the device and shown as "Solved with N hints." after the solve, never scored.
- **Today's board** (`scripts/daily.gd`, `scripts/main.gd`): the same bay for everyone on a given date, from `Daily.index_for`. Pressing **Today's board** swaps to that bay on a copy of the journey save; the journey save is never written while it is open. **Back to my boards** returns to the journey bay with its saved position and unlocks unchanged. Hints on today's board use the key `daily-YYYY-MM-DD`. A solve calls `Daily.record_solve` and updates the status line ("Today's board is solved." plus a streak after two days). One missed day keeps the streak; two or more restart it. A daily solve earns no journey badge.
- **Badges** (`scripts/milestones.gd`): each journey bay solved counts once. Badges at 10 (First Ten), 25 (Quarter Hundred), 50 (Half Hundred), 100 (Full Hundred) and all 100 (Every Board). The badge line under the chapter line shows earned badges and the next goal, for example "9 more boards to the First Ten badge."
- **Hint deductions (v0.3).** Rule 7 is *the sea stays connected*: a blank square that, made island, would cut the existing sea in two is sea. With it the named deductions alone finish all 100 bays (`tests/test_deduction_trace.gd`, QA G3), so the "tap Hint again to see one" fallback is now only reached after a player's own marks leave no named deduction.
- **Restart (v0.3)** is one undoable step: it keeps the cleared board on the Undo history and says "Squares cleared. Undo brings them back." A Restart on an untouched board adds no step.
- **Island tally (v0.3):** the progress line reads "N of M squares classified  •  k of n islands finished" (from `Rules.sized_islands`); a finished clue reads "fixed island 3, finished" to a screen reader.
- **First-bay coach (v0.3, `scripts/coach.gd`):** on journey bay 1 only, a one-row sand panel above the board shows three tips that advance on real actions (first sea square → first land square the player marks → solve) with a "Got it" button that hides them for good. Saved in `user://nurikabe_coach.json` as `{"step": 1..4}`; players who already unlocked bay 2 never see it; never shown on today's board.
- **Undo** also takes back the unlock of a bay that the undone move solved, so Next never skips an unsolved bay.

## Events

The checklist events, with where each happens in code. No user content is sent anywhere. The game collects no game-specific event-funnel analytics; Store reports provide installs and crashes; shared first-party telemetry provides monthly active device counts.

| Event | Where in code | Notes |
|---|---|---|
| First launch | `scripts/progress.gd` `load_saved()` returns `fresh()` when no save file exists | Inferred from the missing save file; no separate flag. |
| Level start | `scripts/main.gd` `_load_level()` | Runs on launch, Next, Previous, Today's board and Back to my boards. |
| Level solve | `scripts/main.gd` `_set_entry()` through `_record_solve()` | Fires only on the move that first completes the board. |
| Level quit | not instrumented | No quit hook; the last `_save()` is the only record. |
| Hint | `scripts/main.gd` `_hint()` | Covers the nudge and the reveal, keyed by bay or by the daily key. |
| Daily play | `scripts/main.gd` `_start_daily()` | Opening today's board. The solve is `Daily.record_solve`. |
