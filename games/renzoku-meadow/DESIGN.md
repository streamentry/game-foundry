# Renzoku Meadow — visual and interaction design v0.2

## 1. Positioning and emotional promise

A calm, original consecutive Latin-square puzzle for competent adults. You are reading a small
meadow of number tiles and deciding, edge by edge, which neighbours are consecutive. The promise
is quiet focus: every tap answers at once, a conflict is explained rather than punished, and
nothing claims to train the mind. No age stereotypes, no health or cognitive claims.

**Three adjectives:** botanical · grounded · numeric.

**Signature interaction:** tap a square, then press a digit. Edge marks (`→•` / `↓•`) say
"these two differ by exactly one"; unmarked edges say "these do not". A rejected digit shakes its
tile and the status line names the contradiction.

## 2. Colour tokens

Derived from the icon: olive field, cream number tiles, gold bridges, dark charcoal digits.

| Token | Hex | Use |
| --- | --- | --- |
| `bg` | `#F6F1DE` | Frame background (cream paper) |
| `surface` | `#FBF6E7` | Editable tiles, raised cards |
| `surface_alt` | `#E6E9C9` | Given clues, secondary buttons |
| `ink` | `#262C24` | Digits, rules, body text, focus ring |
| `ink_muted` | `#4F5643` | Captions and secondary explanation |
| `accent` | `#5C6B25` | Selected tile edge, primary button fill, eyebrow |
| `accent_ink` | `#FFFFFF` | Text on `accent` |
| `success` | `#33601F` | Solved status text |
| `error` | `#9A3324` | Conflict status text |
| `focus` | `#262C24` | 3 px keyboard focus ring (plus 2 px `gold` halo) |
| `gold` | `#F2CC45` | Completion sweep tint and focus halo only; never text |

**WCAG contrast (computed):**

- `ink` on `surface` 13.24:1, on `bg` 12.64:1, on `surface_alt` 11.49:1 (all ≥ 4.5:1).
- `ink_muted` on `surface` 7.08:1, on `bg` 6.76:1, on `surface_alt` 6.14:1.
- `accent_ink` on `accent` 5.86:1.
- `accent` on `surface` 5.42:1 (eyebrow and preview text).
- `success` on `surface` 6.86:1; `error` on `surface` 6.77:1.
- `focus` (`ink`) on `accent` 2.44:1 only: the gold halo carries the non-text focus indicator on
  primary buttons. Re-measure on device before claiming 3:1.

**State is never colour-only:** selection uses a 3 px `accent` border plus the "Selected row …,
column …" sentence; conflict uses the word "Check …"; solved uses "Solved!"; a given clue shows the
word "clue" on its tile, is disabled and is announced as "clue, locked"; a player's digit is plain
digit text on a `surface` tile. Edge bars differ by shape as well as colour: open is one solid bar,
satisfied is solid with a white centre dot, broken is split into two pieces (see § 5).

## 3. Typography scale

Godot fallback face throughout (no bundled font, so the scale is in px at 414 × 896 logical).

| Role | Size | Weight | Notes |
| --- | --- | --- | --- |
| Eyebrow | 16 px | regular, `accent` | "RENZOKU / THE SPACES BETWEEN" |
| Title | 27 px | bold (default) | Puzzle headline |
| Heading | 16 px | regular | "PUZZLE n OF 60 • name" and preview |
| Body / instruction | 16 px | regular, `ink` | Rules paragraph, status line |
| Button label | 17 px | regular | Keypad, Undo, Erase, Restart, Next |
| Toggle label | 16 px | regular | "Reduce motion" |
| Cell digit | 21 px | regular | Board tiles (digit; a clue tile adds the word "clue" under it) |
| Hint | 16 px | regular, `ink_muted` | Edge-bar legend |

## 4. Spacing and layout

- Base unit 4 px; column separation 12 px; keypad and action rows 7–8 px.
- Side margins 16 px; top 22 px; bottom 24 px. The whole column scrolls vertically; no
  horizontal scroll.
- Board: 4 × 4 grid, 3 px horizontal and 4 px vertical gutters, tiles 76 × 76 px.
- Minimum touch target **48 px**. Keypad, actions and the toggle are 54 px or 48 px high.

## 5. Components

