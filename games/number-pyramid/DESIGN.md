# Number Pyramid — visual, motion and QA system v0.2

## 1. Positioning and emotional promise

A quiet stone-carving puzzle for adults who like arithmetic they can reason through. You rebuild the four foundation stones from a handful of printed sums, and every stone above them settles into place as the pieces fit. The mood is patient and constructive, never urgent.

**Adjectives:** stonework · calm · constructive.

**Signature interaction:** entering a foundation digit updates the sum stones above it at once, and a solved pyramid lets a wave of light climb from the foundation to the apex, row by row, once the sums check out against every clue.

## 2. Color tokens

Palette sampled from the icon (burnt orange background `#CE7D37`, cream stones `#FCEDCC`, dark brown digits `#451901`). Accent fills are deepened from the icon orange so white text on them passes contrast.

| Token | Hex | Use |
| --- | --- | --- |
| `bg` | `#F7EDDA` | Page background |
| `surface` | `#FCEDCC` | Editable stones, raised panels |
| `surface_alt` | `#EBCFA6` | Printed clue stones, secondary buttons |
| `ink` | `#451901` | Headings, digits, body text |
| `ink_muted` | `#6B4A33` | Kicker, helper and preview text |
| `accent` | `#A65A2A` | Primary button fill, selection border, sweep and particle accents |
| `accent_ink` | `#FFFFFF` | Text on accent |
| `success` | `#2F6B3A` | Completion message (always with the words "All ten sums match") |
| `error` | `#9E3E40` | Reserved for conflict text; not used for text yet |
| `focus` | `#6E3210` | Keyboard focus ring (3 px) |
| `glow` | `#F6D9A8` | Sweep tint (multiplied into `self_modulate`, returns to white) |

**Contrast (WCAG 2.x, computed):**
- `ink` on `surface`: **13.02:1** (also 12.98 on `bg`, 10.06 on `surface_alt`)
- `accent_ink` on `accent`: **5.10:1**
- `error` on `surface`: **5.63:1**
- `success` on `surface`: **5.52:1** (used only on `surface`, not on `surface_alt`, where it drops to 4.26)
- `ink_muted` on `surface`: 6.83:1
- `accent` on `surface`: 4.40:1, so `accent` is used only for fills and borders, never for small text.

**Color is never the only signal:** the selected stone has a 3 px border and a text heading; completion is announced in words; a clue stone is distinguished by fill and by being a fixed number.

## 3. Typography scale

Godot fallback sans-serif, bold for headings.

| Role | Size px | Weight |
| --- | --- | --- |
| Title (headline) | 27 | bold |
| Heading (puzzle line) | 16 | bold |
| Body / instructions | 16 | bold/regular |
| Button label | 17 | bold |
| Caption / kicker | 16 | bold |
| Helper note | 16 | regular |
| Stone digits (pyramid) | 19 | bold |

## 4. Spacing and layout

- Base unit: 4 px. Page margins 16 px sides, 22 px top, 24 px bottom, inside a scroll container so small screens scroll instead of clipping.
- Column gap 12 px; keypad gaps 7 px; action row gap 8 px; stone grid gap 3-4 px.
- Minimum touch target 48 px. Keypad and action buttons 54 px; the Reduce motion toggle is 48 px tall.
- Reference viewport 414×896 (iPhone). Content above the keypad fits without scrolling on that size.

## 5. Components

