# One Path — design spec (v0.2, upgrade pass)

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
| Heading (puzzle name) | 16 | Semibold | "PUZZLE n OF 60 • name" |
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
- **Dot letter buttons (A–H):** 54 px, 4 per row, `surface_alt` fill, 12 px radius, `ink` label. Hover `#E1CEBF`; pressed same as hover with 1 px sink shadow; focus 3 px `focus` outline; disabled fill `surface_alt` with `ink_muted` text, no shadow.
- **Primary button (Next puzzle):** fill `accent`, label `accent_ink`, shadow 4 px / 18 % black, offset y 2. Hover/pressed `accent_hover`, shadow 1 px. Focus 3 px outline `focus`. Disabled: `surface_alt` fill, `ink_muted` text, no shadow.
- **Secondary button (Undo, Restart, Previous, Copy challenge):** fill `surface_alt`, label `ink`, same shadow scheme as above with a lighter 3 px shadow.
- **Reduce motion toggle:** `CheckButton` labelled "Reduce motion", 16 px `ink`, in the control stack beneath Next/Previous.
- **Panel:** `surface` board with 2 px `trail`-free `ink` outline at 30 % alpha, 12 px corners.
- **Status banner:** `ink_muted` line below the progress count; errors (dead end) switch to `error` text with the same sentence, so meaning is in the words.

## 6. States

- **Idle:** dots `dot_fill`, no lines used.
- **Selected (current dot):** fill `current`, radius 22, white label, with an outer 29 px ring in `ink`. The trail's start dot has a 52 px square frame in `ink`, and the progress line names it ("Trail starts at dot A"). These shapes keep the current and start dots readable without colour.
- **Related / peer highlight:** the open-trail start dots carry the `success` ring; the endpoints of a used line are darkened to `ink`.
- **Conflict:** tapping a dot that cannot be reached or reused: the board shakes once; status says why in `error` text.
- **Completed group:** not applicable (no rows or regions); completion is handled by "Solved".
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

- **Voice:** wooden marimba in C♯ major, original sounds synthesized by `tools/store_catalog/sfx.py` (no samples). Mid-range only (about 250 Hz to 4.5 kHz), soft attack, quiet peaks; the solve is the loudest moment, the tap the quietest.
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

One Path gives an adult who likes quiet logic a calm dot-and-line trail to trace, with no timer, no hidden answer and at least one route on every board, for adults 40+ (primary band to test: 50–64, unverified).

## Core loop

