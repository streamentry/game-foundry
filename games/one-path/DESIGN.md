# One Path — design spec (v0.2, upgrade pass)

> **Telemetry:** Configured native releases send minimal first-party usage statistics (such as app opens, sessions and active days) to count monthly active devices (a proxy for MAU). Collection is on by default with a Settings off switch; builds without telemetry configuration, Web exports and forks send nothing. No user content is sent. See [Game Foundry telemetry policy](../../docs/TELEMETRY.md).

## 1. Positioning and emotional promise

One Path is a quiet, untimed trail puzzle: trace every line of a dot graph exactly once. The promise is calm certainty. A correct move settles into place, a dead end asks you to step back, and nothing hurries you. No brain-health, memory, or "senior" claims.

Adjectives: **tactile · unhurried · precise**.

Signature interaction: the **dot pop** — a tapped dot springs and settles, and the newly used line thickens into the trail, so every confirmed step is visible in two ways at once.

## 2. Color tokens

Palette drawn from the icon: deep teal ground, warm gold lines, cream dots. Paper and terracotta keep the board warm and readable.

| Token | Hex | Use |
| --- | --- | --- |
| `bg` | `#FBF4EB` | Page backdrop (paper) |
| `surface` | `#F1E9DE` | Play board panel |
| `surface_alt` | `#F0DFD2` | Secondary buttons, disabled fill |
| `ink` | `#22393E` | Titles, dot labels, outlines (deep teal-slate, echoes icon ground) |
| `ink_muted` | `#5A5552` | Instructions, captions, disabled text |
| `accent` | `#A25138` | Primary button (Next puzzle) |
| `accent_ink` | `#FFFFFF` | Text on accent |
| `accent_hover` | `#8A4330` | Primary hover / pressed |
| `success` | `#2A6F68` | Open-trail start rings, completion text (icon teal) |
| `error` | `#9B2C2C` | Dead-end / invalid message text |
| `focus` | `#2A6F68` | 3 px keyboard focus outline |
| `trail` | `#A8711C` | Used line (icon gold, darkened for graphics) |
| `dot_fill` | `#E7B488` | Unvisited dot fill |
| `current` | `#A25138` | Current dot fill |
| `outline` | `#B9B6AD` | Untraced lines between dots |
| `disabled` | `#EAE0D4` | Disabled button surface |
| `glow` | `#F6D98A` | Glow along the traced path |

WCAG 2.x contrast ratios (computed):

- `ink` on `surface`: **10.13:1** (on `bg` 11.17:1) — passes 4.5:1
- `accent_ink` on `accent`: **5.57:1** — passes; on `accent_hover` 7.18:1
- `error` on `surface`: **6.25:1** — passes
- `success` on `surface`: **4.89:1** — passes
- `ink_muted` on `surface`: **6.11:1**; on `surface_alt` 5.67:1 — passes
- `focus` on `bg`: 5.39:1 (non-text 3:1 met)
- `trail` on `surface`: 3.46:1 (non-text 3:1 met; the used line is also thicker, 7 px vs 4 px)

State is never color-only: used lines are thicker and counted in text ("X of Y lines"); the current dot is larger and white-labelled; open-trail starts carry a ring plus instruction text; dead ends and errors are sentences; completion is a sentence.

## 3. Typography scale

System sans fallback, no custom font files (keeps the APK small).

| Role | Size px | Weight | Use |
| --- | --- | --- | --- |
| Kicker | 12 | Bold | "ONE PATH / A QUIET LOGIC CHALLENGE" |
| Title | 29 | Bold | "Connect every line, once." |
| Heading (puzzle name) | 16 | Semibold | "PUZZLE n OF 190 • name" |
| Body | 15–16 | Regular | status, progress, instructions |
| Button | 16 | Semibold | all buttons (min height 54 px) |
| Caption | 13 | Regular | helper notes |
| Cell digit (dot letter) | 19 | Bold | A–H inside dots |

## 4. Spacing and layout

- Base unit 8 px; vertical rhythm 11 px; grid gaps 8 px.
- Outer safe margins 18 px left/right, 20 px top, 26 px bottom.
- Board minimum 338 px tall, full width; dots 40 px visual, 52 px+ hit area.
- Minimum touch target **48 px** (buttons 54 px).
- Layout must hold at 414×896 without horizontal scroll; the column scrolls vertically on small heights.

## 5. Components