- **Board cell:** `surface` fill, 1 px `EDGE` (`#BFC4A2`) border, 11 px corner radius, shadow
  `size 3, offset (0, 2)` in ink at 18 % alpha. Given clue: `surface_alt` fill, disabled, and
  its tile reads "N" over "clue". A player digit is the digit alone.
- **Edge bars (overlay):** a 12 px gap separates tiles. Each dotted edge draws a rounded bar
  (7 px thick, 21 px long, 1 px darker outline) centred in its gap: a vertical bar between
  horizontal neighbours, a horizontal bar between vertical neighbours. Bar states, each with its
  own shape: `gold` solid bar while either tile is empty (open); `success` solid bar with a 2 px
  white centre dot when both are filled and consecutive (satisfied); `error` bar split into two
  pieces with a 5 px gap when both are filled and inconsistent (broken). An undotted pair that is
  consecutive is drawn as a broken `error` bar.
- **Keypad (digits 1–4):** primary style (`accent` fill, `accent_ink` text), 54 px high.
- **Secondary buttons** (Undo, Erase, Restart, Previous, Copy challenge): `surface_alt` fill.
- **Primary Next:** `accent` fill.
- **Button states:**
  - normal: fill as above, 1 px edge, shadow;
  - hover: fill lerped 35 % toward white, 2 px `accent` edge;
  - pressed: fill darkened 8 %, 3 px `accent` edge, no shadow (reads as pressed-in);
  - focus: transparent fill, 3 px `ink` ring plus 2 px `gold` halo;
  - disabled: same fill, 1 px edge, no shadow, dimmed text colour.
- **Reduce motion toggle:** `CheckButton`, 48 px high, labelled "Reduce motion", placed above
  the action row.
- **Status line:** body text; `success` when solved, `error` when the last move is
  contradictory ("Check a row/column repeat …"), otherwise `ink`.

## 6. States

- **Idle:** board tiles `surface`; empty tiles show `·`.
- **Selected:** 3 px `accent` border; the preview sentence names row and column.
- **Related / peer highlight:** none. Edge marks already show the consecutive relation.
- **Conflict:** the tile shakes; the status line turns `error` and names the repeat or
  contradiction. The rejected digit is not written.
- **Completed group:** a row, column or the board sweeps with a gold tint (see motion table).
- **Solved:** the whole board sweeps once; status reads "Solved!" in `success`; Next unlocks.

## 7. Motion system

Timings come from the shared `scripts/motion.gd` module (copied unchanged).

| Name | Trigger | Duration (ms) | Easing | Property |
| --- | --- | --- | --- | --- |
| press | select a tile | 90 | back-out | `offset_transform_scale` 0.92 → 1 |
| pop | digit placed (value > 0) | 180 | back-out | `offset_transform_scale` (1.16, 0.90) → 1 |
| shake | rejected digit (conflict) | 260 | sine in-out | `offset_transform_position` x ±7 px, damped |
| sweep | row / column completes | 35 stagger, 260 | sine out / back-out | scale 1.08 → 1 and `self_modulate` gold → white |
| sweep (solved) | board completes | 35 stagger, 260 | as above | all 16 tiles, same tint |
| intro | first load and restart | 16 stagger (≤ 420), 220 | back-out | scale 0.86 → 1, y +10 → 0, alpha 0 → 1 |
| slide | next / previous level | 280 | cubic out | board x ±48 px and alpha |

**Signature moment:** the completed row or column lights up in gold, one tile at a time, as the
number is placed. A solved board is one gold wave across all 16 tiles and then the words
"Solved!" appear. There is no confetti and no particle burst: the root shared celebrate burst
is intentionally not used, because the puzzle's own spec forbids confetti.

## 8. Reduced motion

- The toggle writes `user://settings.json` (`{"reduced_motion": bool}`), read on the next start.
- With it on, every motion call applies its final state instantly. Shake, press, pop, intro,
  sweep and slide create no tweens. The gold tint is cleared at once.
- Nothing flashes at any setting; the largest tint is a single 260 ms pass.

## 9. Haptics and accessibility

- **Haptics:** light patterns for tap, place, mistakes and solve, each switchable with Vibration; see § Sound and haptics.
- **Accessibility checklist:**
  - every tile has an accessibility name with row, column, value and consecutive neighbours;
  - keypad and actions are native `Button`s with focus;
  - the reduce-motion toggle is a native `CheckButton` with an accessible name;
  - status is text first, colour second.