```
read the board: 4 to 8 dots and 3 to 15 lines; highlighted end dots mark an open trail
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

Sixty authored boards, read from `scripts/graph_factory.gd`. The rules never change: trace every line exactly once, dots may be revisited, and a crossing with no dot is never a turn. Every board has a reference trail (checked by `tests/test_levels.gd`). Counts below come from the authored data.

| Boards | Dots | Lines | Mean lines | Open trail / closed loop | What is new |
| --- | --- | --- | --- | --- | --- |
| 1–10 | 4–8 | 3–10 | 6.5 | 6 / 4 | Teaching band. 1 starts at a highlighted end; 2 loops back to its start; 3 adds a tail after a loop; 4 says dots may be revisited; 5 asks you to choose a bridge; 6 shows a crossing with no dot; 7 has three loops; 8 combines loops and a tail. |
| 11–20 | 4–6 | 5–8 | 6.3 | 7 / 3 | Smaller boards. Seven of the ten are open trails whose start is limited to the two highlighted end dots (for example 13, 14 and 16). |
| 21–30 | 5–7 | 6–11 | 8.3 | 5 / 5 | First 11-line board at 28. |
| 31–40 | 6–7 | 8–10 | 8.8 | 5 / 5 | Longer routes with more loops; no new rule. |
| 41–50 | 7 | 10–13 | 11.2 | 5 / 5 | First 12-line board at 43; first 13-line board at 46. |
| 51–60 | 7–8 | 11–15 | 12.6 | 5 / 5 | Eight dots on boards 53–60; the largest board (15 lines) is 53. |

- **Introduce → test → combine:** boards 1–8 introduce one twist at a time (start at an end, loop, tail, revisits, bridge, crossing, several loops) and then combine them: board 3 joins a loop and a tail, and board 8 joins loops, a tail and revisits. After board 8 the rules stay the same and the only step is size (more dots and lines), so no new twist is introduced on its own.
- **Breathers:** easy boards (6 lines or fewer) are 1, 2, 3, 4, 9, 11, 12, 14, 15, 16 and 22. Board 9 is the clearest step down (5 lines after the 10-line board 8). **After board 22 the order has none:** boards 23–60 have 7 to 15 lines, and from board 24 on the minimum is 8. So from board 23 on there is no easier board every 8–10 levels. Line count is a proxy; difficulty has not been measured.
- **Names:** 60 names, all distinct (checked by `tests/test_levels.gd`), 8 to 17 characters, drawn from everyday places and small objects (First steps, Lantern walk, Harvest ring). Tips repeat across boards (13 distinct tips), which is fine because tips are guidance, not names.
- **Duplicates (L3):** `tests/test_level_symmetry.gd` finds no duplicate board under the eight square symmetries, with dot letters treated as interchangeable labels. All 60 keys are distinct.

## Content runway

Estimates only; no solve time has been measured in play. Minutes per board come from line count: 6 lines or fewer about 2 minutes; 7–9 lines about 3; 10–12 lines about 4; 13–15 lines about 5.

| Boards | Estimated minutes (unmeasured) |
| --- | --- |
| 1–10 | 26 |
| 11–20 | 25 |
| 21–30 | 31 |
| 31–40 | 32 |
| 41–50 | 41 |
| 51–60 | 44 |
| **Total** | **199 min ≈ 3.3 hours** |

The checklist target (L7) is 10 hours for a player who plays 15 minutes a day, which is 600 minutes. **The runway falls short:** about 401 minutes (6.7 hours) short on these estimates. At 15 minutes a day, the 60 boards last about 13 days. Matching the target at this mix would need about 181 boards. Today's board draws from the same 60, so it adds no new content.

## Hints, daily board and badges

- **Hints** (`scripts/hints.gd`, `scripts/hint_log.gd`): a two-press hint. The first press names the next step without changing the board: the start hint names a dot to begin from (an end dot for an open trail), and the next-line hint names the next dot that keeps every unused line reachable. A mistake highlights the line to undo. The second press on the same board draws that one line through `_select_node`, so Undo removes it. Hint is disabled once the board is solved. Reveals are counted per board on this device and shown as "Solved with N hints." Journey hints use the board number as their key; daily hints use `Daily.level_key(today)`.
- **Today's board** (`scripts/daily.gd`, `scripts/main.gd` `_toggle_daily`, `_enter_daily`, `_leave_daily`): one board per local date, `Daily.index_for(today, 60)`. Pressing it copies the journey state into `journey_state`, then plays the daily board in `state`. While it is open, `_save` writes only `journey_state`, so the saved journey, its position and its unlocked boards are never written by the daily board. **Back to my boards** restores the copy, including the journey's route. Previous and Next are disabled. The label under the button shows `Daily.status_text`, refreshed by every `_refresh()`. A solve calls `Daily.record_solve` from `_on_solved()`; the streak forgives one missed day.
- **Badges and next goal** (`scripts/milestones.gd`, `_on_solved()`): each journey solve calls `Milestones.record(board number, 60)`, and a new milestone line is added to the solve message. A label under the heading shows the badges earned and the next goal, joined by "  •  ". Badges come at 10 (First Ten), 25 (Quarter Hundred), 50 (Half Hundred) and at all 60 boards (Every Board). Daily solves do not count toward badges.
- **Known gap (G4):** Undo after the move that solves a journey board restores the route, but not the unlocked count, so the next board stays unlocked. Undo restores the route in every other case. `tests/test_undo_fuzz.gd` never picks a move that completes a board, so its 1,000 moves do not reach this case. Not changed here.

## Events

The game collects no analytics. Measurement uses App Store Connect and Play Console reports. The events below are named by the checklist (E2); the game does not send any of them.

| Event | Where it happens in code |
| --- | --- |
| First launch | `main.gd` `_ready()`: the save file is absent, so `Progress.load_saved()` returns a fresh state. |
| Level start | `main.gd` `_load_level()`, called on launch, Previous, Next, Today's board and Back to my boards. |
| Level solve | `main.gd` `_select_node()` calls `_on_solved()` when the move completes the trail; a repeated solve of a journey board records nothing new. |
| Level quit | No hook. The app has no quit handler, and Previous and Next change the board without a separate quit event. |
| Hint | `main.gd` `_hint()`, with the `HintLog.step()` result: nudge, reveal or mistake. |
| Daily play | `main.gd` `_enter_daily()` (start) and the daily branch of `_on_solved()` (solve, `Daily.record_solve`). |

