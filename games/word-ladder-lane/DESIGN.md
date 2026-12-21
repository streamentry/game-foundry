# Word Ladder Lane — design system v0.2

> **Telemetry:** Configured native releases send minimal first-party usage statistics (such as app opens, sessions and active days) to count monthly active installs (a proxy for MAU). Collection is on by default with a Settings off switch; builds without telemetry configuration, Web exports and forks send nothing. No user content is sent. See [Game Foundry telemetry policy](../../docs/TELEMETRY.md).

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
| `text_disabled` | `#A99177` | Disabled text and outline on the brown ground (cream at 45 % over `bg`); inactive controls are exempt from contrast |
| `tonal` | `#E8D2A0` | Undo's soft accent-tint fill, the one tonal button, with `ink` text and a 1 px `surface` edge |

**Contrast (computed, WCAG 2.x):**
- `ink` on `surface` = 13.35:1
- `ink` on `tonal` = 9.95:1
- `ink_muted` on `surface` = 7.08:1
- `accent_ink` on `accent` = 9.18:1 (hover `#F6C864` 10.53:1, pressed `#D9A23E` 7.24:1)
- `error` on `surface` = 6.78:1
- `success` on `surface` = 5.83:1
- `surface` on `bg` = 8.20:1
- `surface` on `secondary` = 5.51:1
- `surface` on `frame` = 11.01:1
- `focus` on `bg` = 7.02:1

State is never colour-only. The changed letter is gold **and** carries a dark 2 px outline plus the caption line "The gold letter is the one that changed." Solved is shown as the word "Solved!" in the status line. Empty slots are shown as `_` glyphs in outlined tiles.

## 3. Typography scale

Godot fallback face, embolden 0.8 (`FontVariation`) for headings and tiles. No text is smaller than 16 px (`tests/test_text_size.gd`, checklist U2); Larger text scales every size by 1.25.

| Role | Size px | Weight |
| --- | --- | --- |
| Eyebrow | 16 | bold |
| Title | 28 | bold |
| Heading (challenge line) | 16 | bold |
| Body / guidance | 16 | regular |
| Caption (`GOAL`, `START`, `STEP n`) | 16 | bold, right-aligned in a fixed column |
| Status line | 16 | bold |
| Secondary explanation | 16 | regular |
| Tile letter (ladder) | 34 | bold |
| Choice card word | 26 | bold |
| Button label | 19 | regular |
| Toggle label | 17 | regular |

## 4. Spacing & layout

- Base unit 8 px. Page margins 20 px sides, 24 px top and bottom; column rhythm 13 px.
- Ladder rows 10 px apart; tiles 6 px apart; ladder frame 14 px inner padding; 10 px wooden rails on left and right.
- Word cards: one wrapping row with 10 px gaps, every card of the level shown.
- Minimum touch target 48 px. Choice cards 64 px tall, buttons 58 px, toggle 48 px.
- Tiles (64 × 68 px) are not tappable; they are visual readouts.
- Layout reference width 414 × 896 (portrait). The screen scrolls vertically; no horizontal scroll.

## 5. Components

