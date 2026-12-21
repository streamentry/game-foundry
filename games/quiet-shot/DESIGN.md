# Quiet Shot — design system (v0.2, motion and theme pass)

> **Telemetry:** Configured native releases send minimal first-party usage statistics (such as app opens, sessions and active days) to count monthly active devices (a proxy for MAU). Collection is on by default with a Settings off switch; builds without telemetry configuration, Web exports and forks send nothing. No user content is sent. See [Game Foundry telemetry policy](../../docs/TELEMETRY.md).

## 1. Positioning and emotional promise

Quiet Shot is a calm ricochet puzzle. You study one board, commit to a single shot, and watch
it resolve. A miss shows exactly where the ball went, so the next try is a considered
adjustment, not a guess. The promise is steady, earned satisfaction when the last target
clears. It makes no claim about memory, cognition or health.

**Three adjectives:** calm · exact · warm.

**Signature interaction:** one decisive "settle" per shot. The board takes a single soft pop
the moment the ball's path is revealed, and a win releases a small burst of amber and coral
tiles from the board. Nothing else flashes, bounces or repeats.

## 2. Color tokens

The palette is drawn from the app icon: deep navy playfield, cream target and mirror, coral
ball, amber trail. The surrounding UI is warm cream paper so the playfield reads as the
single dark object on the screen.

| Token | Hex | Use |
| --- | --- | --- |
| `bg` | `#F7F2E8` | Page background (cream paper) |
| `surface` | `#FFFDF8` | Raised panels, status surface |
| `surface_alt` | `#E9DFC8` | Secondary button fill, aim track |
| `surface_alt_hover` | `#D8CBAE` | Hover and pressed fill for secondary buttons |
| `ink` | `#1C2A47` | Headings, body text, focus ring (navy) |
| `ink_muted` | `#4F5878` | Supporting copy, captions |
| `accent` | `#F2B45B` | Primary button fill, celebration tile, trail |
| `accent_ink` | `#14213D` | Text on accent and on pressed accent |
| `accent_pressed` | `#D99A3F` | Primary button pressed and hover fill |
| `success` | `#2E7A5A` | Cleared-count text, check mark on mint |
| `error` | `#A8382B` | Error text (reserved; no current error state) |
| `focus` | `#1C2A47` | 3 px focus ring on every control |
| `playfield` | `#2A3B63` | Board background (icon navy) |
| `playfield_grid` | `#3A4D7A` | Grid lines on the playfield |
| `cream` | `#F6EEDC` | Mirror bars, unhit target rings, launch dot highlight |
| `coral` | `#E8674F` | Launch ball |
| `mint` | `#8FD9B6` | Cleared-target fill |
| `accent_text` | `#8A5A14` | Amber text on paper (5.3:1) |
| `playfield_edge` | `#4A5E8C` | Decorative light band on the top and left inner edges of the playfield (not text) |
| `playfield_shade` | `#22335A` | Decorative shade band on the bottom and right inner edges (not text) |
| `playfield_felt` | `#33497A` | Faint dot texture across the playfield (not text) |

**Contrast (WCAG 2.x, computed):**

- `ink` on `surface`: **14.04:1**; `ink` on `bg`: 12.79:1
- `accent_ink` on `accent`: **8.71:1**; `accent_ink` on `accent_pressed`: 6.58:1
- `error` on `surface`: **6.33:1**; `error` on `bg`: 5.76:1
- `success` on `bg`: 4.65:1; `ink_muted` on `bg`: 6.27:1
- `cream` on `playfield`: 9.55:1; `trail` on `playfield`: 6.02:1
- `coral` on `playfield`: 3.41:1 (graphic only, above the 3:1 non-text minimum)

**Color is never the only signal.** A cleared target carries a check mark and the text
"X of Y targets cleared"; an unhit target keeps its cream ring and centre mark. The trail is
drawn as a line, not only as a colour change. Buttons carry text labels, and the primary
action is also the larger, filled control.

## 3. Typography scale

System typeface (no bundled font). Sizes in logical px.

