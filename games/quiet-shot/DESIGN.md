# Quiet Shot — design system (v0.2, motion and theme pass)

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
| `surface_alt` | `#E9DFC8` | Secondary button fill |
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
| Board label | 16 | semibold | "BOARD 2 OF 60 • Clear sky" |
| Body and buttons | 16 | regular / semibold | "Fire once", "Turn −5°" |
| Lede and guidance | 15 | regular | Instruction paragraph |
| Caption | 13 | regular | Keyboard hint |
| Target numeral (none shipped) | 16 | bold | Reserved; targets are drawn, not labelled |

## 4. Spacing and layout

- **Base unit:** 6 px. Standard gaps are 12 px (column) and 9 px (button rows).
- **Safe margins:** 18 px left and right, 22 px top, 24 px bottom.
- **Min touch target:** 48 px; in practice buttons are 54 px tall and "Fire once" is 60 px.
- **Board:** at least 352 px tall, full content width, square playfield inside with 12 px inset.
- **Layout check:** 414 × 896 (portrait). Column scrolls vertically; no horizontal scroll.

## 5. Components

- **Board (playfield):** square drawn field with no rounded corners (matches the icon's
  framed look); 2 px `playfield_grid` border. Mirror bars 9 px solid `cream`. Launch point is
  a `coral` ball with an `ink` outline and a small cream highlight.
- **Targets:** `ink` ring 3 px around a `cream` disc (unhit, with an `ink` centre arc) or a
  `mint` disc (cleared, with an `ink` check mark).
- **Aim buttons (4):** `surface_alt` fill, 12 px corner radius, `ink` text, 54 px tall.
  - normal `surface_alt` · hover and pressed `#D8CBAE` · focus 3 px `focus` outline · disabled
    text `ink_muted`.
- **Primary button ("Fire once", "Next board" when enabled):** `accent` fill, 12 px corner,
  `accent_ink` text.
  - normal `accent` · hover and pressed `accent_pressed` · focus 3 px `focus` outline ·
    disabled: `surface_alt` fill with `ink_muted` text.
- **Secondary buttons (Adjust & retry, Previous, Copy challenge):** same as the aim buttons.
- **Preference row (Reduce motion):** a `CheckButton` labelled "Reduce motion", 54 px tall,
  `ink` text, below "Copy challenge".
- **Panels:** `surface` fill, 14 px corners, shadow `ink` at 10% alpha, `shadow_size` 6 px,
  offset y 2 px.
- **Status banner:** `surface` panel above the buttons; text "All N targets cleared!" in
  `success` when won, `ink` otherwise.

## 6. States

- **Idle:** the guide line from the launch point in `accent`, with a dot at its tip.
- **Selected direction:** the guide rotates with the chosen angle; the readout "Direction: N°"
  updates immediately.
- **Related or peer highlight:** not used (one board, no peers).
- **Conflict:** not used. The rules define no invalid move; a miss is a result, not an error.
- **Completed target:** `mint` fill with a navy check mark and the count text updated.
- **Solved:** every target cleared, status "All N targets cleared!", celebration burst.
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
  - the board is a custom drawn visual; a non-visual play route is still incomplete and is
    flagged for user testing.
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

- **Voice:** glass bell in D♯ major, original sounds synthesized by `tools/store_catalog/sfx.py` (no samples). Mid-range only (about 250 Hz to 4.5 kHz), soft attack, quiet peaks; the solve is the loudest moment, the tap the quietest.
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

Quiet Shot gives you one calm ricochet puzzle at a time: read the board, take one considered shot,
and see exactly where it went. It is for adults 40+; primary band to test: 50–64, unverified.

## Core loop

```
 read board (targets, mirrors, launch dot)
      |
      v
 decide: drag/tap the board, or use Turn −5° / +5° / Fine −1° / +1°, or Hint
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
 solve: "All M targets cleared!", the celebration burst, the badge line
      |
      v
 next: Next board, or Today's board for the shared daily board
```

## Level plan

There are 60 boards. Each is a unit square with a fixed launch point, 0–4 blue mirrors and 3 or 4
targets. The table is from the authored data (`scripts/board_factory.gd`); reflections are the
bounces on the authored winning path, and the aim window is the approximate width of the angles
that clear every target (0.05° sweep).

| Boards | Mirrors | Targets | Reflections | Aim window |
| --- | --- | --- | --- | --- |
| 1–2 | 0 | 3 | 0 | 7.8–8.5° |
| 3–4 | 1 | 3 | 1 | 5.7–6.4° |
| 5–8 | 2 | 4 | 1–2 | 4.2–5.2° |
| 9–21 | 1 | 3 | 1 (Wide Sky, 20: 0) | 5.0–7.8° |
| 22–34 | 2 | 3–4 | 1–2 | 3.9–5.8° |
| 35–47 | 3 | 4 | 1–3 | 2.3–5.2° |
| 48–60 | 4 | 4 | 1–4 | 2.1–4.5° |

