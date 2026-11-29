# Odd Bloom — visual and motion design (v0.2)

## 1. Positioning and emotional promise

A quiet garden on a late afternoon: one flower in the bed stands out, and noticing it feels
like a small, private pleasure. The game never rushes, never judges, and celebrates a found
flower with a brief petal flourish, then gets out of the way.

- **Three adjectives:** botanical · unhurried · warm.
- **Signature interaction:** tap a flower; the chosen bloom dips and settles, a wrong bloom
  gives a short head-shake while its text cue says "matches the others", and a found bloom
  lifts its tile and releases a few soft petal pieces (skipped under reduced motion).

The palette is taken from the app icon (plum field, cream tiles, gold petals, coral and brick
accents) so that the in-game world and the store icon read as one garden.

## 2. Color tokens

| Token | Hex | Use |
| --- | --- | --- |
| `bg` | `#FBF3E6` | Page background (cream, from icon tiles) |
| `surface` | `#FFFDF8` | Flower tiles and raised panels |
| `surface_alt` | `#F4E6D3` | Secondary buttons, disabled fill, progress band |
| `ink` | `#3A1B2B` | Headings, body text, bloom outlines (deep plum) |
| `ink_muted` | `#6A4D5C` | Explanations, captions, disabled text |
| `accent` | `#8A2F57` | Primary button, eyebrow label, focus ring (plum from icon field) |
| `accent_ink` | `#FFFFFF` | Text on accent |
| `success` | `#2E6B4E` | Found check mark and "found" message (always with text and check) |
| `error` | `#A3332B` | Wrong mark (cross) and error message (always with text and cross) |
| `focus` | `#8A2F57` | 3 px keyboard/gamepad focus ring |
| `petal` | `#EDC46E` | Bloom petals (from icon) — non-semantic drawing color |
| `petal_pale` | `#F7E3B3` | Alternate petal style, sweep glow |
| `center` | `#B4603B` | Bloom centre (brick, from icon) — non-semantic |
| `leaf` | `#5E7D4F` | Stem and leaves (olive) — non-semantic |

**Contrast (WCAG 2.x, computed):**

- `ink` on `surface`: **15.06:1**; `ink` on `bg`: 13.90:1
- `ink_muted` on `surface`: 7.30:1; on `surface_alt`: 6.05:1
- `accent_ink` on `accent`: **8.00:1** (hover `#6E2446` with white: 10.48:1)
- `error` on `surface`: **6.74:1**
- `success` on `surface`: 6.20:1
- `focus` on `bg`: 7.26:1 (non-text ≥ 3:1 satisfied)

State is never color-only: a found bloom shows a check mark and the words "You found it";
a wrong bloom shows a cross and the words "matches the others"; the odd bloom is defined by
structure (petal count, ring, leaves, style, centre mark), never by hue alone.

## 3. Typography scale

System font (no bundled fonts; two-family limit respected).

| Role | Size px | Weight | Use |
| --- | --- | --- | --- |
| Title | 29 | bold | "One flower is different." |
| Heading | 18 | semibold | Pattern name line |
| Body / action | 16 | regular / semibold on buttons | Instructions, status, buttons |
| Caption / progress | 15 | regular | Attempt count, progress line |
| Eyebrow | 12 | semibold, letter-spaced caps | "ODD BLOOM / A SIMPLE GAME OF NOTICING" |
| Cell digit | 14 | semibold | Index on each tile |

## 4. Spacing and layout

- Base unit 6 px; outer margin 18 px sides, 22 px top and bottom; vertical rhythm 12 px.
- Grid gutter 7 px. Tiles: 103 px (3 columns) or 76 px (4 columns) on a 414 pt wide screen.
- Corner radius: tiles 13 px, buttons 14 px.
- Minimum touch target **48 px**; buttons 54 px tall; tiles at least 76 px.
- The column scrolls vertically on compact screens; horizontal scroll is disabled.
- Safe reading width: full width minus margins, no text wider than the column.

## 5. Components

- **Flower tile (`BloomCard`):** white `surface` panel, 2 px `#DDC8C6` border, 13 px radius.
  Normal: as above. Hover: no change (touch-first). Pressed: uses the press motion. Focus:
  3 px `focus` ring, transparent fill. Disabled (tried or solved): fill stays `surface`, the
  tile is not tappable; a wrong tile keeps its cross.