- **Board dot (graph node):** 20 px radius outline `ink`, fill `dot_fill`; current dot fill `current`, radius 22 px, white letter. Open-trail start: 24 px ring in `success`.
- **Given/clue cell:** not applicable — One Path has no givens; every dot is equivalent.
- **Button weights (one filled action at most):** the board is the main action until a board is solved.
  - **Dot letter chips (A–H):** hidden by default. A disclosure toggle, "Choose dots by letter" (quiet 1 px `outline` border, 54 px tall, label left-aligned after a drawn chevron: ▸ when closed, ▾ when open; the open state shows the `surface_alt` fill), sits above them and shows or hides the row (choice saved in `user://settings.json` as `dot_letters`). When shown, a 48 px tall pill, `paper` fill, 2 px `ink` border, `ink` label, 4 per grid row (a four-dot board is one row). Hover fill `surface_alt`; focus 3 px `focus` outline.
  - **Tonal (Undo, the one tool with a fill):** `surface` fill, 1 px `ink` border, `ink` label (10.13:1), 54 px. Hover fill `surface_alt`; disabled `disabled` fill with 1 px `outline` border and `ink_muted` text.
  - **Outline (Hint, Restart):** `paper` fill, 2 px `ink` border, `ink` label, no shadow. Hover fill `surface_alt`; disabled 2 px `outline` border with `ink_muted` text. Hint is never filled.
  - **Quiet text (Previous, Next puzzle and Today's board in one row; Copy challenge below it):** no fill, no border, `ink_muted` label (6.5:1 on `bg`), hover fill `surface_alt`. Still 54 px tall.
  - **Primary (Next puzzle, only once the board is solved):** fill `accent`, label `accent_ink`, shadow 4 px / 18 % black, offset y 2. Hover/pressed `accent_hover`, shadow 1 px. Disabled falls back to the quiet style.
  - All buttons: focus 3 px outline `focus`; pressed sinks with a 1 px shadow.
- **Reduce motion toggle:** `CheckButton` labelled "Reduce motion", 16 px `ink`, in the control stack beneath Today's board.
- **Header:** heading "ONE PATH / A QUIET LOGIC CHALLENGE", title, rule paragraph, then the puzzle name ("PUZZLE n OF 190 • name"), the chapter line with its trail strip under it (section 9), and one muted badges line (badges and next goal joined with " • "). The one static help line ("Tap a dot, or choose dots by letter below. A crossing is never a turn unless there is a dot.") shows on the first journey board only.
- **Panel:** `surface` board with 2 px `trail`-free `ink` outline at 30 % alpha, 12 px corners.
- **Status banner:** `ink_muted` line below the progress count; errors (dead end) switch to `error` text with the same sentence, so meaning is in the words.
- **Status line under the board:** the progress count, then the status line. The status line is empty unless there is something to report. On a fresh journey board after the first, the board's own tip (`graph_factory.gd`) shows while the trail is empty; board 1 shows none, because the help line covers it; errors (dead end, clash) switch to `error` text, and the solve sentence shows in `success`. Meaning is in the words.

## 6. States

- **Idle:** dots `dot_fill`, no lines used.
- **Selected (current dot):** fill `current`, radius 22, white label, with an outer 29 px ring in `ink`. The trail's start dot has a 52 px square frame in `ink`, and the progress line names it ("Trail starts at dot A"). These shapes keep the current and start dots readable without colour.
- **Related / peer highlight:** the open-trail start dots carry the `success` ring; the endpoints of a used line are darkened to `ink`.
- **Conflict:** tapping a dot that cannot be reached or reused: the board shakes once; status says why in `error` text.
- **Completed group:** not applicable (no rows or regions); completion is handled by "Solved".
- **Step numbers:** every used line carries its step number (1, 2, 3 …) in a 12 px paper disc with a `trail` rim and a 16 px `ink` digit, drawn above the dots so no number is hidden. `scripts/step_labels.gd` places each disc along its line (t = 0.5 first), sliding along it or stepping up to 14 px sideways to keep discs at least 26 px apart and clear of dot centres. On all 190 reference trails at a 338 px board no two discs overlap (min gap 21.5 px); 5 boards (146, 159, 167, 169, 177) still have a disc within 32 px of a dot centre, where the disc sits over the dot's rim but not its letter (`tests/test_step_labels.gd`).
- **Dead end:** the status names the dot and the count: "Dead end at dot C. 3 lines are still unused, and none leave C. Undo a step." (`Rules.dead_end_text`). A trail that can still move but can no longer be finished is not announced; Hint keeps that job.
- **Solved:** every line is `trail`, the status reads "Complete! Every line used exactly once.", the Next button becomes active, and the celebration plays once.

## 7. Motion system

Shared module timings from `scripts/motion.gd` (unchanged).

| Name | Trigger | Duration ms | Easing | Property |
| --- | --- | --- | --- | --- |
| press | tap any dot letter or board dot | 90 | Back / Out | `offset_transform_scale` 0.92 → 1 |
| pop | a dot is added to the trail (valid) | 180 | Back / Out | `offset_transform_scale` 1.16/0.90 → 1 |
| shake | invalid move on the board | 260 | Sine / InOut | `offset_transform_position` x, damped |
| stagger_in | level load or restart: dot letter buttons in reading order A–H | 16 ms stagger, 220 | Back / Out + Cubic | scale 0.86 → 1, y 10 → 0, alpha |
| slide_swap | Next / Previous puzzle | 280 | Cubic / Out | board x ±48 → 0, alpha |
| sweep | solved: all visible dot buttons | 35 ms stagger, 260 | Sine / Back | scale 1.08 → 1, self_modulate glow |
| celebrate | solved: soft burst from board centre | ≤ 1100 (22 pieces) | Cubic / Out | position, rotation, alpha |

**Signature moment — "the line settles":** when the final line is placed, the trail's lines snap from thin to thick and the last dot pops, then the whole dot set sweeps in reading order while a few warm pieces drift from the board's centre. It is a single pulse, not a loop.

## 8. Reduced motion

- Every motion call becomes instant: final state applied synchronously, no tweens.
- The celebration (burst pieces) is omitted; sweep only resets glow.
- The toggle "Reduce motion" is always visible; default off.
- No flashing anywhere; the only colour change is the static trail and focus outline.
- Setting is saved to `user://settings.json` as `{"reduced_motion": bool}` (the progress file has no settings field, so the progress save format is unchanged).

## 9. Haptics, accessibility, icon and screenshots

- **Haptics:** light patterns for tap, place, mistakes and solve, each switchable with Vibration; see § Sound and haptics.
- **Accessibility checklist:** dots reachable by 54 px letter buttons; screen-reader names on every control; reduce-motion toggle; text sizes ≥ 16 px; contrast ≥ 4.5:1 for text; no timer; Undo and Restart work without precision.
- **Icon:** the existing teal/gold icon is kept. Palette keeps teal and warm gold family in the game.
- **Screenshots:** first trail board, a branch with the current dot visible, the solved state, and the letter-button grid (future device captures).

## 10. QA checklist

1. Motion off: every select, place, restart and level change is instant; `Motion.running()` is 0 after a placement.
2. Motion on: press/pop/shake/stagger/slide play once and end at rest scale 1.0 and position 0.
3. Reduce-motion toggle persists across restarts (`user://settings.json`).
4. Text at 414×896 and at 320 px width: no clipping, no horizontal scroll.
5. Every colour-coded state has a text or shape cue (see §6).
6. Focus outline visible on every button; keyboard A–H works.
7. Solved state shows the completion sentence and unlocks Next exactly as before (rules unchanged).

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

## Promise

One Path gives an adult who likes quiet logic a calm dot-and-line trail to trace, with no timer, no hidden answer and at least one route on every board, for adults 40+ (primary band to test: 50–64, unverified).

## Core loop

```
read the board: 4 to 8 dots and 4 to 13 lines; highlighted end dots mark an open trail
        |
        v
decide: which connected dot keeps every unused line reachable?
        |
        v
act: tap a dot or a letter button (A–H); or Hint (press twice), Undo, Restart
        |
        v
feedback: a valid line thickens and the count updates; an invalid tap shakes the board
          and the status line says why; a dead end is named in words
        |
        v
solve: every line used exactly once  --> sweep, celebration, "Complete!" and any hint count
        |
        v
next: Next puzzle (journey), or Today's board (one shared board a day)
```

## Level plan

190 authored boards, read from `scripts/graph_factory.gd`, which `tools/levelgen/one-path.py --write` regenerates. The rules never change: trace every line exactly once, dots may be revisited, and a crossing with no dot is never a turn. Every board has a reference trail (checked by `tests/test_levels.gd`).

**Ideas** are the tags `scripts/level_plan.gd` `ideas_in()` computes from each board's dots and lines (the generator's `ideas_of()` is the same rule): `closed` and `open` (parity: 0 or 2 dots with an odd number of lines), `dead_end` (a dot with one line), `hub` (a dot with four or more lines, passed twice), `bridge` (a line between two dots of degree 2 or more whose removal disconnects the board), `crossing` (two lines cross with no dot), `dotsK` (K dots or more, K = 5 to 8) and `linesK` (K lines or more, K = 6 to 15).

