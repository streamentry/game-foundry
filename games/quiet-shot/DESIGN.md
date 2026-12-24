# Quiet Shot — design system (v0.3, lanterns on harbour water)

> **Telemetry:** Configured native releases send minimal first-party usage statistics (such as app opens, sessions and active days) to count monthly active installs (a proxy for MAU). Collection is on by default with a Settings off switch; builds without telemetry configuration, Web exports and forks send nothing. No user content is sent. See [Game Foundry telemetry policy](../../docs/TELEMETRY.md).

## 1. Positioning and emotional promise

Quiet Shot is a calm ricochet puzzle. You study one board, commit to a single shot, and watch
it resolve. A miss shows exactly where the ball went, so the next try is a considered
adjustment, not a guess. The promise is steady, earned satisfaction when the last target
clears. It makes no claim about memory, cognition or health.

**Three adjectives:** calm · exact · warm.

**Signature interaction:** one decisive "settle" per shot. The board takes a single soft pop
the moment the ball's path is revealed, and a win releases a small burst of amber and coral
tiles from the board. Nothing else flashes, bounces or repeats.

## 2. Look and color tokens

**Lanterns on still harbour water.** The ball is a small light, each target is a round paper lantern
that lights when the ball reaches it, and the mirrors are polished brass. The twenty chapters follow one
day and into winter, so the painted water and the header scene follow them: dawn (chapters 1–4), noon
(5–9), dusk (10–12), night (13–16) and winter (17–20). The mapping is in `scripts/harbor_look.gd`.

The art is original, made for this game with Codex's built-in image generation on 2026-12-24 and
fitted by script (sizes, background removal). Prompts and files: [assets/art/SOURCES.md](assets/art/SOURCES.md).

| Token | Hex | Use |
| --- | --- | --- |
| `bg` | `#12182F` | Page, night water |
| `surface_alt` | `#1F2849` | Secondary buttons, aim dial |
| `surface_alt_hover` | `#33406F` | Hover and pressed fill |
| `ink` | `#FFF4DC` | Text, icons, focus ring |
| `ink_muted` | `#C3C9E2` | Supporting text, switched-off switches |
| `accent` | `#FFC163` | Primary button, lit light, trail |
| `accent_pressed` | `#E8A443` | Primary button pressed and lower edge |
| `accent_ink` | `#2A1606` | Text on amber |
| `rim` | `#7C6236` | Thin brass rim on controls (decorative) |
| `brass` | `#E0AC58` | Mirrors, with a `#3B2412` outline and a `#FFF1CC` polish line |

**Contrast (WCAG 2.x, computed):** `ink` on `bg` 16.1:1; `ink_muted` on `bg` 10.7:1; `ink` on `surface_alt` 13.2:1;
`accent_ink` on `accent` 10.7:1. `tests/test_contrast.gd` measures the real scene. No text is drawn on a painting.

**Color is never the only signal.** A lit lantern also carries a check mark, the count is written out,
the trail is a line and a switched-on switch has a tick.

## 3. Typography scale

Lora for the board name, Lato for everything else (both OFL, in `fonts/`). Sizes in logical px.

| Role | Size | Example |
| --- | --- | --- |
| Board name | 29, Lora | "Board 3 · Soft return" |
| Main action | 20, Lato Bold | "Fire once" |
| Outcome | 18 | "3 of 4 lanterns lit" |
| Everything else | 16 | Chapter line, aim, detail, buttons, switches |

## 4. Spacing and layout

- **Base unit:** 6 px. Standard gaps are 12 px (column) and 9 px (button rows).
- **Safe margins:** 16 px left and right, 10 px under the header scene, 24 px bottom.
- **Min touch target:** 48 px; in practice buttons are 54 px tall, "Fire once" is 60 px and Hint is 48 px.
- **Order:** header scene, board name, chapter and next goal, one rules line (boards 1–5 only), board,
  aim dial, main action, Hint, status, detail, shot notebook, travel, Today's board and settings.
- **Board and header scene:** they share the height left after the board name, aim dial and main action, so
  "Fire once" is on the first screen (iPhone, iPhone SE and iPad shapes, normal text). Board 352–560 px;
  scene 9–14% of the height.
- **Layout check:** 414 × 896 (portrait). Column scrolls vertically; no horizontal scroll.

## 5. Components

- **Board:** painted water in rounded corners with a thin brass frame. Edges carry the reeds, stones,
  pier or ice; the middle stays calm so that every piece is easy to see.
- **Lanterns:** cream paper with ribs and a wooden rim; amber with a soft glow and a check mark when lit.
  The drawn rim matches the circle that the rules test, so a shot that looks like a hit is one.
- **Aim dial:** one row with rotate left (5°), nudge left (1°), the angle ("Aim 45°"), nudge right, rotate
  right. Each control is 56 px. Screen readers hear "Rotate left" and so on.
- **Main action:** one amber button at a time under the dial: "Fire once", then "Next board" after a win
  or "Adjust & retry" after a miss. It changes only when the ball has landed. After Today's board it is
  "Back to my boards"; after board 200 it is "Today's board".