- **Board stone (editable):** 69×65 px, `surface` fill, 1 px `#CDB18F` border, 12 px radius, 4 px soft shadow. Selected: 3 px `accent` border.
- **Clue stone (fixed):** `surface_alt` fill, a 2 px `ink` outline (the shape cue, so a clue is not told apart by colour alone), disabled, same geometry, no hover.
- **Derived stone (upper, computed):** `surface` fill, disabled, shows `?` until its inputs are known.
- **Keypad digit buttons (primary):** `accent` fill, `accent_ink` text. States: normal = accent; hover = accent lightened 8%; pressed = accent darkened 7% with a 1 px shadow; focus = 3 px `focus` ring; disabled = accent fill at 60% opacity is not used; disabled buttons keep full contrast and are skipped by focus.
- **Secondary buttons (Undo, Erase, Restart, Previous, Copy challenge):** `surface_alt` fill, `ink` text, same state rules.
- **Panels:** `surface` with 12 px radius and a 4 px shadow at 16% opacity.
- **Status banner:** text line under the board. Neutral `ink`; when solved it switches to `success` and says "All ten sums match every printed clue!".
- **Reduce motion toggle:** CheckButton, 48 px tall, `ink` text, 16 px, labelled "Reduce motion".

## 6. States

| State | Visual |
| --- | --- |
| Idle | Stones at rest, no outline |
| Selected | 3 px `accent` border on the foundation stone, and the line under the board reads "Selected: bottom stone N" |
| Related / peer | Derived stones above that depend on the selected stone are not highlighted; their values update instead |
| Conflict | The rejected stone shakes horizontally (the keypad currently cannot reach a rejected entry, so this is wired but rarely visible) |
| Completed group | Not a separate state; the foundation row is covered by the solved sweep |
| Solved | Sweep wave from foundation to apex, then confetti burst; status text becomes `success` |

## 7. Motion system

Shared timings from `templates/motion.gd`; no constants changed.

| Name | Trigger | Duration ms | Easing | Property |
| --- | --- | --- | --- | --- |
| Press | Tap or select a foundation stone | 90 | back-out | `offset_transform_scale` 0.92 → 1 |
| Pop | Digit placed, erased or changed | 180 | back-out | `offset_transform_scale` 1.16/0.90 → 1 |
| Shake | Entry rejected (conflict) | 260 | sine in-out | `offset_transform_position` x |
| Intro | Level load or restart | 16 ms stagger, 220 | back-out / cubic-out | scale, position, alpha |
| Slide | Next or Previous level | 280 | cubic-out | board `offset_transform_position` x ±48 and alpha |
| Sweep | Solved (foundation then apex) | 35 ms stagger, 260 | sine/back | scale 1.08, `self_modulate` to `glow` |
| Celebrate | Solved | ≤ 1100 total, 22 pieces | cubic-out | position, rotation, alpha |

**Signature moment:** the solve wave. Foundation stones light first, then the two middle stones, then the two next, then the apex, so the pyramid visibly builds upward.

## 8. Reduced motion

Setting: "Reduce motion" toggle, persisted in `user://settings.json` as `{"reduced_motion": bool}`.

When on, every motion call applies the final state synchronously: no tweens, no intro, no slide, no shake, no sweep, and no confetti. The celebration burst is omitted entirely. No flashing, and the solved state is still conveyed by the `success` text and the completed sums.

## 9. Haptics, accessibility, icon and screenshots

- **Haptics:** light patterns for tap, place, mistakes and solve, each switchable with Vibration; see § Sound and haptics.
- **Sound:** none shipped.
- **Accessibility checklist:** 48 px targets; text 12–27 px with 200% scaling still scrolls rather than clipping; contrast table above; focus ring on every control; accessibility names on stones (`Stone N, value`, clue flagged); reduce-motion toggle visible on the first screen; no timer; no color-only signals.
- **Icon:** keep the existing icon (orange field, cream stones, dark digits). Palette is drawn from it.
- **Screenshots:** initial board, mid-entry, solved state, and the reduced-motion state.

## 10. QA checklist

1. `test_rules`, `test_progress`, `test_scene`, `test_motion` exit 0 with no `SCRIPT ERROR`, `Parse Error` or `ERROR:` lines.
2. Reduced motion on: placing a digit leaves no running tween and the stone at rest.
3. Reduced motion off: a placed stone animates and returns to rest within 0.6 s.
4. Layout at 414×896 shows the board and keypad with no overlap and no clipped text.
5. Every text/background pair in section 2 meets 4.5:1 (checked by the numbers above).
6. Solve the first puzzle with keypad input only; the status changes to the success line and the wave plays.
7. Restart and Undo still update state immediately; animations never gate state.
8. Real phone check (iPhone compact and large, Android) is still required before any release.