| Role | Size | Weight | Example |
| --- | --- | --- | --- |
| Eyebrow | 12 | bold, caps | "QUIET SHOT / MAKE ONE GOOD DECISION" |
| Title | 29 | bold | "One shot. Clear them all." |
| Outcome / heading | 18 | bold | "3 of 4 targets cleared" |
| Board label | 16 | semibold | "BOARD 2 OF 200 • Clear sky" |
| Meta line | 16 | regular, muted | "Chapter 1 of 20 · Dawn Ridge • 10 more boards to the First Ten badge." (one line, may wrap) |
| Body and buttons | 16 | regular / semibold | "Fire once", "Rotate left" |
| Lede and guidance | 15 | regular | Instruction paragraph |
| Caption | 13 | regular | Keyboard hint |
| Target numeral (none shipped) | 16 | bold | Reserved; targets are drawn, not labelled |

## 4. Spacing and layout

- **Base unit:** 6 px. Standard gaps are 12 px (column) and 9 px (button rows).
- **Safe margins:** 18 px left and right, 22 px top, 24 px bottom.
- **Min touch target:** 48 px; in practice buttons are 54 px tall, "Fire once" is 60 px and Hint is 48 px.
- **Header order:** eyebrow, headline, lede (the mirror sentence only on boards with a mirror), then the board heading and one muted meta line (chapter, badges, next goal), then the board, the aim readout, "Fire once", the aim groups, Hint, status, detail, the shot notebook line, "Adjust & retry", travel and settings.
- **Board:** at least 352 px tall, full content width, square playfield inside with 12 px inset.
- **Layout check:** 414 × 896 (portrait). Column scrolls vertically; no horizontal scroll.

## 5. Components

- **Board (playfield):** square drawn field with no rounded corners (matches the icon's
  framed look); 2 px `playfield_grid` border, with a faint felt dot texture and a light and
  shade band on the inner edges for depth (decorative only). Mirror bars 9 px solid `cream`. Launch point is
  a `coral` ball with an `ink` outline and a small cream highlight.
- **Targets:** `ink` ring 3 px around a `cream` disc (unhit, with an `ink` centre arc) or a
  `mint` disc (cleared, with an `ink` check mark).
- **Aim groups (2 segmented controls):** a small `ink_muted` caption ("Rotate" for 5°, "Nudge" for 1°)
  above a `surface_alt` track with 12 px corners and 3 px inset, holding two 54 px segments labelled
  "Left" and "Right" and split by a 1 px divider (`ink_muted` at 35% alpha). Each segment carries a
  drawn arc (Rotate) or chevron (Nudge) in `ink` on its left. Screen readers hear "Rotate left" and so on.
  Segment hover and pressed fill `surface`; focus 3 px `focus` outline.
- **Hint:** a text-style button, transparent at rest, 48 px tall, `ink` text; hover fill `surface_alt`.
- **Primary button ("Fire once", "Next board" when enabled):** `accent` fill, 12 px corner,
  `accent_ink` text. "Fire once" sits directly under the aim readout, above the aim groups.
  - normal `accent` · hover and pressed `accent_pressed` · focus 3 px `focus` outline ·
    disabled: `surface_alt` fill with `ink_muted` text.
- **Secondary buttons (Adjust & retry, Previous, Copy challenge):** same as the aim buttons.
- **Preference row (Reduce motion):** a `CheckButton` labelled "Reduce motion", 54 px tall,
  `ink` text, below "Copy challenge".
- **Panels:** `surface` fill, 14 px corners, shadow `ink` at 10% alpha, `shadow_size` 6 px,
  offset y 2 px.
- **Status banner:** `surface` panel above the buttons; text "The target is cleared." (one target) or
  "All N targets cleared." (more) in `success` when won, `ink` otherwise.

## 6. States

- **Idle:** the guide line from the launch point in `accent`, with a dot at its tip.
- **Selected direction:** the guide rotates with the chosen angle; the readout "Aim: N° up and to
  the right" updates immediately (up or down and left or right come from the angle, never a sign).
- **Related or peer highlight:** not used (one board, no peers).
- **Conflict:** not used. The rules define no invalid move; a miss is a result, not an error.
- **Completed target:** `mint` fill with a navy check mark and the count text updated.
- **Solved (lit board):** every target cleared, status "The target is cleared." for one target or
  "All N targets cleared.", celebration burst. The detail line says "The ball passed through every
  target." with no bounce, or "The ball bounced off N mirror(s) and passed through every target.".
  The board itself stays lit until the player moves on, with no motion, so Reduce motion players
  see it too: a 3 px `accent` ring 8 px outside each cleared target, an `accent` underlay (85%,
  15 px) beneath every mirror the winning shot touched, and the trail drawn at 6 px. Check marks
  are redrawn above the wider trail so a cleared target is never hidden (`shot_board.gd`).