- **Primary button ("Next blooms"):** `accent` fill, `accent_ink` text, 14 px radius, soft
  shadow (`shadow_size` 4, `shadow_color` 20 % plum). Normal `accent`, hover `#6E2446`,
  pressed `#6E2446` with no shadow, focus 3 px `focus` ring, disabled `surface_alt` fill with
  `ink_muted` text.
- **Secondary button:** `surface_alt` fill, `ink` text, same radii and states; hover
  `#EBD6BE`; disabled as primary disabled.
- **Reduce motion control:** a `CheckButton` labelled "Reduce motion", 54 px tall, `ink` text,
  placed with the other controls.
- **Panels:** the progress band and status line sit on `bg` with no border; the status line
  is `ink_muted` at 16 px, and result text is `success` or `error` plus a glyph.
- **Status banner:** single line under the progress count; text carries the meaning.

## 6. States

- **Idle:** tiles `surface`, border `#DDC8C6`, index digit `ink`.
- **Selected (pressed):** tile dips to 92 % scale and returns (press).
- **Related / peer:** not used (no peer highlighting; it would reveal the answer).
- **Conflict (wrong pick):** tile gets a cross in `error`, index digit turns `error`, the
  tile stays disabled, and the status says "That one matches the others. Look again."
- **Completed group:** not applicable (no row or region rule).
- **Solved:** the odd tile gets a `success` ring and check mark; the other tiles sweep once
  with `petal_pale`; status says "Found. Choose Next blooms, or replay this pattern."

## 7. Motion system

Shared timings from `scripts/motion.gd` (the template is not changed).

| Name | Trigger | Duration ms | Easing | Property |
| --- | --- | --- | --- | --- |
| press | tap any tile | 90 | back out | `offset_transform_scale` 0.92 → 1 |
| pop | correct tile placed | 180 | back out | `offset_transform_scale` overshoot → 1 |
| shake | wrong tile | 260 | sine in-out | `offset_transform_position` x, ±7 px damped |
| sweep | solved, all tiles | 35 stagger / 260 | sine out / back out | `offset_transform_scale` 1.08 → 1, `self_modulate` to `petal_pale` → white |
| intro | new pattern or replay | 16 stagger / 220 | back out, cubic | scale 0.86 → 1, y +10 → 0, alpha 0 → 1 |
| slide | next / previous pattern | 280 | cubic out | board `offset_transform_position` ±48 px, alpha 0 → 1 |
| celebrate | solved | ≤ 1100 | cubic out | up to 22 soft petal pieces from the grid centre, freed after |

**Signature moment:** the found flower lifts (pop) and the grid's petals drift out in a single
soft burst (`celebrate`, palette `[accent, success, surface]`), while the other tiles sweep
once in reading order. Total under 1.1 s; no flashing, no looping.

The motion layer is visual only: `Progress.choose()` updates state before any animation
starts, and input is never blocked by a tween.

## 8. Reduced motion

- A visible **"Reduce motion"** switch in the controls area, saved to `user://settings.json`
  as `{"reduced_motion": bool}` and applied on load.
- With it on, every call in `motion.gd` applies its final state at once: no tweens, no
  shake, no intro, no slide, and **no celebrate pieces** (the solved state still shows the
  check mark and text).
- No flashing at any setting; all motion stays below 3 Hz.

## 9. Haptics and accessibility