## Sound and haptics

- **Voice:** soft piano in F major, original sounds synthesized by `tools/store_catalog/sfx.py` (no samples). Mid-range only (about 250 Hz to 4.5 kHz), soft attack, quiet peaks; the solve is the loudest moment, the tap the quietest.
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

Adults 40+ (primary band to test: 50–64, unverified) get a calm, original sum-pyramid puzzle: rebuild four bottom digits from printed clues, with no timer, no ads and no account.

## Core loop

```
read the printed clues and the sums above them
        |
        v
decide which bottom stone is still open      Hint: 1st press points, 2nd press fills one stone
        |
        v
act: select a bottom stone, tap 1-9 (0 = Erase)     _select(), _enter(), Undo / Restart to step back
        |
        v
feedback: sums above recompute, stone pops, "Bottom n/4" line     _set_entry(), _refresh()
        |
        v
solve: every sum matches every printed clue     Rules.complete(); wave from foundation to apex
        |
        v
next: Next unlocks the following board; today's board is recorded     Progress.update(), _next()
        |
        +--> back to "read the printed clues"
```

## Level plan

All 60 boards share one shape: four editable bottom stones (digits 1–9), six computed sums, and the apex, which is ten stones in four rows. Difficulty is set only by the printed clues. Each board has exactly one base answer (checked by brute force over 9^4 bases).

**Difficulty score (solver effort).** A bottom-up backtracking search tries the four bottom digits in order x0..x3, values 1..9 ascending. A digit is legal when every printed clue whose stone is now fully determined holds; the digit each stone waits for is `DEPTH_OF` in `tools/levelgen/number-pyramid.py`. Every legal placement counts one node; the search runs over the whole tree with no early stop. The score is that node count, computed by `difficulty()` in the generator and by `games/number-pyramid/tests/test_breathers.gd`. Fewer bottom clues mean more nodes, so a breather is a board with fewer nodes, not one blank fewer.

**Order.** The file lists boards in breather order, a fixed permutation set by `tools/levelgen/number-pyramid.py --reorder`. Board 1 is the easiest board. Breathers sit at boards 9, 18, 27, 36, 45 and 54; each is below the mean of the four boards before it and below the board after it. Non-breather boards rise in score order.

The table and bullets below describe the **generation order** (the order the generator built the boards), not the file order. Use the score to find a board's position in the file.

| Levels | Printed clues | Bottom clues | What is new in the range |
| --- | --- | --- | --- |
| 1–4 | 4 | 1 | The rule alone: each sum is the two stones below it. Printed clues on the middle and upper rows. |
| 5–6 | 5 | 1 | The apex clue appears alone: level 5 (36), level 6 (59). |
| 7–14 | 6 | 3 | Three printed bottom digits (the easiest stretch by information). Apex clues combine with it at 8 and 14. |
| 15–22 | 6 | 2 | Six of eight boards carry an apex clue; levels 15, 18 and 20 have three middle-row clues. |
| 23–30 | 5 | 2 | Fewer clues; six of eight boards carry an apex clue. |
| 31–38 | 5 | 1 | One bottom digit printed; the rest comes from the sums. |
| 39–46 | 4 | 2 | Four clues, two bottom digits printed. |
| 47–54 | 4 | 1 | One bottom digit printed. |
| 55–60 | 4 | 0 | Twist: no bottom digit is printed. All four must come from the sums above. |