**Idea schedule** (board → idea it introduces; board 1 is the base idea `closed`, a 4-dot square, the smallest board):

| Board | New idea | Board | New idea |
| --- | --- | --- | --- |
| 2 | open (diamond: start at an odd dot) | 77 | 8 lines |
| 4 | dead end (a 4-dot paw) | 88 | 9 lines |
| 6 | 5 dots | 100 | 10 lines |
| 8 | 6 lines | 111 | 7 dots |
| 19 | crossing | 123 | 11 lines |
| 31 | hub | 134 | 12 lines |
| 42 | 6 dots | 146 | 8 dots |
| 53 | 7 lines | 157 | 13 lines |
| 65 | bridge | 169 | 14 lines |
| | | 179 | 15 lines |

- **Introduce → test → combine:** each new idea is used again on the next two boards that are not breathers (`tests/test_level_plan.gd`). Breathers never introduce an idea. Gaps between introductions are 2, 2, 2, 11, 12, 11, 11, 12, 12, 11, 12, 11, 12, 11, 12, 11, 12 and 10 (at most 12); the last idea lands on board 179, which is at least N − 12.
- **Early variety:** boards 2 to 5 are 4-dot shapes (diamond, paw, square); from board 6 on the boards have 5 dots. Boards 10 to 17 all have degrees 3, 3, 2, 2, 2 with six lines (house or K2,3), because a dead end on 5 dots with six lines forces a hub, and the hub is not introduced until board 31. Across all 190 boards, only 4 boards repeat the topology of the board before (boards 3 and 5 and two others), and 98 distinct topologies appear.
- **Breathers (L6):** boards 9, 18, 27, … 189 (21 boards). Difficulty score = lines + 2 per idea. A breather scores below the mean of the 4 boards before it, and below the board after it (`tests/test_breathers.gd`). Scores: 9:9, 18:9, 27:9, 36:9, 45:14, 54:14, 63:14, 72:18, 81:14, 90:19, 99:19, 108:22, 117:24, 126:27, 135:30, 144:32, 153:32, 162:35, 171:40, 180:41, 189:43. Board 1 (score 6) is among the 3 easiest. Breathers may drop back below a new line count (the test looks past them).
- **Duplicates (L3):** `tests/test_level_symmetry.gd` finds no duplicate under the eight square symmetries (positions and lines). The generator also prefers layouts whose graph shape is not yet used, but the same shape at a different position is allowed.
- **Names:** 190 names, all distinct (`tests/test_levels.gd`): name i is `PREFIXES[i mod 19]` + `SUFFIXES[i mod 10]` (for example Lantern walk, Orchard ring). Tips are reused, which is fine because tips are guidance, not names.