- **Re-aiming after a miss (ghost):** "Adjust & retry" keeps the last path as a dashed `cream`
  line at 45% with a hollow end dot, under the live guide, so the next aim is a visible
  adjustment. A new board, Today's board or leaving it clears the ghost.
- **Shot notebook:** a 16 px `ink_muted` line under the detail text lists the last three shots on
  this board, for example "Earlier shots: -47° (1 of 3) · -52° (3 of 3)". Not saved; reset with
  the board (`scripts/shot_log.gd`).
- **Unhit after a shot:** `cream` disc with the `ink` centre arc; the count text reflects it.

## 7. Motion system

Shared module timings (`scripts/motion.gd`, unchanged from the template).

| Name | Trigger | Duration ms | Easing | Property |
| --- | --- | --- | --- | --- |
| Press | any button pressed | 90 | Back, ease-out | `offset_transform_scale` 0.92 → 1 |
| Settle (pop) | Fire resolves the shot | 180 | Back, ease-out | `offset_transform_scale` board 1.056 × 0.965 → 1 |
| Intro | level loads; board and aim buttons stagger | 220 each, 16 ms step, cap 420 | Back / cubic, ease-out | scale 0.86 → 1, y +10 → 0, alpha 0 → 1 |
| Slide | Next or Previous board | 280 | Cubic, ease-out | `offset_transform_position` x ±48 → 0, alpha |
| Celebrate | all targets cleared | ≤ 1100 (22 tiles) | Cubic, ease-out | tile position, rotation, alpha |

**Not used:** sweep (no per-target controls to animate; targets are drawn by one control,
and restructuring to create them was out of scope) and shake (no invalid action exists).

**Signature moment:** the board's settle pop on Fire. It is a single, restrained squash
that comes to rest, reading as "the ball landed". On a win, the celebration burst is the only
multi-element motion and is drawn in `accent`, `success` and `coral`, with no light flashing.

## 8. Reduced motion

- Setting: **Reduce motion** toggle, saved to `user://settings.json` as
  `{"reduced_motion": true|false}` and applied on launch and on every change.
- With it on, every motion call applies its final state synchronously; no tweens are created.
- The celebration burst is omitted entirely (no pieces are added to the scene).
- Nothing flashes at any setting. Large fills change only at rest.

## 9. Haptics, accessibility, icon and screenshots

