# Word Ladder Lane — design system v0.2

## 1. Positioning & emotional promise

A warm, unhurried word puzzle for competent adults: each rung is a small, checkable change, and the ladder grows visibly as you climb. The promise is "one letter at a time, and you can always step back." Nothing here claims to train memory or health.

**Three adjectives:** warm · wooden · legible.

**Signature interaction:** tap a cream word card; the new rung lifts into the ladder with a settle, and the single letter that changed glows gold. Reaching the goal sweeps the whole ladder from the bottom rung to the top.

## 2. Colour tokens

Derived from `icon.png`: brown ground, wooden rails, cream letter tiles, gold for the changed letter.

| Token | Hex | Use |
| --- | --- | --- |
| `bg` | `#66401F` | Full-screen ground (warm brown) |
| `rail` | `#C68B4F` | Ladder rails and frame edge (decorative only) |
| `frame` | `#4E2E15` | Ladder panel fill behind the tiles |
| `surface` | `#FBF3E0` | Cream letter tiles, choice cards, body text on `bg` |
| `surface_alt` | `#F1E3C4` | Empty tiles, captions on `frame`, secondary explanation |
| `ink` | `#3B2212` | Text and letters on `surface` |
| `ink_muted` | `#6E4A2E` | Empty-slot outlines and blank letters on `surface_alt` |
| `accent` | `#EDB94F` | Changed-letter tile (gold), primary button |
| `accent_ink` | `#2E1A0B` | Text on `accent` |
| `success` | `#2F6B2A` | Solved celebration pieces only; the word "Solved!" stays `surface` |
| `error` | `#9E2A1B` | Reserved for invalid-input text; paired with text, never colour alone |
| `focus` | `#FFE08A` ring on `bg`; `ink` ring on cream tiles; `surface` ring on gold and secondary buttons | 3 px keyboard focus ring |
| `secondary` | `#84592F` | Undo, Restart, Previous, Copy challenge |

**Contrast (computed, WCAG 2.x):**
- `ink` on `surface` = 13.35:1
- `ink_muted` on `surface` = 7.08:1
- `accent_ink` on `accent` = 9.18:1 (hover `#F6C864` 10.53:1, pressed `#D9A23E` 7.24:1)
- `error` on `surface` = 6.78:1
- `success` on `surface` = 5.83:1
- `surface` on `bg` = 8.20:1
- `surface` on `secondary` = 5.51:1
- `surface` on `frame` = 11.01:1
- `focus` on `bg` = 7.02:1

State is never colour-only. The changed letter is gold **and** carries a dark 2 px outline plus the caption line "The outlined gold letter is the one that changed." Solved is shown as the word "Solved!" in the status line. Empty slots are shown as `_` glyphs in outlined tiles.

## 3. Typography scale

Godot fallback face, embolden 0.8 (`FontVariation`) for headings and tiles.

| Role | Size px | Weight |
| --- | --- | --- |
| Eyebrow | 14 | bold |
| Title | 28 | bold |
| Heading (challenge line) | 16 | bold |
| Body / guidance | 15 | regular |
| Caption (`GOAL`, `START`, `STEP n`) | 13 | bold |
| Status line | 16 | bold |
| Secondary explanation | 14 | regular |
| Tile letter (ladder) | 34 | bold |
| Choice card word | 26 | bold |
| Button label | 19 | regular |
| Toggle label | 17 | regular |

## 4. Spacing & layout

- Base unit 8 px. Page margins 20 px sides, 24 px top and bottom; column rhythm 13 px.
- Ladder rows 10 px apart; tiles 6 px apart; ladder frame 14 px inner padding; 10 px wooden rails on left and right.
- Choice grid 10 px gaps, two columns at 414 px width.
- Minimum touch target 48 px. Choice cards 64 px tall, buttons 58 px, toggle 48 px.
- Tiles (64 × 68 px) are not tappable; they are visual readouts.
- Layout reference width 414 × 896 (portrait). The screen scrolls vertically; no horizontal scroll.

## 5. Components