- Not yet verified: screen-reader order on iOS/Android, 200 % text size, and gamepad reach on
  real devices. These are open items, not claims.

## 10. Icon, screenshots and QA checklist

- **Icon:** the existing `icon.png` (olive field, four cream tiles with charcoal digits, gold
  bridges). Its hues drive the palette above; keep it unchanged.
- **Screenshots (to capture):** initial board, a legal mid-solve state, a rejected entry
  (shake plus "Check" status), and the solved board.
- **QA checklist:**
  1. `test_rules`, `test_progress`, `test_scene` and `test_motion` exit 0 with no `SCRIPT ERROR`
     or `ERROR:` lines.
  2. With reduced motion on, a placed tile is at rest (scale 1) immediately.
  3. A rejected digit leaves the board unchanged and triggers exactly one shake.
  4. Completing a row sweeps only that row; solving sweeps all 16 tiles.
  5. Toggle off and on again persists across a relaunch.
  6. Focus ring visible on every button, including on `accent` fills.
  7. Layout holds at 320 px width and at 414 × 896 without horizontal scroll.
  8. Status colour changes never remove the word cue.

**Known business uncertainty:** the full negative-edge rule may surprise users familiar only
with positive-dot Kropki, which is another studio prototype. Real demand, age fit, replay,
competitor advantage, acquisition and monetisation are unmeasured. No automatic App Store
release.

## Promise

Renzoku Meadow gives a calm 4×4 number puzzle to a player who likes exact rules: every neighbouring
pair is answered by a dot (consecutive) or by no dot (not consecutive), and the game explains a
broken rule instead of punishing it. Audience: adults 40+; primary band to test: 50–64, unverified.

## Core loop

```
 read board  ->  decide  ->  act  ->  feedback  ->  solve  ->  next
 (dots, one      (tap a square;  (keypad 1-4,       (status line,   (row/column        (Next, or
  clue per        read the        Erase, Undo,       bar shape:      sweep, "Solved!", Today's
  board)          preview line)   Hint twice)        open/ok/broken; badge line)       board)
                                                     shake, pop)
   ^                                                                              |
   '------------------------------------------------------------------------------'
```

## Level plan

All 60 boards are 4×4 with one unique solution (`test_levels.gd`), so board size never changes.
Difficulty is solver effort (QA checklist L6). `tools/levelgen/renzoku-meadow.py` `difficulty()`
counts the legal partial placements a row-major backtracking search makes over the whole board
(no early stop), checking the givens, the Latin rows and columns, and the edge rule against
already-filled neighbours (left and up). `games/renzoku-meadow/tests/test_breathers.gd` counts the
same nodes and asserts the breather rule. Clue counts (one given plus dots) are a proxy only; no
board has been timed or solved by a player.

**Order.** `breather_order()` is a fixed permutation of the 60 boards. Board 1 is the easiest board
(kept where it is if already among the three easiest). Boards 9, 18, 27, 36, 45 and 54 are the next
easiest scores, which makes them breathers. The other boards keep ascending score order. Ties break
on the board name. Names travel with their boards. `--reorder` reorders the file in place; a plain
run of the generator prints the same order.

**Breathers.** Board 9 scores 17, 18 scores 17, 27 scores 17, 36 scores 18, 45 scores 19 and 54
scores 20. Each is below the mean of the four boards before it and below the board after it
(`test_breathers.gd`). Board 1 is Gentle Terrace (16, 13 clues), the easiest board in the catalogue.

| Levels | Scores (node count) | Clues per board (givens + dots) | Notes |
| --- | --- | --- | --- |
| 1–10 | 16–25 | 10–17 | 1 (16); 9 breather (17) |
| 11–20 | 17–28 | 13–21 | 18 breather (17) |
| 21–30 | 17–30 | 7–17 | 21 has 7 clues; 27 breather (17) |
| 31–40 | 18–37 | 7–21 | 36 breather (18); 31, 37, 40 at 7 clues |
| 41–50 | 19–44 | 10–19 | 45 breather (19) |
| 51–60 | 20–74 | 7–16 | 54 breather (20); 56–59 at 7 clues; 60 is the hardest (74) |