- **Ramp:** not a smooth ramp. The printed-clue count goes 4 → 5 → 6 → 5 → 4 at levels 1, 5, 7, 23 and 39, so levels 7–22 are the easiest stretch by clue count. The bottom-clue count falls in steps, 3 → 2 → 1 → 0 at levels 7, 15, 31 and 55, which is the cleaner difficulty proxy. A "no level much harder than the next five" check needs measured solver effort, which is not in place.
- **Breathers:** boards 9, 18, 27, 36, 45 and 54 score 4 nodes, against 12 to 172 for the boards around them (the breather positions are checked by `test_breathers.gd`, and the scores are printed when it runs). Breather boards carry no reward or theme change. Board scores have many ties at the low end, so the breather rule is met by position order rather than by a wide score gap.
- **Names:** 60 distinct names, 59 of them two words and one (Foundations) a single word. No repeats, checked by `test_levels.gd`.
- **Duplicates:** none. The mirror-canonical clue sets are all distinct (`test_level_symmetry.gd`). Levels 19 (Lantern Steps) and 49 (Compass Tiers) share a base answer, 3-5-7-3, with different clues, so they are not duplicate boards.

## Content runway

- Boards: 60.
- Estimate (unmeasured): about 3 minutes per board for a first solve.
- Runway: 60 × 3 min ≈ 180 min ≈ **3.0 hours**.
- Target: 10 hours at 15 minutes a day (checklist L7), which is 600 minutes, or about 200 boards at 3 minutes each.
- **Falls short** by about 7 hours (about 140 more verified boards at this estimate). Today's board repeats after 60 days because it draws from the same 60 boards.

## Hints, daily board and badges

- **Hints** (`scripts/hints.gd`, pure logic, and `scripts/hint_log.gd`): a mistake is flagged first (a bottom digit that differs from the answer). Otherwise the hint names the bottom stone with the fewest possible digits, given the digits placed and the printed clues. The first press is a nudge: it pulses the upper stones and names the printed clue to look at, and it changes nothing. A second press on the same board fills that one stone through the normal, undoable move path. Hints are free and unlimited. Reveals are counted per board and shown on the solve message ("Solved with 1 hint."). The Hint button is disabled once the board is solved.
- **Hint key:** the journey board number, or `Daily.level_key(today)` while today's board is open.
- **Today's board** (`scripts/daily.gd`): the same board for everyone on a local date, `Daily.index_for(today, 60)`. The button sits under the Previous/Next row (54 pt tall). Pressing it copies the state, keeps the journey in `journey_state` and never writes it while the daily board is open, and disables Previous/Next. Pressing the same button again ("Back to my boards") returns to the journey board. A daily solve calls `Daily.record_solve(today)`. The streak forgives one missed day. The label under the button reads `Daily.status_text(today)`. A daily solve does not unlock journey boards and does not count toward badges.
- **Badges** (`scripts/milestones.gd`): each distinct journey board solved calls `Milestones.record(board number, 60)`, which returns the badge line appended to the solve message. Badges at 10 (First Ten), 25 (Quarter Hundred) and 50 (Half Hundred), and "Every Board" at 60. The line under the heading shows `Milestones.badges_text(60)` and `Milestones.next_text(60)`, joined by "  •  ".
- **Known gap:** an in-progress daily board is not written to disk, so it is lost if the app is closed before the solve. Only the daily solve (streak) is saved.

## Events

Planned events for E2. None is emitted yet; the game has no analytics SDK and no network calls.

| Event | Where it happens in code |
| --- | --- |
| First launch | `main.gd` `_ready()`, when `Progress.load_saved()` finds no save file and returns `fresh()` (`scripts/progress.gd`). |
| Level start | `main.gd` `_load_level()`, the one place a board is loaded (journey start, today's board, Next, Previous). |
| Level solve | `main.gd` `_set_entry()`, where `Rules.complete()` turns true (`_on_solved()`). |
| Level quit | No hook. `main.gd` saves after every move (`_save()`), so leaving never loses progress, but no quit event is sent. |
| Hint | `main.gd` `_hint()`, on each `HintLog.step()` result: "nudge", "reveal", "mistake" or "none". |
| Daily play | `main.gd` `_enter_daily()`, when today's board starts. |

The game collects no analytics. Measurement uses App Store Connect and Play Console reports (E1).