- **Ladder tile:** cream `surface`, 12 px radius, 3 px shadow at 25 % black, bold letter 34 px in `ink`. Changed: `accent` fill, `accent_ink` 2 px outline and letter. Empty: `surface_alt`, 2 px `ink_muted` outline, `_` glyph.
- **Ladder row:** caption (16 px bold, right-aligned in one fixed-width column measured at the Larger text size, at least 78 px) then four tiles. Every row shares the caption width, so each letter sits in a true column under the rung above (`tests/test_column_align.gd`). Rows: GOAL (REACHED once solved), START, STEP 1…n.
- **Ladder frame:** `frame` fill, 16 px radius, `rail` 10 px left and right edges, 6 px shadow.
- **Word card (tile variant):** `surface` fill, 2 px `#C9B28A` edge, 64 px tall, 26 px bold word. Every word card of the level is shown, in one wrapping row, decoys included. States: normal `surface`, hover `#FBF3E0`→`surface_alt`, pressed `#E8D5AE`, used (already on the ladder) and disabled `#D8CBB0`, focus 3 px `ink` ring.
- **The one filled group is the word cards** (the input pad). Next is the only other fill, and only after a solve.
- **Tonal (Undo):** the one tonal button. `tonal` fill, `ink` label, 1 px `surface` edge, 58 px tall, 14 px radius; focus 3 px `ink` ring. One compact row, in this order: Undo, Hint, Restart.
- **Outline buttons (Hint, Restart):** transparent, 2 px `surface` outline, `surface` label, 14 px radius; hover `surface_alt` label; disabled `text_disabled` outline and label; focus 3 px `surface` ring.
- **Quiet navigation (Previous, Next, Today's board, Copy challenge):** no fill, no border, `surface` label on the ground; hover `surface_alt`; disabled `text_disabled` (3.0:1 on `bg`, the least that reads as unavailable); focus 3 px `surface` ring; at least 58 px tall. Next becomes the gold primary (`accent` fill, `accent_ink` label) only after a solve, when a next board exists.
- **Help line (board 1 only, after the coach finishes):** "Tap a word card to take the next step." The rule sentence is said once, under the heading; the choices use no separate rule line.
- **Header:** heading "CHALLENGE n OF N • name" then one muted meta line: chapter, badges and next goal, joined with "•".
- **Reduce-motion toggle:** `CheckButton` labelled "Reduce motion", 48 px min height, `surface` text.
- **Status line:** plain text under the choices (16 px bold), with no card. It shows a message only when there is one: a solve, a hint, or a card that cannot follow the word ("LOBE is not one letter from SORE." or "LOBE is already on the ladder.").

## 6. States

- **Idle:** the next goal is shown as the GOAL row; START is cream; empty steps are outlined.
- **Selected / pressed:** the tapped card dips to 92 % scale (press tier) before the rung is placed.
- **Related / peer highlight:** the previous rung's letters are the reference for the gold change; no other highlight.
- **Conflict / invalid:** a card that is not one letter from the current word shakes the ladder frame, shows the status message above, and leaves the state unchanged. A used card is disabled.
- **Dead end:** "No legal continuation. Undo your last choice." in guidance text.
- **Completed group:** each accepted rung is a completed group. It pops into place on acceptance.
- **Solved:** every tile sweeps bottom to top in gold; celebration pieces burst once from the ladder centre. The board keeps the solved state without motion: the GOAL caption reads **REACHED**, the frame rails turn from `rail` to `accent` gold, and the final rung's tiles gain a 3 px `success` outline (text + colour + outline, never colour alone; `tests/test_solved_state.gd`). The status line reads "Solved! Your route: SORE → LORE → LOBE → ROBE. You stepped past 2 dead-end cards." (`scripts/recap.gd`, `tests/test_recap.gd`). Undo or Restart returns the board to GOAL and the wooden rails.

## 7. Motion system

| Name | Trigger | Duration ms | Easing | Property |
| --- | --- | --- | --- | --- |
| press | tap a choice card | 90 | Back out | `offset_transform_scale` 0.92 → 1 |
| pop | rung accepted (each tile in the new row) | 180 | Back out | `offset_transform_scale` 1.16/0.90 → 1 (squash-stretch overshoot) |
| shake | invalid tap or failed update | 260 | Sine in-out | `offset_transform_position` x, ±7 px damped |
| intro (stagger) | level load, restart: START, steps, GOAL, cards in reading order | 220, 16 ms stagger | Back/cubic out | scale 0.86 → 1, y +10 → 0, alpha 0 → 1 |
| slide | next / previous level, after the state is applied | 280 | Cubic out | `offset_transform_position` x ±48 px, alpha |
| sweep (solved) | every ladder tile, bottom to top | 35 ms stagger, 260 | Sine out / Back out | scale 1.08 and gold `self_modulate`, then back to rest |
| celebrate (solved) | once, from the ladder centre | ≤ 1100 | Cubic out | 22 soft pieces in `accent`, `success`, `surface`; freed after |

**Signature moment:** the rung pop plus gold changed letter on each accepted word, and the bottom-to-top sweep on solve. The sweep reads as the ladder being climbed, so it uses the same tiers as the rest of the board.

Game state updates before any tween. Nothing flashes; no particle exceeds the celebrate budget.

## 8. Reduced motion

A visible "Reduce motion" toggle sits at the bottom of the screen and persists in `user://settings.json` as `{"reduced_motion": bool}`. When on, every motion call applies the final rest state synchronously: no tweens, no intro stagger, no slide, no shake, no sweep, no celebration pieces. The gold changed-letter colour and the "Solved!" text remain, because they are state, not motion. Nothing flashes at any setting.

## 9. Haptics, accessibility, icon and screenshots

- **Haptics and sound:** both ship, each with its own switch; see § Sound and haptics.
- **Accessibility checklist:** tiles and buttons have accessible names (`accessibility_name`); rows read as "STEP n WORD"; focus rings on every control; 48 px minimum targets; no timers; changed letter identified by colour plus outline plus caption; text at 16 px or larger.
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

- **Voice:** studio family, CC0 clips from Kenney's sound library (kenney.nl), filtered and levelled by `tools/store_catalog/sfx.py`; exact clips in `assets/sfx/sources.json`. Mid-range only (high-pass 150 Hz, low-pass 6 kHz), soft attack, quiet peaks; the solve is the loudest moment, the tap the quietest.
- **Events** (fired from `scripts/motion.gd`, so they play even with Reduce motion on):

| Event | Sound | Vibration |
|---|---|---|
| tap | soft click | 8 ms, light |
| place | light select tone | 14 ms |
| error | soft low cue, never a buzzer | two 22 ms pulses |
| row / region / word complete | rising two-tone | two short pulses |
| solved | confirmation with a glass ting | three pulses, the last strongest |
| next / previous level | quiet switch | none |

- **Control:** separate **Sound** and **Vibration** switches sit under Reduce motion and are saved on the device (`user://feedback.json`). Both default on. The game is fully playable muted; on iOS the ring/silent switch is respected.

## Promise

Every board is a short ladder of four-letter words where each step changes one letter and Undo is always there, so adults 40+ (primary band to test: 50–64, unverified) can finish a puzzle they fully understand.

## Core loop

```
read board (GOAL, START, shown word cards)
  -> decide: which card changes exactly one letter from the last rung
  -> act: tap a card (a STEP row is added); or Undo, Restart, Hint
  -> feedback: the rung pops in, the changed letter turns gold and outlined,
               "n of m moves used" updates; an illegal tap shakes and changes nothing
  -> solve: the last rung reaches GOAL -> tiles sweep, "Solved!", badge line updates
  -> next: Next opens the next board (Next unlocks on solve), or Today's board
```

## Level plan

Source: `scripts/level_factory.gd`, 200 boards, generated by `tools/levelgen/word-ladder-lane.py` (`--write` is the source of truth). Every board has exactly one shortest ladder: the generator's breadth-first search and its count of `moves`-step routes both give one, and `tests/test_route_oracle.gd` re-proves it on the shipped runtime data with an independent depth-first oracle (route count 1, equal to the reference, `Rules.count_solutions` 1; 4–35 states per board). A "trap" is a shown card one letter from START that is not on the ladder; a "goal trap" is one letter from GOAL; a "decoy" is a shown card one letter from a middle rung. "Spare" cards are shown cards beyond the moves needed.

**Difficulty score:** `moves × 10 + shown cards + dead-end cards`, where a dead-end card is a shown card not on the shortest route. Every ladder card is on the route, so dead-end cards = shown cards − moves and the score is `9 × moves + 2 × cards`. `score()` in the generator uses this formula.

**Bands:** moves 3 (boards 1–19), 4 (20–67), 5 (68–127), 6 (128–200). Shown cards 5 (1–43), 6 (44–115), 7 (116–151), 8 (152–187), 9 (188–200). A breather shows one card fewer than its neighbours.

**Board 1:** "Sore to Robe", 3 moves, 5 cards, no ideas. Its core rule is a step that changes a first, second or third letter, consonant for consonant.

**Idea schedule (L5, G6):** 17 ideas. A board introduces at most one idea not seen before, and the gap between introductions is 12 boards or less, counted from board 1. `ideas_in()` in `scripts/level_plan.gd` computes each board's ideas from its data; `tests/test_level_plan.gd` checks the schedule and prints it. The generator's `SCHEDULE` is the source. Each structural idea is used again on the next two boards. Move and card ideas are cumulative: a 5-move board also has `m4`. The last idea arrives at board 188 = 200 − 12.

| Board | Idea introduced | What it means |
| --- | --- | --- |
| 2 | `dbl` | a ladder card has two matching letters, such as the two Ls in a word |
| 8 | `trap` | a wrong first card: a shown card one letter from START |
| 20 | `m4` | 4-move ladders |
| 32 | `last` | a ladder step changes the last letter |
| 44 | `c6` | 6 shown cards |
| 56 | `vv` | a ladder step changes a vowel to a vowel |
| 68 | `m5` | 5-move ladders |
| 80 | `vc` | a ladder step changes a vowel to a consonant |
| 92 | `cv` | a ladder step changes a consonant to a vowel |
| 104 | `decoy` | a shown card one letter from a middle rung, off the route |
| 116 | `c7` | 7 shown cards |
| 128 | `m6` | 6-move ladders |
| 140 | `goal_trap` | a wrong last card: a shown card one letter from GOAL |
| 152 | `c8` | 8 shown cards |
| 164 | `goal_trap2` | two wrong last cards |
| 176 | `trap2` | two wrong first cards |
| 188 | `c9` | 9 shown cards |

**Breathers (L6):** boards 9, 18, 27, …, 198 (22 boards). Each is one card fewer than its neighbours with the same move count, so it scores below the mean of the four boards before it and below the board after. `tests/test_breathers.gd` checks a breather in each window 9k−1 to 9k+1 (k = 1 to 22, so 8–10 up to 197–199). Board 200 is not a breather; the last breather is board 198.

**Deviations from the round brief:**
- **17 ideas, not about 20.** The game's rules allow only these ideas. A 4-move ladder before board 32 changes only three letter positions, so it must change one position twice; "changes the same position twice" is therefore not a separate idea. Board 1 ("Sore to Robe": SORE, LORE, LOBE, ROBE) already changes its first letter twice, so it is core, not an idea. The first idea, `dbl`, is the gentlest route property: it changes no step rule and no shown-card count, and board 1 has no matching letters on its ladder. The 12-board gap is at the limit, not the preferred 9–10.
- **First letter is not an idea.** A core ladder that changes only the middle letters has four possible 3-move ladders in this word pool, so first-letter steps are core and the last-letter step is the idea.
- **Not implemented:** 7+ moves (`rules.gd` caps moves at 6) and 5-letter words (rules and the four-letter board UI).
- **Shipped ladders:** the six earlier shipped ladders are not in this list. None fits the one-idea-at-a-time schedule.
- **Word pool:** 1230 words (11 slangy or unpleasant words removed: GORE, BILE, VILE, BURP, BRAT, OAFS, NERD, SPAM, YEAH, SCAB, BLAB; they are also in the blocklist in `tests/test_level_symmetry.gd`). The earlier 566 were not enough for 200 boards under the reuse cap of 3. Every word appears on at most three boards.

## Content runway

- Boards: 200 (`Factory.COUNT`). Daily boards reuse these 200 and add no new content.
- Estimated minutes per board: about 2.5 min (3–6 moves plus reading the cards). **This estimate is unmeasured**; no player solve times exist yet.
- Estimated total: 200 × 2.5 min = 500 min ≈ **8.3 hours**.
- Checklist L7 target: about 600 minutes (10 hours) for a player who plays 15 minutes a day. At 15 minutes a day, 8.3 hours lasts about 33 days, against the 40 days the target implies.
- **Plainly: the runway falls short by about 100 minutes.** Reaching 600 minutes at the same estimate needs 3.0 minutes per board, or 240 boards at 2.5 minutes. The round is 200 boards, the runway is 8.3 hours, and the gap is not closed by the board count alone.

**Chapters (L9).** `scripts/chapters.gd` groups the 200 boards into 20 chapters of ten, named for a lane of roads, tracks and paths from "Cart Track" to "Dawn Ridge". The chapter line shows under the heading on journey boards only; the last board of each chapter adds "Chapter complete: <name>." to its solve message. Tests: `tests/test_chapters.gd`.

**Content pipeline (L8).** `python3 tools/levelgen/word-ladder-lane.py --fresh SEED [--count N] [--out PATH]` makes N new ladders (default 20) with the same pool, builder and `check_level()` rules as the shipped boards. Each new board takes a random board number so its move and card counts follow the schedule. The reuse cap of 3 is counted over shipped plus fresh boards, and shipped start/goal pairs, card sets and names are never repeated. No new words are written. The run with seed 7 prints `FRESH word-ladder-lane seed=7 made=20 verified=20 shipped_duplicates=0`. Running without `--fresh` writes the same `level_factory.gd` as before.

## Hints, daily board and badges

- **First-board coach (H1–H3):** on a first launch, journey board 1 adds one coach line under the move count. It advances on the real action it teaches: "First step: tap a word card. It changes one letter of START." → after the first card, "Good. Keep climbing, one letter per step, until you reach GOAL." → after a second card or an Undo, "Stuck? Undo steps back one rung, and Hint shows where to look." Solving board 1 ends it for good (`coach_done` in `user://settings.json`; older settings files without the key load as not done; players who already passed board 1 never see it). No popup, no timer, nothing blocks a tap (`tests/test_coach.gd`).

- **Hints:** one Hint button, two presses on the same unchanged board. The first press uses `Hints.next_hint()`: either a mistake (a rung that can no longer reach GOAL in the moves left; the text names STEP n and how many Undo moves) or a nudge that names the letter slot to change and pulses that row. Nothing changes. The second press on the same board fills in one step through the normal card tap, so Undo takes it back. Reveals are counted per board in `HintLog` (key is the board number, or `daily-YYYY-MM-DD` on today's board), and the solve line reads "Solved with N hints." Hints are free, unlimited and never scored. Hint is disabled once the board is solved.
- **Today's board:** the button sits under Previous and Next. It plays `Daily.index_for(Daily.today(), 200)`. Entering it copies the journey state into `journey_state`, which is the only thing written to the journey file while the daily board is open, and Previous and Next are disabled. Solving calls `Daily.record_solve`; the solve does not unlock journey boards or count toward badges. `Daily.status_text` sits under the button and shows a streak from 2 days, forgiving one missed day. "Back to my boards" restores the journey copy and returns to the same board. Today's board is also saved on the device with its date (`scripts/daily_board.gd`, G7): its moves survive closing the app, the app reopens it if it was open, and a board saved on another date is ignored.
- **Badges:** each first solve of a journey board calls `Milestones.record(level number, 200)`. Badges are First Ten (10), Quarter Hundred (25), Half Hundred (50) and Every Board (200). The badge line under the heading shows `Milestones.badges_text` and `Milestones.next_text`, joined with "•". Badges are never lost and never sold.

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

The game collects **no detailed gameplay analytics**: it has no third-party analytics SDK, no gameplay network call and sends no detailed gameplay events. Store reports provide installs and crashes; shared first-party telemetry provides monthly active install counts (checklist E1). The table above shows where events would be fired if in-app analytics were added later, which would need a privacy review and disclosure first.