Every board has exactly one given. The givens never change, so the only twist the order has is
dot density and solver effort. Levels with 8 dots or fewer: 21, 31, 37, 40, 52, 56, 57, 58, 59.

**Rules and twists, first appearance.** Both edge rules arrive together on board 1: a dot means
"differs by exactly one" and an undotted edge means "not consecutive". No board teaches one of
them alone. Every board has a dot pattern, so the not-consecutive rule is always present as well.

**Gap against introduce → test → combine.** The order has no lone-rule lesson. A fix would add a
board whose dots are all present and whose undotted edges are the only constraint, but such a
board may not have a unique solution, so each candidate must pass `test_levels.gd` first. Not
done in this pass.

**Names.** 60 names, all distinct (asserted in `test_levels.gd`), 2 words each (average 2.0). Examples:
Meadow Gate, Four Winds, Final Field.

## Content runway

- Estimate, not measured: about 5 minutes per first solve on a 4×4 board.
- 60 boards × 5 min ≈ **5 hours** of first solves.
- Target (L7): 10 hours at 15 minutes a day = 600 minutes. **Falls short by about 5 hours**, or
  about 60 more boards at the same length.
- Today's board repeats the same 60 boards (the index cycles every 60 days), so it adds no new
  content to the runway.

## Hints, daily board and badges

- **Hints** (`scripts/hints.gd`, `scripts/hint_log.gd`). Free and unlimited. The first press on a
  board either points at a wrong digit ("mistake", the cell pulses and takes focus) or names the
  empty square with the fewest possible digits and highlights its row and column ("nudge", with
  the count of digits that can still go there). The second press on the same board fills that one
  square through the normal move path, so Undo takes it back. Reveals are counted per board and
  shown only in the solve message ("Solved with 2 hints."). Nothing is scored.
- **Today's board** (`scripts/daily.gd`, `main.gd` `_toggle_daily`). The button sits under Previous /
  Next. It opens the board `Daily.index_for(today, 60)`, the same for everyone on that local date.
  Opening it does not change the journey level, the unlocked boards or the journey entries; Next
  and Previous are off while it is open; `Back to my boards` returns to the journey board.
  Today's entries are kept in memory for the app session only. A solve calls `Daily.record_solve`,
  and the label under the button reads "Today's board is solved." (with the streak once it is two
  or more). Hints on today's board use `Daily.level_key(today)`.
- **Streak.** One missed day is forgiven; two or more start a new streak. Solved dates and the
  streak are saved in `user://daily.json`.
- **Badges** (`scripts/milestones.gd`). Each journey solve calls `Milestones.record` with the
  board's index. Badges: First Ten (10), Quarter Hundred (25), Half Hundred (50) and Every Board
  (all 60). Checklist P4 lists 100; the 60-board catalogue cannot reach it, so Every Board stands in.
  The line under the heading shows earned badges and the next goal, joined by "  •  ". A badge is
  never removed, even if a solve is undone.

## Events

The checklist (E2) names six events. None is sent anywhere: the game has no analytics SDK and
makes no network calls. Measurement comes from App Store Connect and Play Console reports.

| Event | Where it happens in code |
| --- | --- |
| First launch | `main.gd` `_ready()`: `Progress.load_saved()` returns a fresh state when `user://renzoku_meadow_v1.json` does not exist |
| Level start | `main.gd` `_load_level()` (journey boards, Today's board, Next, Previous) |
| Level solve | `main.gd` `_set_entry()` when the board first becomes complete (also reached by a Hint reveal); `_on_solved()` records the badge or the daily solve |
| Level quit | No single hook. Leaving a board happens in `_next()`, `_previous()` and `_toggle_daily()`. Closing the app has no handler. Not instrumented |
| Hint | `main.gd` `_hint()`; `HintLog.step()` decides nudge, reveal or mistake |
| Daily play | `main.gd` `_toggle_daily()` opens today's board; `_on_solved()` records a daily solve |

## Sound and haptics

- **Voice:** wooden marimba in G major, original sounds synthesized by `tools/store_catalog/sfx.py` (no samples). Mid-range only (about 250 Hz to 4.5 kHz), soft attack, quiet peaks; the solve is the loudest moment, the tap the quietest.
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