- **Ladder tile:** cream `surface`, 12 px radius, 3 px shadow at 25 % black, bold letter 34 px in `ink`. Changed: `accent` fill, `accent_ink` 2 px outline and letter. Empty: `surface_alt`, 2 px `ink_muted` outline, `_` glyph.
- **Ladder row:** caption (56 px wide, 16 px bold) then four tiles. Rows: GOAL, START, STEP 1…n.
- **Ladder frame:** `frame` fill, 16 px radius, `rail` 10 px left and right edges, 6 px shadow.
- **Choice card (tile variant):** `surface` fill, 2 px `#C9B28A` edge, 64 px tall, 26 px bold word. States: normal `surface`, hover `#FBF3E0`→`surface_alt`, pressed `#E8D5AE`, disabled `#D8CBB0`, focus 3 px `ink` ring.
- **Primary button (Next):** `accent` fill, `accent_ink` label; hover `#F6C864`, pressed `#D9A23E`, disabled `#CDB98F`; focus 3 px `surface` ring.
- **Secondary buttons (Undo, Restart, Previous, Copy challenge):** `secondary` fill, `surface` label; hover `#9A6C3C`, pressed `#6E4A24`, disabled `#6F5A44`; focus 3 px `surface` ring. 11–14 px radius, 1 px shadow at rest.
- **Reduce-motion toggle:** `CheckButton` labelled "Reduce motion", 48 px min height, `surface` text.
- **Status banner:** plain text line under the choices (16 px bold). Invalid input shakes the ladder and keeps the existing status text.

## 6. States

- **Idle:** the next goal is shown as the GOAL row; START is cream; empty steps are outlined.
- **Selected / pressed:** the tapped card dips to 92 % scale (press tier) before the rung is placed.
- **Related / peer highlight:** the previous rung's letters are the reference for the gold change; no other highlight.
- **Conflict / invalid:** a tap that is not a legal next word shakes the ladder frame; state is unchanged.
- **Dead end:** "No legal continuation. Undo your last choice." in guidance text.
- **Completed group:** each accepted rung is a completed group. It pops into place on acceptance.
- **Solved:** every tile sweeps bottom to top in gold; the status line reads "Solved!"; celebration pieces burst once from the ladder centre.

## 7. Motion system

| Name | Trigger | Duration ms | Easing | Property |
| --- | --- | --- | --- | --- |
| press | tap a choice card | 90 | Back out | `offset_transform_scale` 0.92 → 1 |
| pop | rung accepted (each tile in the new row) | 180 | Back out | `offset_transform_scale` 1.16/0.90 → 1 (squash-stretch overshoot) |
| shake | invalid tap or failed update | 260 | Sine in-out | `offset_transform_position` x, ±7 px damped |
| intro (stagger) | level load, restart: GOAL, START, steps, cards in reading order | 220, 16 ms stagger | Back/cubic out | scale 0.86 → 1, y +10 → 0, alpha 0 → 1 |
| slide | next / previous level, after the state is applied | 280 | Cubic out | `offset_transform_position` x ±48 px, alpha |
| sweep (solved) | every ladder tile, bottom to top | 35 ms stagger, 260 | Sine out / Back out | scale 1.08 and gold `self_modulate`, then back to rest |
| celebrate (solved) | once, from the ladder centre | ≤ 1100 | Cubic out | 22 soft pieces in `accent`, `success`, `surface`; freed after |

**Signature moment:** the rung pop plus gold changed letter on each accepted word, and the bottom-to-top sweep on solve. The sweep reads as the ladder being climbed, so it uses the same tiers as the rest of the board.

Game state updates before any tween. Nothing flashes; no particle exceeds the celebrate budget.

## 8. Reduced motion

A visible "Reduce motion" toggle sits at the bottom of the screen and persists in `user://settings.json` as `{"reduced_motion": bool}`. When on, every motion call applies the final rest state synchronously: no tweens, no intro stagger, no slide, no shake, no sweep, no celebration pieces. The gold changed-letter colour and the "Solved!" text remain, because they are state, not motion. Nothing flashes at any setting.

## 9. Haptics, accessibility, icon and screenshots