- **Haptics:** light patterns for tap, place, mistakes and solve, each switchable with Vibration; see § Sound and haptics.
- **Accessibility checklist:**
  - every action is a labelled button with a 48 px minimum touch target;
  - aim has four large buttons, so precision does not depend on a drag;
  - keyboard: left and right arrows turn, Enter fires, and every button has a focus ring;
  - no timers, no time pressure, no colour-only states;
  - reduced motion toggle visible on screen;
  - the board is a custom drawn visual. Its accessibility description is rebuilt on every
    change from `scripts/board_text.gd` ("3 targets, 1 mirror. Aim -42 degrees. Last shot
    cleared 2 of 3. 1 reflection."), so a screen reader can follow the loop. VoiceOver and
    TalkBack have not been tried on a device; a full non-visual route stays flagged for testing.
- **Icon:** the existing icon (navy field, cream target and mirror, coral ball, amber trail) is
  the reference for every colour here. Keep it unchanged.
- **Screenshots:** capture launch, after taps, and the help state with `capture.gd`.
  Screenshots must show the resting state (intro motion settles in 1.4 s).

## 10. QA checklist

1. Each text-on-background pair listed in section 2 is at least 4.5:1 (re-run the computation
   after any colour change).
2. At 414 × 896 no control or label is clipped, and nothing scrolls horizontally.
3. Tapping any button scales it and returns to rest within 0.1 s.
4. Fire pops the board once and leaves scale exactly 1.0 afterwards.
5. Next and Previous slide the board in from the correct side; game state never waits for it.
6. A win bursts at most 22 tiles and then removes them; no tiles remain after 1.2 s.
7. Reduce motion on: no tweens, no burst, board state is identical to motion on.
8. The reduce-motion choice survives an app restart.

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

Quiet Shot gives you one calm ricochet puzzle at a time: read the board, take one considered shot,
and see exactly where it went. It is for adults 40+; primary band to test: 50–64, unverified.

## Core loop

```
 read board (targets, mirrors, launch dot)
      |
      v
 decide: drag/tap the board, or use Rotate left / right (5°) or Nudge left / right (1°), or Hint
      |
      v
 act: Fire once (one shot; the board settles once)
      |
      v
 feedback: "N of M targets cleared", the amber trail, and the direction readout
      |
      v
 adjust: Adjust & retry, then decide again (Hint can move the aim one step)
      |
      v
 solve: "All M targets cleared.", the celebration burst, the badge line
      |
      v
 next: Next board, or Today's board for the shared daily board
```

## Level plan

There are 200 boards. Each is a unit square with a fixed launch point, 0–4 cream mirror bars and 3 or 4
targets. The boards are generated by `tools/levelgen/quiet-shot.py` (the source of truth) and written
to `scripts/board_factory.gd`. Each board's `angle` is its authored winning aim; `scripts/level_plan.gd`
reads each board's idea tags from its data (mirrors, targets, angle and the 0.05° aim sweep).

**Ideas (L5, G6).** Board 1 is the smallest set: a straight shot at three targets, no mirror. Each
later board adds at most one idea not seen before. Ideas arrive 10 to 12 boards apart (never more than
12), and the last one, bounce4, arrives at board 188 (N − 12).

| Board | Idea introduced | Board | Idea introduced |
| --- | --- | --- | --- |
| 3 | A mirror turns the shot once | 124 | Three bounces on the winning path |
| 13 | A mirror the shot never touches | 134 | A winning window under 3 degrees |
| 23 | Two mirrors on the board | 145 | A shot that crosses its own path |
| 33 | A fourth target to clear | 155 | A short mirror that is easy to miss |
| 43 | Angled mirrors, not only straight ones | 165 | Two mirrors the shot never touches |
| 53 | A flat aim, close to the right edge | 176 | Four mirrors on the board |
| 64 | A long mirror | 188 | Four bounces, up to the reflection limit |
| 74 | Two bounces on the winning path | | |
| 84 | A mirror that reaches the board edge | | |
| 94 | Three mirrors on the board | | |
| 104 | A steep aim, close to straight up | | |
| 114 | Two mirrors that run parallel | | |

Nineteen ideas, about N/10 as the brief asks (one fewer than 20). Ideas that were tried and dropped:
a target within 0.3 of the launch point and a target 0.8 or more away both occur on almost every
direct shot, so they are geometry, not ideas; a window under 2.5 degrees was too rare to generate
within the search budget, so "short mirror" takes its slot. Two mirrors need a decoy or a second
bounce already introduced, which fixes the order above.

**Introduce, test, combine.** Each introduced idea appears on its introducing board and on the next
board (generator check), then is mixed with earlier ideas.

**Breathers (checklist L6).** Boards 9, 18, …, 198 (every ninth board) are easier than the mean of up
to four earlier boards with the same mirror count and easier than the board after them. Board 1 is
among the three easiest. Breathers 18 to 99 are shots with one mirror the shot never touches (the easiest
shots); breather 9 and breathers from 108 on are lower-scoring boards of their own mirror band.

*Difficulty score* (higher is harder): `8.0 / window + reflections + (targets - 3)`, where `window`
is the total width in degrees of winning aims in the 0.05° sweep from −85° to −10°, `reflections`
is the bounce count on the authored path, and `targets` is 3 or 4. The generator accepts a board for
its slot only inside a band that rises gently from about 2.5 to 5.0 over the 200 boards. A board that
introduces a narrow window or a long bounce path may run one point above that band, so the journey gets
harder without jumps.

Breather scores (from `tools/levelgen/quiet-shot.py`): board 9 = 2.10, 18 = 1.27, 27 = 1.14, 36 = 1.28,
45 = 1.12, 54 = 1.12, 63 = 1.12, 72 = 1.12, 81 = 1.10, 90 = 1.12, 99 = 1.12, 108 = 3.28, 117 = 3.50,
126 = 3.39, 135 = 3.74, 144 = 3.72, 153 = 3.88, 162 = 3.65, 171 = 4.22, 180 = 4.03, 189 = 3.98, 198 = 4.25.

**Names.** All 200 names are distinct (case-insensitive), at most 15 characters, and two words each
(for example "Moon Hall", "Keel Line", "Sleeping Pond"). Themed packs (garden, harbor, winter) are not
built, so the journey has no themes yet.

## Content runway

- **Estimate, unmeasured:** about 3 minutes per board (one to four aim presses, then a fire and a
  look at the trail).
- **Runway:** 200 boards × 3 minutes = **600 minutes, about 10 hours**.
- **Target (checklist L7):** 10 hours at 15 minutes a day. At 3 minutes a board that is about 40
  days of play. **Met on the estimate, still unmeasured.**
- The daily board draws from the same 200 boards, so it adds a daily habit but no new content.
- Next step: measure median solve time from real playtests (Q2) before trusting the estimate.

**Content pipeline (L8):** `python3 tools/levelgen/quiet-shot.py --fresh 880011 --count 20 --out <path>` makes 20 new boards from a seed, through the generator's own board builder and the same checks as the shipped boards (single winning run, reflections, targets, idea tags, no shipped board under the symmetry key), and writes nothing under `games/`. Its last line is `FRESH quiet-shot seed=880011 made=20 verified=20 shipped_duplicates=0 seconds=16.0` (exit 0 only when made == verified == N). Fresh boards use only the existing mirror and target rules, add no new text, and are not placed on the idea schedule or the breathers.

## Hints, daily board and badges

- **Hints.** The Hint button is unlimited and free. The first press says which way to turn the aim
  ("Aim a little further left: about 12° from where you are") and moves nothing. The second press
  moves the aim one step toward the authored working angle: 5° while the gap is 5° or more, then
  1°, and the exact angle once it is within one fine step. An aim that already clears every target
  says "Fire once to finish". Reveals are counted per board on the device and shown in the solve
  message ("Solved with 2 hints."); they are never scored. Logic: `scripts/hints.gd`; contract and
  counting: `scripts/hint_log.gd`.
- **Today's board.** The button "Today's board" plays `Daily.index_for(Daily.today(), 200)`, the same
  board for everyone on the same local date. While it is open the button reads "Back to my boards",
  Previous and Next are paused, and the journey copy is kept aside (`journey_state` in
  `scripts/main.gd`) so saving the daily play never overwrites the journey level, aim or unlocked
  boards. A daily solve calls `Daily.record_solve(Daily.today())`; the label under the button shows
  `Daily.status_text(Daily.today())`, for example "Today's board is solved. 3-day streak." The
  streak forgives one missed day (`scripts/daily.gd`). A daily solve does not count toward badges.
  Hints during the daily board use the key `Daily.level_key(Daily.today())`.
- **Badges.** Each journey board solved on the device calls `Milestones.record(str(level), 200)`
  once. Badges are First Ten (10), Quarter Hundred (25), Half Hundred (50) and Every Board (200).
  The badge line and the next-goal line sit under the board heading and refresh on every solve and
  level change; a new badge also appears in the solve message. Logic: `scripts/milestones.gd`.

## Events

no third-party analytics SDK or game-specific event sender is in the game. Quiet Shot collects no game-specific event-funnel analytics; measurement
uses App Store Connect and Play Console reports. The six checklist events are defined here with
where each would occur in code:

| Event | Where in code |
| --- | --- |
| First launch | `_ready()` in `scripts/main.gd`, when `Progress.load_saved()` finds no `user://quiet_shot_v1.json` and returns `Progress.fresh()`. |
| Level start | `_load_level()` in `scripts/main.gd` (journey boards, and today's board through `_enter_daily()`). |
| Level solve | `_fire()` in `scripts/main.gd` when `result["won"]` is true; the journey solve also calls `Milestones.record`. |
| Level quit | Not implemented. There is no quit or background handler. Progress is written by `_save()` on the aim buttons, Fire, Hint and navigation; a drag on the board updates the aim in memory and is saved at the next of those actions. |
| Hint | `_hint()` in `scripts/main.gd`, with `HintLog.step()` returning "nudge" or "reveal". |
| Daily play | `_enter_daily()` in `scripts/main.gd` (start) and `_fire()` → `Daily.record_solve()` (solve). |