- **Haptics:** light patterns for tap, place, mistakes and solve, each switchable with Vibration; see § Sound and haptics.
- **Sound:** none shipped.
- **Accessibility checklist:**
  - every tile is a `Button` ≥ 76 px with a `accessibility_name` ("Flower card n of N");
  - focus ring visible on every control; keyboard and gamepad can reach all controls;
  - no timer, no fast gestures, no color-only signals;
  - text remains readable at 414 × 896 with the system text size; the column scrolls;
  - a visible reduce-motion switch (default off, respecting the player's choice).
- **Physical VoiceOver/TalkBack, real-device contrast and adult 40+ testing are still
  required and have not been performed.**

## 10. Icon and screenshot guidance

- **Icon:** keep the plum field, cream tiles, gold petals and one coral-free, structurally
  different bloom. Do not add text to the icon.
- **Screenshots:** (1) first six-tile screen with the title; (2) a marked wrong tile with the
  cross and text; (3) the found tile with the check and status text; (4) the 16-tile screen.
  Capture with `tools/store_catalog/capture.gd` at store sizes; motion is settled before the
  shot is taken.

## 11. QA checklist

1. Each round has exactly one structural outlier (`tests/test_patterns.gd`).
2. Progress saves, resumes and rejects tampered data (`tests/test_progress.gd`).
3. Tap a wrong tile: cross, text cue and shake; tap again is blocked.
4. Found tile: check, text, celebrate, and the sweep; Next unlocks only after finding.
5. Reduce motion on: no tweens or celebrate pieces; the state still updates (`tests/test_motion.gd`).
6. Reduce motion persists across launch via `user://settings.json`.
7. Focus ring visible when tabbing or using a gamepad; no control is smaller than 48 px.
8. Layout checked at 414 × 896 (portrait); the column scrolls and no text is clipped.

## Sound and haptics

- **Voice:** wooden marimba in F♯ major, original sounds synthesized by `tools/store_catalog/sfx.py` (no samples). Mid-range only (about 250 Hz to 4.5 kHz), soft attack, quiet peaks; the solve is the loudest moment, the tap the quietest.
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

Odd Bloom gives you a calm, untimed test of noticing: one flower in a bed differs from the rest, and you find it. It is for adults 40+ (primary band to test: 50–64, unverified; the 40–49 and 65+ bands have no evidence yet).

## Core loop

```
read the board (the heading names the pattern; flowers are numbered 1 to n)
  -> decide which flower differs in petals, rings, leaves, petal shape or centre mark
  -> act: tap one flower (a tapped flower locks), or press Hint
  -> feedback: a wrong flower gets a cross and "matches the others"; the count of taps updates
  -> solve: the odd flower gets a check and "You found it in N taps!", the others sweep once
  -> next: Next blooms (unlocks by solving), Previous, or Try this pattern again
  -> loop; Today's board runs the same loop as a side trip and returns to the journey
```

## Level plan

Source: `scripts/pattern_factory.gd` (60 boards, data in `LEVELS`; counts below come from that data and were checked by a script, not by eye).

Each board has one odd flower that differs from the others in exactly one feature: petal count, rings, leaves, petal shape or centre mark. Board sizes:

| Boards | Flowers | Columns | Notes |
| --- | --- | --- | --- |
| 1–3 | 6 | 3 | Petal count, rings, leaves; the first board differs by 4 vs 5 petals |
| 4–6 | 9 | 3 | Petal shape (4), petal count again (5), centre mark (6) |
| 7–9 | 12 | 4 | Petal shape (7), leaves (8), rings as the breather (9) |
| 10–60 | 16 | 4 | Petal count, rings, leaves, shape and mark, with the odd feature varying |

- **Introduce, test, combine.** Each feature first appears alone: petal count on board 1, rings on board 2, leaves on board 3, petal shape on board 4, centre mark on board 6. From board 13 on, the surrounding flowers carry non-default values for every feature (a base motif), so several features vary at once while only one is odd. No board asks for two odd features.
- **Breathers:** boards 9, 18, 27, 36, 45 and 54 are breathers (one in each window 8–10, 17–19, 26–28, 35–37, 44–46, 53–55). Each is easier than the mean of up to four earlier boards of its size and than the next board of the same size. Boards 1–6 (teaching) never move.
  - **Score** (higher is harder): `count × 1000 + subtle × 10 + variety`. `subtle = 100 − gap × 100 ÷ span`, where `gap` is the odd flower's change and `span` is the range the field can draw (petals 5, leaves 3, rings 1, petal shape 1, centre mark 1). So a 7-vs-8 petal count is subtler than a 1-vs-2 ring. `variety` counts fields where the distractor flowers differ from the default motif. Distractors on one board are identical, so this measures how many features the surrounding flowers carry, not variation among them.
  - **Order rule:** inside each size run, the easiest boards become the breathers and the rest rise by score. Boards 7–9: petal shape (score 12001), leaves (12671), rings (12001, breather). The 16-flower boards: breathers 18, 27, 36, 45, 54 score 16001–16004; the rest rise from 16004 to 16805.
  - **Generator:** `tools/levelgen/odd-bloom.py --reorder` writes this order into `LEVELS`; the default run checks it. `tests/test_breathers.gd` recomputes the score in GDScript and asserts the windows.
  - **Caveat:** no solver-effort measure exists for Odd Bloom; the score is a proxy for how much to scan. A breather is easier by this score, not by measured play.
- **Hardest reads:** a one-step petal count or a binary centre mark or petal shape on 16 flowers. Difficulty per board is a proxy (flower count and gap), not a measurement.
- **Names:** 60 level names, all distinct (checked by `test_levels.gd`), 16 characters at most.
- **Duplicates:** none. A round's key is its multiset of flower patterns plus the odd flower's pattern (`test_level_symmetry.gd`, 60 of 60 distinct). Flowers have no geometry a turn or mirror could change, so the order of cards is the symmetry that applies. Digits are real values (petal and leaf counts), not labels, so they are not relabelled.

## Content runway

- Journey: 60 boards. Estimate (unmeasured): about 1 minute per board, including the look, the tap and any hint, so about 1 hour in total.
- Today's board: one of the same 60 boards, chosen by date (`scripts/daily.gd`, stride 37, so the 60 boards come round in 60 days). It adds no new content.
- Checklist target: 10 hours at 15 minutes a day. The journey falls well short of that (about 1 hour at the estimate). Nothing else in the game adds boards, so this gap is open. Estimates are not measured on players.

## Hints, daily board and badges

- **Hints:** one Hint button. The first press on a board is a nudge, and changes nothing on the board. If a wrong flower is marked, it is pointed out first (once per board). Otherwise the nudge names the feature that differs and the half of the board that holds the odd flower. A second press on the unchanged board reveals the odd flower through the normal tap handler (`_choose`). Hints are free and unlimited; each reveal is counted per board key on this device and noted in the solve message ("Solved with 1 hint."). Logic: `scripts/hints.gd`; counts and nudge pairing: `scripts/hint_log.gd`.
- **Today's board:** the button "Today's board" (54 pt tall, under Previous and Next blooms) plays the board `Daily.index_for(Daily.today(), 60)` in a separate session. Entering it starts a fresh session copy and never changes the journey state, the saved round or the unlocks. While it is on screen the same button reads "Back to my boards" and returns to the journey level; Previous and Next are off. Its hints use the key `Daily.level_key(Daily.today())`. A solve calls `Daily.record_solve(Daily.today())`, refreshes the label and plays the normal solve celebration. The label under the button shows `Daily.status_text`: "A new board is ready today." until it is solved, then "Today's board is solved." (with the streak once it is 2 days or more). Today's board does not count as a journey board.
- **Journey badges:** a journey board solved calls `Milestones.record(str(round), 60)`. The first solve of each board counts once. A new badge (First Ten at 10, Quarter Hundred at 25, Half Hundred at 50, Every Board at 60) is appended to the solve message. The line under the pattern heading shows the badges earned and the next goal, joined by "  •  ", and refreshes on every solve and board change.

## Events

Odd Bloom collects no analytics: no network calls, no identifiers, no tracking. Launch, level and daily counts come from App Store Connect and Play Console reports, not from in-game events. The points where each event happens in code are:

| Event | Where in code |
| --- | --- |
| First launch | `main.gd` `_ready()` when no save file exists (`progress.gd` `load_saved()` returns `fresh()`). |
| Level start | `main.gd` `_load_round()`, for the journey and for today's board (also after Next, Previous and Retry). |
| Level solve | `main.gd` `_choose()` when the answer is accepted, then `_record_solve()`: `Milestones.record` for a journey board, `Daily.record_solve` for today's board. |
| Level quit | No hook. The game saves on each accepted tap, Next, Previous and Retry (`_save()`), so an unfinished board is kept, but leaving the app is not recorded. |
| Hint | `main.gd` `_hint()` through `HintLog.step()`; a reveal adds to the per-board count in `HintLog.add()`. |
| Daily play | `main.gd` `_toggle_daily()` (entry and exit) and `_record_solve()` on a daily solve. |