- **Haptics and sound:** both ship, each with its own switch; see § Sound and haptics.
- **Accessibility checklist:** tiles and buttons have accessible names (`accessibility_name`); rows read as "STEP n WORD"; focus rings on every control; 48 px minimum targets; no timers; changed letter identified by colour plus outline plus caption; text at 13 px or larger.
- **Icon:** unchanged (`icon.png`, `icon_bg.png`, `icon_fg.png` are not edited here). The in-game palette is taken from it: brown ground, rails, cream tiles, gold change.
- **Screenshots (to capture on real devices):** start board with GOAL row; a legal intermediate rung showing the gold letter; the dead-end message; the solved sweep; the reduce-motion toggle on.

## 10. QA checklist

1. Every tile letter is readable at 414 × 896 and at 150 % text scale without clipping.
2. Each accepted rung pops once; no rung pops on undo or restart.
3. The gold letter is exactly the position that differs from the previous rung.
4. A tap that is not a legal next word shakes the ladder and leaves state unchanged.
5. Solving sweeps all tiles bottom to top, then celebrates once; Next unlocks.
6. With "Reduce motion" on, no tween runs (`Motion.running == 0`) and nothing moves.
7. Focus ring is visible on every control when navigating by keyboard or gamepad.
8. Contrast figures in section 2 match the rendered colours.

## Sound and haptics

- **Voice:** soft piano in C major, original sounds synthesized by `tools/store_catalog/sfx.py` (no samples). Mid-range only (about 250 Hz to 4.5 kHz), soft attack, quiet peaks; the solve is the loudest moment, the tap the quietest.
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

Every board is a short ladder of four-letter words where each step changes one letter and Undo is always there, so adults 40+ (primary band to test: 50–64, unverified) can finish a puzzle they fully understand.

## Core loop

```
read board (GOAL, START, shown word cards)
  -> decide: which card changes exactly one letter from the last rung
  -> act: tap a card (a STEP row is added); or Undo, Restart, Hint
  -> feedback: the rung pops in, the changed letter turns gold and outlined,
               "n/m moves used" updates; an illegal tap shakes and changes nothing
  -> solve: the last rung reaches GOAL -> tiles sweep, "Solved!", badge line updates
  -> next: Next opens the next board (Next unlocks on solve), or Today's board
```

## Level plan