## Content runway

Estimates only; no solve time has been measured in play. Minutes per board come from line count: 6 lines or fewer about 2 minutes; 7–9 lines about 3; 10–12 about 4; 13–15 about 5; 16–18 about 6; 19 or more about 7 (no board has more than 15 lines).

| Boards | Estimated minutes (unmeasured) |
| --- | --- |
| 1–50 | 100 |
| 51–100 | 145 |
| 101–150 | 197 |
| 151–190 | 192 |
| **Total** | **634 min ≈ 10.6 hours** |

The checklist target (L7) is about 600 minutes (10 hours at 15 minutes a day). The runway is about 34 minutes over that target. At 15 minutes a day, the 190 boards last about 42 days. Today's board draws from the same 190, so it adds no new content.

## Content pipeline (L8)

`python3 tools/levelgen/one-path.py --fresh 20261201 --count 20 --out <path outside games/>` makes 20 new puzzles from another seed with the same candidate builder. Each has a valid Euler trail that uses every line once, and none equals a shipped puzzle (same geometry under the eight symmetries of the square). It never writes into `games/`. Result on the current generator: `FRESH one-path seed=20261201 made=20 verified=20 shipped_duplicates=0 seconds=34.9`. Fresh puzzles do not follow the shipped idea schedule or breathers, so those plan-level checks are not run for them; the shipped plan is unchanged (`--write` output is byte-identical).

