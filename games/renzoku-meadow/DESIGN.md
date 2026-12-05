# Renzoku Meadow — visual and interaction design v0.2

## 1. Positioning and emotional promise

A calm, original consecutive Latin-square puzzle for competent adults. You are reading a small
meadow of number tiles and deciding, edge by edge, which neighbours are consecutive. The promise
is quiet focus: every tap answers at once, a conflict is explained rather than punished, and
nothing claims to train the mind. No age stereotypes, no health or cognitive claims.

**Three adjectives:** botanical · grounded · numeric.

**Signature interaction:** tap a square, then press a digit. Edge marks (`→•` / `↓•`) say
"these two differ by exactly one"; unmarked edges say "these do not". A clue square or an
out-of-range input is refused with a shake. A digit that breaks a rule is written, and the status
line explains it by name (for example "Row 2 has two 3s.").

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

**State is never colour-only:** selection uses a 3 px `accent` border plus the neighbour sentence
("Row …, column … Bar … No bar …"); conflict names the rule in words ("Row 2 has two 3s."); solved uses "Solved!"; a given clue shows the
word "clue" on its tile, is disabled and is announced as "clue, locked"; a player's digit is plain
digit text on a `surface` tile. Edge bars differ by shape as well as colour: open is one solid bar,
satisfied is solid with a white centre dot, broken is split into two pieces (see § 5).

## 3. Typography scale

Godot fallback face throughout (no bundled font, so the scale is in px at 414 × 896 logical).

| Role | Size | Weight | Notes |
| --- | --- | --- | --- |
| Eyebrow | 16 px | regular, `accent` | "RENZOKU / THE SPACES BETWEEN" |
| Title | 27 px | bold (default) | Puzzle headline |
| Heading | 16 px | regular | "PUZZLE n OF 120 • name" and preview |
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
  - focus: transparent fill, 3 px `ink` ring plus 2 px `gold` halo; focused text is always `ink`, because the halo fills the tile gold;
  - disabled: same fill, 1 px edge, no shadow, dimmed text colour.
- **Reduce motion toggle:** `CheckButton`, 48 px high, labelled "Reduce motion", placed above
  the action row.
- **Status line:** body text; `success` when solved, `error` when the last move is
  contradictory ("Check a row/column repeat …"), otherwise `ink`.

## 6. States

- **Idle:** board tiles `surface`; empty tiles show `·`.
- **Selected:** 3 px `accent` border; the preview line names the square's row and column, then in
  words which neighbours have a bar (differ by one) and which have no bar (must not), e.g. "Row 2,
  column 3. Bar to the left and below: differ by one. No bar to the right or above: not by one."
- **Related / peer highlight:** none. Edge marks already show the consecutive relation.
- **Conflict:** the digit is written. The status line turns `error` and names the exact conflict
  in one of four sentences (row or column repeat, or a bar or no-bar edge contradiction). The two
  squares involved pulse once, and the bar between them is drawn broken (split into two pieces).
- **Completed group:** a row, column or the board sweeps with a gold tint (see motion table).
- **Solved:** the whole board sweeps once; status reads "Solved!" in `success`; Next unlocks. Every bar becomes a small five-petal flower (cream petals with a green outline, gold heart) that stays while the board is shown; it is a static drawing, so it is the same with Reduce motion on.

## 7. Motion system

Timings come from the shared `scripts/motion.gd` module (copied unchanged).

| Name | Trigger | Duration (ms) | Easing | Property |
| --- | --- | --- | --- | --- |
| press | select a tile | 90 | back-out | `offset_transform_scale` 0.92 → 1 |
| pop | digit placed (value > 0) | 180 | back-out | `offset_transform_scale` (1.16, 0.90) → 1 |
| shake | refused input (clue square or out of range) | 260 | sine in-out | `offset_transform_position` x ±7 px, damped |
| sweep | row / column completes | 35 stagger, 260 | sine out / back-out | scale 1.08 → 1 and `self_modulate` gold → white |
| sweep (solved) | board completes | 35 stagger, 260 | as above | all 16 tiles, same tint |
| intro | first load and restart | 16 stagger (≤ 420), 220 | back-out | scale 0.86 → 1, y +10 → 0, alpha 0 → 1 |
| slide | next / previous level | 280 | cubic out | board x ±48 px and alpha |

**Signature moment:** the completed row or column lights up in gold, one tile at a time, as the
number is placed. A solved board is one gold wave across all 16 tiles and then the words
"Solved!" appear. There is no confetti and no particle burst: the root shared celebrate burst
is intentionally not used, because the puzzle's own spec forbids confetti. On a solve the meadow blooms: each bar grows into a flower that stays on the board.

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
  3. A refused input (clue square or out-of-range digit) leaves the board unchanged and triggers exactly one shake.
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

All 120 boards are 4×4 with one unique solution (`test_levels.gd`), so board size never changes.
The board space is widened to one, two or three givens (`tools/levelgen/renzoku-meadow.py`
`make_candidates()`): a board is any dot pattern with 1–3 givens whose solution is unique under
the full rules. Boards with no givens are impossible: every dot pattern is shared by two or four
complete grids, so a pattern alone never fixes the answer.