- **Hint:** a text-style button, transparent at rest, 48 px tall, `ink` text; hover fill `surface_alt`.
- **Primary button:** `accent` fill, 18 px corners, a 4 px `accent_pressed` lower edge, `accent_ink` text.
- **Secondary buttons (Previous, Next board in the travel row, Today's board, Copy challenge):** `surface_alt` with the brass rim.
- **Preference row (Reduce motion):** a `CheckButton` labelled "Reduce motion", 54 px tall,
  `ink` text, below "Copy challenge".
- **Status:** plain `ink` text under Hint, "The lantern is lit." (one) or "All N lanterns lit." (more).

## 6. States

- **Idle:** seven beads of light show the launch direction, shrinking away from the ball.
- **Selected direction:** the guide rotates with the chosen angle; the readout "Aim: N° up and to
  the right" updates immediately (up or down and left or right come from the angle, never a sign).
- **Related or peer highlight:** not used (one board, no peers).
- **Conflict:** not used. The rules define no invalid move; a miss is a result, not an error.
- **In flight:** the ball crosses the board in 0.75 s and lights each lantern as it reaches it. The result
  is computed and saved at once; the words, counts, burst and next action wait for the ball, and focus moves
  with the main action.
- **Solved (lit board):** check marks above the trail, a soft glow on every mirror the shot touched, and
  the outcome in words. It stays lit, with no motion, until the player moves on.
- **Re-aiming after a miss (ghost):** "Adjust & retry" keeps the last path as a dashed cream
  line at 55% with a hollow end dot, under the live guide, so the next aim is a visible
  adjustment. A new board, Today's board or leaving it clears the ghost.
- **Shot notebook:** a 16 px `ink_muted` line under the detail text lists the last three shots on
  this board, for example "Earlier shots: -47° (1 of 3) · -52° (3 of 3)". Not saved; reset with
  the board (`scripts/shot_log.gd`).
- **Unlit after a shot:** the lantern stays cream; the count text reflects it.

## 7. Motion system

Shared module timings (`scripts/motion.gd`, unchanged from the template).

| Name | Trigger | Duration ms | Easing | Property |
| --- | --- | --- | --- | --- |
| Press | any button pressed | 90 | Back, ease-out | `offset_transform_scale` 0.92 → 1 |
| Settle (pop) | Fire launches the shot | 180 | Back, ease-out | `offset_transform_scale` board 1.056 × 0.965 → 1 |
| Intro | level loads; board and dial buttons stagger | 220 each, 16 ms step, cap 420 | Back / cubic, ease-out | scale 0.86 → 1, y +10 → 0, alpha 0 → 1 |
| Slide | Next or Previous board | 280 | Cubic, ease-out | `offset_transform_position` x ±48 → 0, alpha |
| Flight | Fire | 750 | Sine, ease-out | ball position along the path |
| Celebrate | the ball lands and all lanterns are lit | ≤ 1100 (22 tiles) | Cubic, ease-out | tile position, rotation, alpha |

**Not used:** sweep (no per-target controls to animate; targets are drawn by one control,
and restructuring to create them was out of scope) and shake (no invalid action exists).

**Signature moment:** the board's settle pop on Fire. It is a single, restrained squash
at launch; then the ball crosses the water and the lanterns light one by one. On a win, the celebration burst is the only
multi-element motion and is drawn in `accent`, `success` and `coral`, with no light flashing.

## 8. Reduced motion

- Setting: **Reduce motion** toggle, saved to `user://settings.json` as
  `{"reduced_motion": true|false}` and applied on launch and on every change.
- With it on, every motion call applies its final state synchronously; no tweens are created. The shot
  appears complete at once.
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
    change from `scripts/board_text.gd` ("3 lanterns, 1 mirror. Aim -42 degrees. Last shot
    cleared 2 of 3. 1 reflection."), so a screen reader can follow the loop. VoiceOver and
    TalkBack have not been tried on a device; a full non-visual route stays flagged for testing.
- **Icon:** a light bouncing off a brass mirror into a lit lantern on dark water; same art family as the
  game (2026-12-24). The game was never on sale, so no player had the old icon.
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

## Rating request

The system rating request (StoreKit, Google Play) may appear at one moment only: a solved, saved board that nobody has touched for 2.5 seconds. It needs three solves on three different days, comes at most once per release and once in 120 days, and never appears at launch, after a miss or on the way to another board. The counts stay on the device (`scripts/foundry/review_bridge.gd`, `tests/test_review_request.gd`). Children's builds and other stores are not planned.

## Promise

Quiet Shot gives you one calm ricochet puzzle at a time: read the board, take one considered shot,
and see exactly where it went. It is for adults 40+; primary band to test: 50–64, unverified.

## Core loop

```
 read board (lanterns, mirrors, the light)
      |
      v
 decide: drag/tap the board, or use Rotate left / right (5°) or Nudge left / right (1°), or Hint
      |
      v
 act: Fire once (one shot; the board settles once)
      |
      v
 feedback: "N of M lanterns lit", the amber trail, and the direction readout
      |
      v
 adjust: Adjust & retry, then decide again (Hint can move the aim one step)
      |
      v
 solve: "All M lanterns lit.", the celebration burst, the badge line
      |
      v
 next: Next board, or Today's board for the shared daily board
```

## Level plan

There are 200 boards. Each is a unit square with a fixed launch point, 0–4 brass mirrors and 3 or 4
lanterns. The boards are generated by `tools/levelgen/quiet-shot.py` (the source of truth) and written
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

no third-party analytics SDK or game-specific event sender is in the game. Quiet Shot collects no detailed gameplay analytics; measurement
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