## Hints, daily board and badges

- **Hints** (`scripts/hints.gd`, `scripts/hint_log.gd`): a two-press hint. The first press names the next step without changing the board: the start hint names a dot to begin from (an end dot for an open trail), and the next-line hint names the next dot that keeps every unused line reachable. A mistake highlights the line to undo. The second press on the same board draws that one line through `_select_node`, so Undo removes it. Hint is disabled once the board is solved. Reveals are counted per board on this device and shown as "Solved with N hints." Journey hints use the board number as their key; daily hints use `Daily.level_key(today)`.
- **Today's board** (`scripts/daily.gd`, `scripts/main.gd` `_toggle_daily`, `_enter_daily`, `_leave_daily`): one board per local date, `Daily.index_for(today, Factory.COUNT)`. Pressing it copies the journey state into `journey_state`, then plays the daily board in `state`. While it is open, `_save` writes only `journey_state`, so the saved journey, its position and its unlocked boards are never written by the daily board. **Back to my boards** restores the copy, including the journey's route. Previous and Next are disabled. The label under the button shows `Daily.status_text`, refreshed by every `_refresh()`. A solve calls `Daily.record_solve` from `_on_solved()`; the streak forgives one missed day.
- **Badges and next goal** (`scripts/milestones.gd`, `_on_solved()`): each journey solve calls `Milestones.record(board number, Factory.COUNT)`, and a new milestone line is added to the solve message. A label under the heading shows the badges earned and the next goal, joined by "  •  ". Badges come at 10 (First Ten), 25 (Quarter Hundred), 50 (Half Hundred) and at all 190 boards (Every Board). Daily solves do not count toward badges.
- **Undo after a solve (G4):** Undo after the move that solves a board restores the route exactly and keeps what the solve earned: the next board stays unlocked, a badge is not awarded twice on re-solving, and a daily solve still counts. The status says so: "Last connection undone. Puzzle N stays unlocked." (last board: "Your solve still counts."; Today's board: "Today's solve still counts."). `tests/test_undo_after_solve.gd` checks boards 1, 2, 5 and 190 and runs a 300-move seeded fuzz that includes solving moves (route restored after every undo, `unlocked` never decreases).
- **Chapter trail strip (P2):** under the chapter line, one mark per board of the current chapter: solved boards are filled `trail` dots with an `ink` rim joined by a gold line, unsolved boards are hollow `ink` rings, and the current board has a 22 px square frame. The chapter line ends with "k of 10 solved"; the strip's accessibility name is "k of 10 solved in <chapter>". `scripts/chapter_progress.gd` only reads `user://milestones.json` and never writes it, so solves made before this update already count. Hidden on Today's board.
- **First-board coach (H1–H3):** on journey board 1 only, a pale panel above the board shows "Tap any dot to begin." → after the first dot "Now tap a dot joined to it by a line." → after the first line "Use every line once. Dots can be revisited, and Undo is free." → hidden on the solve. "Got it" hides it for good. Never shown on Today's board or once board 3 is unlocked. Saved in `user://one_path_coach.json` (missing or invalid → first tip).

## Events

The game collects no game-specific event-funnel analytics. Store reports provide installs and crashes; shared first-party telemetry provides monthly active device counts. The events below are named by the checklist (E2); the game does not send any of them.

| Event | Where it happens in code |
| --- | --- |
| First launch | `main.gd` `_ready()`: the save file is absent, so `Progress.load_saved()` returns a fresh state. |
| Level start | `main.gd` `_load_level()`, called on launch, Previous, Next, Today's board and Back to my boards. |
| Level solve | `main.gd` `_select_node()` calls `_on_solved()` when the move completes the trail; a repeated solve of a journey board records nothing new. |
| Level quit | No hook. The app has no quit handler, and Previous and Next change the board without a separate quit event. |
| Hint | `main.gd` `_hint()`, with the `HintLog.step()` result: nudge, reveal or mistake. |
| Daily play | `main.gd` `_enter_daily()` (start) and the daily branch of `_on_solved()` (solve, `Daily.record_solve`). |