**Core.** Every board has the Latin rule and "a dot means the two digits differ by one". Board 1
uses one given and no idea. Features covering 60% or more of the candidates are core, not ideas:
endpoint (a 1 or 4 given on a dotted square, 71%), a straight run of two dots (68%), a square
touched by three dots (66%), three givens (80%), and a run of three dots in a line (68%).

**Ideas.** An idea is a tag a board carries from its data (`scripts/level_plan.gd` `ideas_in()`,
mirrored in `tools/levelgen/renzoku-meadow.py` `tags_of()`). Twelve ideas are below the 60%
threshold. `negative` is ablation-checked: the board has two or more solutions when the no-dot
rule is removed, so the player must use it. The other eleven are data features (density bands,
given positions, and dot patterns); they are not ablation-checked.

| Board | Idea introduced | Meaning |
| --- | --- | --- |
| 4 | two_givens | two given digits |
| 14 | corner_given | a given digit in a corner square |
| 23 | centre_given | a given digit in a central square |
| 33 | negative | the no-dot rule is needed (ablation) |
| 43 | three_chains | three straight runs of two dots |
| 52 | two_junctions | two squares each touched by three dots |
| 62 | sparse | eight or fewer dots |
| 71 | border_dense | eight or more dots along the outer edge |
| 81 | centre_dots3 | three or more dots joining central squares |
| 91 | dense | fourteen or more dots |
| 100 | very_sparse | six or fewer dots |
| 110 | very_dense | eighteen or more dots |

Boards 1–3 use no idea. Each introduced idea appears on the next two boards (`test_level_plan.gd`).
Introductions are 9 to 10 boards apart, and the last is at board 110 (within the last 12). Boards
1 to 3 are the only ones with no idea; the plan has a 12-board gap limit, which the 9–10 spacing
meets.

**Deduction trace (G3).** `scripts/deduce.gd` solves every board without guessing, using only
row/column elimination, bar / no-bar arc consistency, hidden and naked singles, naked pairs and,
only when those stall, a line-pattern step (which of the 24 orders of 1–4 can this row or column
still take?). `tests/test_deduce.gd` asserts all 120 boards reach their stored solution (38–59
steps). Boards 34, 88, 95 and 111 are the only ones that need the line-pattern step.

**Breathers.** Boards 9, 18, …, 117 (13 of them) score 22, the easiest in the catalogue, and each is
below the mean of the four boards before it and below the board after it (`test_breathers.gd`,
windows 8–10 through 116–118). Board 1 scores 22 and is among the three easiest.

**Ramp.** Non-breather boards rise from about 23 to 56 nodes in order of solver effort, with no
single jump. Two consecutive boards share a dot pattern in two places (44 and 45); the strict
variety rule could not be kept there because the ideas introduced so far fit only that pattern.

**Names.** 120 names, all distinct (asserted in `test_levels.gd`), two words each.

## Content runway

- Estimate, not measured: about 5 minutes per first solve on a 4×4 board.
- 120 boards × 5 min = **600 minutes** (10 hours) of first solves. This meets the L7 target.
- Today's board repeats the same 120 boards (the index cycles every 120 days), so it adds no new
  content to the runway.

**Content pipeline (L8):** `python3 tools/levelgen/renzoku-meadow.py --fresh 990077 --count 20 --out <path>` makes 20 new boards from a seed. Candidates come from the same builder as the shipped boards, minus every shipped board under the symmetry key, and each one passes the exhaustive solver (exactly one solution, equal to the stored answer). It writes nothing under `games/`. Its last line is `FRESH renzoku-meadow seed=990077 made=20 verified=20 shipped_duplicates=0 seconds=56.1` (exit 0 only when made == verified == N). Fresh boards use the existing pool and add no new text; they are not placed on the idea schedule or the breathers.

## Hints, daily board and badges

- **Hints** (`scripts/hints.gd`, `scripts/hint_log.gd`). Free and unlimited. The first press on a
  board either points at a wrong digit ("mistake", the cell pulses and takes focus) or names the
  empty square with the fewest possible digits and highlights its row and column ("nudge", with
  the count of digits that can still go there). The second press on the same board fills that one
  square through the normal move path, so Undo takes it back. Reveals are counted per board and
  shown only in the solve message ("Solved with 2 hints."). Nothing is scored.
- **Today's board** (`scripts/daily.gd`, `main.gd` `_toggle_daily`). The button sits under Previous /
  Next. It opens the board `Daily.index_for(today, 120)`, the same for everyone on that local date.
  Opening it does not change the journey level, the unlocked boards or the journey entries; Next
  and Previous are off while it is open; `Back to my boards` returns to the journey board.
  Today's entries are kept in memory for the app session only. A solve calls `Daily.record_solve`,
  and the label under the button reads "Today's board is solved." (with the streak once it is two
  or more). Hints on today's board use `Daily.level_key(today)`.
- **Streak.** One missed day is forgiven; two or more start a new streak. Solved dates and the
  streak are saved in `user://daily.json`.
- **Badges** (`scripts/milestones.gd`). Each journey solve calls `Milestones.record` with the
  board's index. Badges: First Ten (10), Quarter Hundred (25), Half Hundred (50) and Every Board
  (all 120). Checklist P4 lists 100; the 120-board catalogue can now reach it, but no 100 badge exists, so Every Board stands in.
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