Source: `scripts/level_factory.gd`, 60 boards, generated by `tools/levelgen/word-ladder-lane.py` (`--write` is the source of truth). Every board has exactly one legal ladder and no board has a second route (checked by the generator's breadth-first search). A "trap" is a shown card that is one letter from START but is not on the ladder (a wrong first card). "Spare" cards are shown cards beyond the moves needed.

**Difficulty score:** `moves × 10 + shown cards + dead-end cards`, where a dead-end card is a shown card not on the shortest route. The route is unique, so dead-end cards = shown cards − moves, and the score is `9 × moves + 2 × cards`. The same formula is `score()` in the generator and in `tests/test_breathers.gd`, which prints every board's score.

**Order:** the boards are reordered by `breather_order()` (a pure function, applied in `main()` after generation; the reuse cap `MAX_REUSE = 3` is still asserted). Move counts form bands that ascend: 3 moves, then 4, 5 and 6. Inside a band the boards follow the sequence with the fewest score drops that keeps board 1 the easiest and gives each breather the rule below. Boards with equal scores keep name order. The result is a fixed permutation, with no randomness at runtime.

| Boards | Moves | Shown cards | Spare cards | Traps (wrong first card) |
| --- | --- | --- | --- | --- |
| 1–12 | 3 | 5–6 | 2–3 | 2, 3, 6 (one each); 8 (two); none on 1, 4, 5, 7, 9, 10, 11, 12 |
| 13–31 | 4 | 6–7 | 2–3 | 13, 15, 24, 25, 27, 28 (one each); 16 and 19 (two each) |
| 32–48 | 5 | 7–8 | 2–3 | 36, 42, 46, 47 (one each); 37 (two) |
| 49–60 | 6 | 8–9 | 2–3 | 52, 55, 60 (one each) |

- **Breathers:** boards 9, 18, 27, 36, 45 and 54 (QA L6). Each scores below the mean of the four boards before it, and below the board after it, within its move band. Scores: 9 = 37 (before 37, 37, 37, 39; after 39); 18 = 48 (before 48, 48, 48, 50; after 50); 27 = 48 (before 48, 48, 48, 50; after 50); 36 = 59 (before 59, 59, 59, 61; after 61); 45 = 59 (before 59, 61, 61, 61; after 61); 54 = 70 (before 70, 70, 70, 72; after 72). `tests/test_breathers.gd` checks a breather in each window 8–10, 17–19, 26–28, 35–37, 44–46 and 53–55.
- **Board 1:** "Barn to Torn" (3 moves, 5 cards, score 37). The shipped "From Cold to Warm" is now board 16. Board names and card sets are unchanged; only the order moved.
- **Score limit:** the formula gives only two score values per move band, so a breather is "one card fewer" than its neighbours, not a large step down. The difficulty curve is a sawtooth of small dips, not a wide gap.
- **Names:** 60 level names, all distinct (uniqueness is checked by `tests/test_levels.gd`), each 3–4 words, mostly in the form "X to Y".

## Content runway

- Boards: 60 (`Factory.COUNT`). Daily boards reuse these 60 and add no new content.
- Estimated minutes per board: about 2.5 min (3–6 moves plus reading the cards). **This estimate is unmeasured**; no player solve times exist yet.
- Estimated total: 60 × 2.5 min ≈ 150 min ≈ **2.5 hours**.
- Checklist L7 target: at least 10 hours for a player who plays 15 minutes a day. At 15 minutes a day, 2.5 hours lasts about 10 days, against the roughly 40 days the target implies.
- **Plainly: the runway falls short.** At the same estimate, 10 hours needs about 240 boards. The gap is 180 boards, not a rounding error.

## Hints, daily board and badges

- **Hints:** one Hint button, two presses on the same unchanged board. The first press uses `Hints.next_hint()`: either a mistake (a rung that can no longer reach GOAL in the moves left; the text names STEP n and how many Undo moves) or a nudge that names the letter slot to change and pulses that row. Nothing changes. The second press on the same board fills in one step through the normal card tap, so Undo takes it back. Reveals are counted per board in `HintLog` (key is the board number, or `daily-YYYY-MM-DD` on today's board), and the solve line reads "Solved with N hints." Hints are free, unlimited and never scored. Hint is disabled once the board is solved.
- **Today's board:** the button sits under Previous and Next. It plays `Daily.index_for(Daily.today(), 60)`. Entering it copies the journey state into `journey_state`, which is the only thing written to the journey file while the daily board is open, and Previous and Next are disabled. Solving calls `Daily.record_solve`; the solve does not unlock journey boards or count toward badges. `Daily.status_text` sits under the button and shows a streak from 2 days, forgiving one missed day. "Back to my boards" restores the journey copy and returns to the same board.
- **Badges:** each first solve of a journey board calls `Milestones.record(level number, 60)`. Badges are First Ten (10), Quarter Hundred (25), Half Hundred (50) and Every Board (60). The badge line under the heading shows `Milestones.badges_text` and `Milestones.next_text`, joined with "•". Badges are never lost and never sold.

## Events

Checklist E2 events, with where each one happens in code (`scripts/main.gd` unless stated):

| Event | Where it happens | Notes |
| --- | --- | --- |
| First launch | `_ready()` → `Progress.load_saved()` returns `fresh()` when no save file exists | no event is sent |
| Level start | `_load_level()`, from first launch, `_next()`, `_previous()`, `_enter_daily()` and `_leave_daily()` | |
| Level solve | `_choose()` → `_on_solved()` the first time `Rules.complete()` becomes true | journey solves go to `Milestones.record`; daily solves go to `Daily.record_solve` |
| Level quit | no explicit handler; leaving a board happens in `_next()`, `_previous()`, `_enter_daily()` or `_leave_daily()` | not logged |
| Hint | `_hint()`: the nudge, and the reveal through `_choose()` | reveals are counted by `HintLog.add()` |
| Daily play | `_enter_daily()` | the solve is recorded in `Daily.record_solve()` |

The game collects **no analytics**: it has no SDK, no network call and sends no events. Measurement uses App Store Connect and Play Console reports (checklist E1). The table above shows where events would be fired if in-app analytics were added later, which would need a privacy review and disclosure first.