**Introduce, test, combine.**
- *Aim alone (1–2):* a straight shot with no mirror, to learn the guide, the aim buttons and Fire.
- *One reflection (3–4):* a single mirror and one bounce, alone.
- *Two bounces (5–8):* two mirrors and four targets at once, the first combination.
- *A mirror you can ignore (9–21):* one mirror again, with 3 targets; Wide Sky (20) is the only
  board after the opening whose winning path has no bounce. After the L6 reorder Wide Sky is board 9,
  the first breather.
- *Combined (22–34, 35–47, 48–60):* two, then three, then four mirrors, with 3–4 targets and
  narrower aim windows (from about 8° at the start to about 2° at the end).

**Breathers (checklist L6).** Boards 1–8 (teaching) keep their places. Boards 9–60 are reordered
(no board content changed) so that breathers sit at boards 9, 18, 27, 36, 45 and 54. Each breather
is easier than the average of the up-to-4 same-band boards before it and easier than the board
after it; the test checks each window 8–10, 17–19, 26–28, 35–37, 44–46 and 53–55.

*Difficulty score* (higher is harder): `8.0 / window + reflections + (targets - 3)`, where `window`
is the total width in degrees of winning aims in the 0.05° sweep from −85° to −10°, `reflections`
is the bounce count on the authored path, and `targets` is 3 or 4. Mirror-count bands (9–21, 22–34,
35–47, 48–60) keep their slots, and breathers never cross a band. Within a band, breather slots take
the easiest boards first, and the rest rise in score order.

| Breather | Board | Score | Note |
| --- | --- | --- | --- |
| 9 | Wide Sky (old 20) | 1.03 | no bounce, widest window |
| 18 | Still Water (old 15) | 2.12 | 1 mirror |
| 27 | Open Window (old 23) | 2.39 | 2 mirrors |
| 36 | Narrow Bridge (old 39) | 3.55 | 3 mirrors |
| 45 | Field Mirror (old 40) | 3.58 | 3 mirrors |
| 54 | Last Lantern (old 60) | 3.80 | 4 mirrors |

Board 1 (First light, 1.03) stays among the three easiest. Generator: `tools/levelgen/quiet-shot.py
--reorder` rewrites the template order in `scripts/board_factory.gd`. Re-running it is a no-op.

**Names (checklist L9: partly met).** All 60 names are distinct (case-insensitive), 15 characters
at most, and almost all two words (for example "Morning Glass", "Keel Line", "Sleeping Pond").
Themed packs (garden, harbor, winter) are not built, so the journey has no themes yet.

## Content runway

- **Estimate, unmeasured:** about 3 minutes per board (one to four aim presses, then a fire and a
  look at the trail).
- **Runway:** 60 boards × 3 minutes = **180 minutes, about 3 hours**.
- **Target (checklist L7):** 10 hours at 15 minutes a day. At 3 minutes a board that is about 12
  days of play, not 40. **Falls short by about 7 hours.**
- The daily board draws from the same 60 boards, so it adds a daily habit but no new content.
- Next step: measure median solve time from real playtests (Q2), then add boards.

## Hints, daily board and badges

- **Hints.** The Hint button is unlimited and free. The first press says which way to turn the aim
  ("Aim a little further left: about 12° from where you are") and moves nothing. The second press
  moves the aim one step toward the authored working angle: 5° while the gap is 5° or more, then
  1°, and the exact angle once it is within one fine step. An aim that already clears every target
  says "Fire once to finish". Reveals are counted per board on the device and shown in the solve
  message ("Solved with 2 hints."); they are never scored. Logic: `scripts/hints.gd`; contract and
  counting: `scripts/hint_log.gd`.
- **Today's board.** The button "Today's board" plays `Daily.index_for(Daily.today(), 60)`, the same
  board for everyone on the same local date. While it is open the button reads "Back to my boards",
  Previous and Next are paused, and the journey copy is kept aside (`journey_state` in
  `scripts/main.gd`) so saving the daily play never overwrites the journey level, aim or unlocked
  boards. A daily solve calls `Daily.record_solve(Daily.today())`; the label under the button shows
  `Daily.status_text(Daily.today())`, for example "Today's board is solved. 3-day streak." The
  streak forgives one missed day (`scripts/daily.gd`). A daily solve does not count toward badges.
  Hints during the daily board use the key `Daily.level_key(Daily.today())`.
- **Badges.** Each journey board solved on the device calls `Milestones.record(str(level), 60)`
  once. Badges are First Ten (10), Quarter Hundred (25), Half Hundred (50) and Every Board (60).
  The badge line and the next-goal line sit under the board heading and refresh on every solve and
  level change; a new badge also appears in the solve message. Logic: `scripts/milestones.gd`.

## Events

No analytics SDK or event sender is in the game. Quiet Shot collects no analytics; measurement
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
