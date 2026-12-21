# Word Square Studio — visual and interaction system v0.2

> **Telemetry:** Configured native releases send minimal first-party usage statistics (such as app opens, sessions and active days) to count monthly active devices (a proxy for MAU). Collection is on by default with a Settings off switch; builds without telemetry configuration, Web exports and forks send nothing. No user content is sent. See [Game Foundry telemetry policy](../../docs/TELEMETRY.md).

## Promise

A calm word puzzle that gives adults 40+ a clear, fair "it fits" moment on 190 original
boards and one shared board each day. Primary band to test: 50–64, unverified.

## Core loop

```
read the shown words and the rows already placed
  -> decide which word card fits the next empty row (rows must equal columns)
  -> act: tap a word card (it goes into the next row), or Hint twice for help
  -> feedback: the row's letter tiles fill, the next row's ring moves down, a rejected card shakes
     and the status line names the next step
  -> solve: all rows equal columns; the diagonal turns gold and the status reads
     "Square complete!"
  -> next: Next (journey board), or Back to my boards after Today's board
  (Undo at any step returns to the last state; Restart clears the square)
```

## Level plan

Source: `scripts/level_factory.gd` (190 fixtures, checked by `tests/test_levels.gd`). Written by
`tools/levelgen/word-square-studio.py --write`, which checks every rule below before it writes.

| Boards | Square | Cards shown | Spare cards | Role |
| --- | --- | --- | --- | --- |
| 1–81 | 3×3 | 3 to 6 | 0 to 3 | Learn the rule; one spare card from board 3 |
| 82–190 | 4×4 | 4 to 6 | 0 to 2 | The bigger square, from board 82 |

Spare-card mix: 3×3 has 14 boards with none, 47 with one, 6 with two and 14 with three; 4×4 has
6 with none, 30 with one and 73 with two.

- **Ideas (checklist L5, G6).** `scripts/level_plan.gd` (`ideas_in`, `IDEA_NAMES`) reads each
  board's cards and unique square and returns its idea tags. Board 1 has none (Cat in the
  Corner). Each later board adds at most one idea not met before, and each idea is introduced
  at the board below:

| Board | New idea |
| --- | --- |
| 3 | one spare card |
| 15 | a word with a double letter |
| 27 | two cards that end with the same letter |
| 39 | the letter Z |
| 50 | three spare cards (3×3 only: six cards is the limit) |
| 62 | two spare cards |
| 74 | two cards that start with the same letter |
| 82 | 4×4 squares |
| 94 | a double letter in the answer |
| 106 | a repeated letter on the diagonal |
| 118 | the letter J |
| 130 | the letter K |
| 142 | a spare card that starts like the top row |
| 154 | the letter V |
| 166 | the letter X |
| 178 | the letter Q |

  Sixteen ideas over 190 boards: gaps of 12 boards or less (the largest is 12), and the last idea
  at board 178, which is 190 − 12. `tests/test_level_plan.gd` checks one new idea per board, the
  gap, the last idea and that every idea has a name. The spacing is 12 rather than the 9–10
  target: the game has 16 ideas it can show with its current rules. The idea "a square whose
  diagonal is a word" was dropped: it occurs on one 3×3 candidate and on no 4×4 candidate. 5×5
  boards are not used; `rules.gd` supports 3×3 and 4×4 only, and the runway does not need them.
- **Why board 3.** "One spare card" is the gentlest first idea: the same rule, plus one card the
  player must leave out. It changes what the player does, so it meets H4 (the first new idea
  on board 2 or 3). Boards 1 and 2 score 0 (no spare cards, no rare letters). Boards 3 to 8
  aim at a score of at least 1, so the breather at board 9 has something to score below.
- **Difficulty score:** spare cards + alternative valid squares among the shown cards + rare
  letters (Q, X, Z, J, K, V count 1 each over all shown cards). Uniqueness makes the alternatives
  0 on every board, so the score is spare cards plus rare letters.
- **Breathers:** boards 9, 18, 27, 36, 45, 54, 63, 72 and 80 (3×3; 80 stands in for 81, the last
  3×3 board), and 90, 99, 108, 117, 126, 135, 144, 153, 162, 171, 180, 189 (4×4). Each scores
  below the mean of the four boards before it and below the board after it, within its size band.
  Scores: 0 at boards 9–63 and 90–117; 1 at 72, 80, 126, 135 and 144; 2 at 153, 162 and 171;
  3 at 180 and 189. The decoy-card intros sit beside breathers (50 and 62 next to 45 and 63), not on
  them, because a breather must stay low on score. `tests/test_breathers.gd` checks one breather in each window
  9k−1 to 9k+1 for k = 1 to 21, and that board 1 is among the three easiest.
- **Rise:** the planner aims each board at a target score that rises across each band (0 to 3 on
  3×3, 1 to 5 on 4×4), so the curve stays gentle between breathers. Boards 3 to 8 aim at 1 or more.
  No board is a ramp spike (QA L4: harder than max(1.25 × the next five boards' top score, that top + 1)).
  The generator swaps a spike with a board in its next five, or with a board of the same size, and
  keeps the swap only if every rule still holds; `tests/test_breathers.gd` checks zero spikes.
  Names and card sets move with their boards, so each board keeps its name.
- **Names:** 190 names, all distinct, built from curated adjective and noun lists in the generator
  (checked by `tests/test_levels.gd`). Board 1 keeps "Cat in the Corner".
- **Word reuse:** every shown card counts, spare cards included, and no word is on more than three
  boards (`REUSE_CAP`). The generator checks this, and `tests/test_levels.gd` and
  `tests/test_level_symmetry.gd` check it on the built file. The pools are 314 three-letter and
  1,173 four-letter words; the 4-letter pool was extended by 489 common words, and the 3-letter
  pool by 88, so that 190 boards fit with the cap and distinct second rows. Slangy or loaded words
  are left out of both pools (DUDE, GUY, GUYS, YEAH, SWOT, LIAR, LEER, COPS, GODS, AMEN, BOT), and
  so is RAIL, which reads backwards as LIAR; the blocklist check reads cards backwards too.
- **Other checks:** each board has exactly one symmetric square among all placements of its cards;
  no two boards share a card set or a square under the eight symmetries; no two 4×4 boards share
  a second row; no card is on the blocklist (offensive words, forwards or backwards, plus the slang list above).

## Content runway

Estimates are **unmeasured**: 3×3 boards about 2 minutes each, 4×4 boards about 4 minutes each.

- 81 boards × 2 min = 162 min; 109 boards × 4 min = 436 min; total 598 min, about 10 hours.
- Target: 10 hours at 15 minutes a day (600 minutes, about 40 days). The schedule reaches it
  within 2 minutes.
- Today's board repeats the same 190 boards, so it does not add runway.

**Content pipeline (L8).** `python3 tools/levelgen/word-square-studio.py --fresh SEED [--count 20] [--out PATH]` makes new squares with the same generator, uniqueness check, blocklist and reuse cap as the shipped set. The reuse cap of three boards per word is counted across shipped and fresh boards, no card set or square is repeated, and 4x4 second rows stay distinct. Fresh boards are written only to `--out` (never to `games/`), and the shipped file is not changed. The run ends with a line such as `FRESH word-square-studio seed=424242 made=20 verified=20 shipped_duplicates=0 seconds=1.4`; the exit code is 0 only when made equals verified equals the count. Fresh boards alternate 3x3 and 4x4 and do not follow the idea schedule. Their names come from the existing name lists, so a naming pass is still needed before any are shipped. The default generator run is unchanged (byte-identical factory output).

## Hints, daily board and badges

- **Hint (two presses per step).** The first press names the next step without changing the
  board: it pulses the next empty row and says which letters the row must start with, from the
  rows above, and how many shown words fit. A wrong row is named as a mistake. The second press
  fills in that one row through the normal move path, so Undo and the solve still apply. Hints
  are free and unlimited, and a reveal is counted per board (`HintLog`); the solve line then says
  "Solved with N hints." Hints are disabled once the square is solved.
- **Today's board.** `Daily.index_for(today, Factory.COUNT)` picks one board for the local date. Pressing
  "Today's board" saves the journey copy and plays the daily board on a copy of the state; the
  same button then reads "Back to my boards" and returns to the journey board. Previous and Next
  are paused while the daily board is open. A daily solve records the date and the streak
  (one missed day is forgiven). The label under the button reads "A new board is ready today."
  or "Today's board is solved." with the streak. A daily solve never unlocks journey boards and
  never counts toward badges.
- **Badges and the journey.** A journey solve calls `Milestones.record` once per board. Badges:
  First Ten (10), Quarter Hundred (25), Half Hundred (50), and Every Board (all 190). The badge line
  and the next-goal line sit under the heading, for example "9 more boards to the First Ten
  badge." Milestones are kept on this device only.
- **Unlocks are permanent (decided 2026-12-14; closes known gap G4).** A move that completes a
  board unlocks the next board. Undo of that move keeps the next board open and keeps the solve in
  the badge count: a player is never locked out or penalised for undoing. `tests/test_unlock_permanence.gd`
  pins this, and `tests/test_undo_fuzz.gd` still covers the other moves.

## Help sheet, Why? and the play-screen text budget (2026-12-14)

- **"?" on every play screen.** A 58 px button in the header, named "Help", opens the sheet. Close
  (or Escape) hides it and returns focus to "?". Source: `scripts/help_sheet.gd` (built once by
  `main.gd`); tests: `tests/test_help_sheet.gd`.
- **The sheet holds the rules.** This board's rule line, three numbered steps (tap a card; each
  column must read as its row; a square that reads the same across and down counts; Undo steps back),
  a key with one drawn mark per board state (filled row, gold diagonal, gold ring for the next
  row, "!" chip for a card that does not fit), and one line about Hint.
- **Why? explains the last hint.** It shows the hint's reason sentence (the row, its required
  letters and how many words fit) and pulses that row. It is valid only while the board is the one
  that hint was given for; after any move it says "Press Hint for a new explanation.", and before any
  hint it says "Press Hint first." Source: `hints.gd` returns a `why` field for reveals.
- **Text budget on the play screen.** The rules paragraph left the play screen. Board 1 shows one
  moment line, "Tap a card to fill the next row." (8 words at most); later boards show no instruction
  line. `tests/test_text_budget.gd` checks both. Status, progress and the board label stay as before.

## Events

The game collects no game-specific event-funnel analytics. Store reports provide installs and crashes; shared first-party telemetry provides monthly active device counts.
These are the checklist events, with where each one happens in code (names are for the team's

review, no user content is sent):

| Event | Where in code |
| --- | --- |
| First launch | `_ready()` finds no `user://word_square_studio_v1.json`, so `Progress.load_saved()` returns a fresh save |
| Level start | `_load_level()` (a journey move and Today's board rebuild the board here; Restart clears the entries in `_restart()`) |
| Level solve | `_choose()` when `Rules.complete()` first becomes true, then `_on_solved()` |
| Level quit | no quit hook; progress is written on every move by `_save()`, so the last move is kept |
| Hint | `_hint()`: a nudge, a reveal, or a mistake, decided by `HintLog.step()` |
| Daily play | `_enter_daily()` opens the board; `_on_solved()` calls `Daily.record_solve()` on a daily solve |

## 1. Positioning and emotional promise

A calm, confident word puzzle for competent adults: three or four common words stacked into a square
that reads the same across and down. The promise is a clean "it fits" moment, earned by the
player's own reasoning, never by a timer or a penalty. The look is the app icon brought in-game:
a royal purple field, cream letter tiles, and one gold diagonal that marks a finished square.

- **Three adjectives:** clear · regal · unhurried
- **Signature interaction:** the 3×3 letter board fills row by row as each word is chosen, and
  the solved square lights its diagonal in gold, the same diagonal as the icon.

No health, memory or cognition claims. No age-coded styling: the palette is chosen for the icon,
not for a "senior" look.

## 2. Color tokens

| Token | Hex | Use |
| --- | --- | --- |
| `bg` | `#3B1D6B` | Screen field (royal purple, icon midtone) |
| `surface` | `#2A1252` | Disabled button fill, deepest panel |
| `surface_alt` | `#4E2A86` | Empty board cells, the soft fill of Undo (the one tonal button) |
| `accent_hover` | `#F4C863` | Word-card hover (gold) |
| `accent_pressed` | `#D39B33` | Word-card pressed (gold) |
| `surface_hover` | `#5E36A0` | Hover fill of a plain button before the outline or quiet style replaces it |
| `text_disabled` | `#917EA2` | Disabled text and outline on the violet ground (ink at 45 % over `bg`); inactive controls are exempt from contrast |
| `ink` | `#FBF5E6` | Primary text on purple (cream) |
| `ink_muted` | `#DCCFF0` | Secondary text, empty cell outline |
| `tile` | `#FBF5E6` | Filled letter tile (icon cream) |
| `tile_edge` | `#D9CFB8` | Filled tile outline |
| `tile_ink` | `#2E1656` | Letters on cream tiles and gold tiles |
| `accent` | `#ECB84C` | Gold: primary buttons, solved diagonal, kicker |
| `accent_ink` | `#2E1656` | Text on gold |
| `success` | `#A8E6B8` | Completion particles (paired with the words "Square complete!") |
| `error` | `#FFB0A8` | Reserved for the conflict text cue (paired with words) |
| `focus` | `#FFE08A` | 3 px focus ring |
| `disabled_edge` | `#6F5A9A` | Border of disabled word cards |
| `board_plate` | `#2A1252` | The dark tray the board's cells are cut into (same hex as `surface`) |
| `well` | `#CDBFA0` | Empty cell: a cream well sunk into the tray (no letter) |
| `well_shade` | `#5E4A2A` | Heavier top lip of an empty well, so it reads as sunk |
| `active` | `#FFE08A` | Thick ring around the row to fill next (same hex as `focus`) |

**WCAG contrast ratios (computed):**

| Pair | Ratio | Required |
| --- | --- | --- |
| `ink` on `surface` | 14.77 : 1 | 4.5 |
| `ink` on `bg` | 12.27 : 1 | 4.5 |
| `ink` on `surface_alt` | 9.66 : 1 | 4.5 |
| `ink_muted` on `bg` | 9.04 : 1 | 4.5 |
| `tile_ink` on `tile` | 14.14 : 1 | 4.5 |
| `accent_ink` on `accent` | 8.44 : 1 | 4.5 |
| `error` on `surface` | 9.20 : 1 | 4.5 |
| `success` on `surface` | 11.23 : 1 | 4.5 |
| `focus` on `bg` | 10.34 : 1 | 3 (non-text) |

State is never color-only: a filled tile carries its letter, the solved diagonal is paired with
the status sentence "Square complete!", placed rows are listed as text, and the focus ring is a
border shape.

## 3. Typography

| Role | Size | Weight | Notes |
| --- | --- | --- | --- |
| Kicker | 16 px | regular | Gold, uppercase |
| Title | 28 px | regular | Screen headline |
| Body / instructions | 16 px | regular | Line height from theme |
| Heading (challenge) | 16 px | regular | |
| Button label | 19 px | regular | Buttons are 58 px tall |
| Toggle label | 17 px | regular | |
| Tile letter | 60 px on 3×3, 44 px on 4×4 | regular (default face) | Tiles are 104 × 104 px on 3×3 and 82 × 82 px on 4×4; letters are the largest type on screen |

Godot's default face is used for all text. No second family is needed for this prototype.

## 4. Spacing and layout

- **Base unit:** 8 px. Column rhythm 13 px; row gaps 8 px.
- **Safe margins:** 20 px left and right, 24 px top and bottom, inside a scroll container so the
  full stack is reachable on 320 px-tall content.
- **Board:** 3 × 3 grid with 104 px tiles (board 332 px), or 4 × 4 grid with 82 px tiles
  (board 358 px); 10 px gaps. Both sit in an 8 px tray: 348 px and 374 px, which fits the 374 px content width at 414 px. No tile is below 44 px.
- **Touch targets:** every button is 58 px tall (minimum 48 px). The motion toggle row is a full
  `CheckButton` row.

## 5. Components

- **Board tray:** a `board_plate` rounded panel (20 px radius, 8 px padding, 8 px shadow) holds the grid, so the board reads as an object.
- **Letter tile (board cell):** 104 × 104 px on 3 × 3, 82 × 82 px on 4 × 4 `Panel`, 14 px corner radius.
  - Filled: `tile` fill, `tile_edge` outline, 6 px soft shadow, `tile_ink` letter at 60 px (44 px on 4 × 4). Raised.
  - Empty: `well` fill, sunk into the tray with a 4 px `well_shade` top lip and 2 px sides; no letter. Not an outline.
  - Row to fill next: the same empty well with a 4 px `active` ring. The status line names the row ("Row 2 is next.").
  - Solved diagonal: `accent` fill, `accent_pressed` outline at 4 px (2 px elsewhere), so the diagonal is also a shape, not only gold.
  - Each cell has an accessibility name, for example "Row 2, column 3: E" or "Row 2, column 3: empty". The text list of rows is removed; the letters on the board are the record.
- **Word cards (choice buttons):** primary style, gold, `accent_ink` text. Up to six, one per
  card on the level, shown only while that card is still unplaced. Tap to place it in the next
  empty row. A decoy card (on some levels, one or two per level) is never needed and stays unused;
  the board is solved by any symmetric square made from placed cards.
- **The one filled group is the word cards** (gold, the input pad). No other button is filled.
- **Utility row, in this order: Undo, Hint, Restart (Restart last).** Undo is the one tonal button:
  `surface_alt` fill, 1 px `ink` edge, `ink` text, hover `#5E36A0`, pressed `surface`, disabled
  `text_disabled` edge. Hint and Restart are outlines: transparent, 2 px `ink_muted`-edged outline in
  `ink` text; hover gold outline and text; disabled `text_disabled` outline. Focus: 3 px `focus` ring.
- **Quiet navigation (Previous, Next, Today's board, Copy challenge):** no fill, no border, `ink`
  text; hover gold text; disabled `text_disabled`. Previous, Next and Today's board share one row
  directly under the utility row; Copy challenge sits below the Today's board note, above the switches. Next is
  quiet text in every state, so the gold cards remain the single primary group. At least 54 px tall.
- **Help line (board 1 only):** "Tap word cards in row order. Any square that reads the same across
  and down counts." Other boards show no help line.
- **Header:** the title, the rule sentence, the heading ("CHALLENGE n OF N • name") and one muted meta
  line (chapter, badges and next goal, joined with "•").
- **Guidance:** "n of n rows placed." (the progress count; the rule is stated once, in the intro).
- **Panels:** the screen field is a single `bg` rect; no nested cards.
- **Status banner:** plain text under the word cards. Neutral state is empty; errors, the next-row
  hint and the solved line ("Rows and columns spell the same words. Square complete.") show when they apply.
- **Motion toggle:** `CheckButton` labelled "Reduce motion" in the controls area, saved to
  `user://settings.json`.

## 6. States

- **Idle:** all tiles cream or empty; word cards gold; no diagonal.
- **Selected (word card tapped):** press dip (90 ms); the next empty row fills and its tiles pop.
- **Related / peer highlight:** none; a word already used is hidden, not dimmed, so no row
  duplicates appear.
- **Conflict / invalid:** the board shakes once and the status text stays, so the cue is motion
  plus words.
- **Completed group:** a placed row pops; the whole board sweeps in reading order on solve.
- **Solved:** the diagonal (cells 1, 5, 9) turns gold, the status says "Square complete!",
  and a restrained burst of ≤22 pieces plays once.
- **Disabled:** Next is disabled until the level is solved; Previous on level 1; Undo when no
  history.

## 7. Motion system

Timings come from the shared `motion.gd` module and are not changed.

| Name | Trigger | Duration | Easing | Property |
| --- | --- | --- | --- | --- |
| Press | Word card tapped | 90 ms | back, ease-out | `offset_transform_scale` 0.92 → 1 |
| Pop | Row placed (each of its 3 tiles) | 180 ms | back, ease-out | `offset_transform_scale` 1.16/0.90 → 1 |
| Shake | Rejected input | 260 ms | sine, ease-in-out | `offset_transform_position` x, damped |
| Stagger in | Level load and Restart | 16 ms stagger, 220 ms each | back / cubic | scale, position, alpha |
| Sweep | Solved (all 9 cells, reading order) | 35 ms stagger, 260 ms | sine / back | scale 1.08 → 1 and `self_modulate` glow |
| Slide | Next / Previous | 280 ms | cubic, ease-out | board `offset_transform_position` x ±48, alpha |
| Celebrate | Solved | ≤1100 ms, ≤22 pieces | cubic, ease-out | position, rotation, alpha; freed afterwards |

**Signature moment:** the solved square. The board sweeps as one wave, the diagonal turns gold,
and a short burst of cream and gold pieces leaves the centre of the board. It ends on the rest
state. The burst never repeats and never flashes.

## 8. Reduced motion

When "Reduce motion" is on, every call in `motion.gd` applies the final state at once:

- placement, shake, stagger, slide and sweep are instant;
- the celebration burst is omitted;
- the gold diagonal and "Square complete!" text still appear, because they are state, not motion;
- nothing flashes at any setting.

The setting is read on launch and written when toggled.

## 9. Haptics and accessibility

- **Haptics:** light patterns for tap, place, mistakes and solve, each switchable with Vibration; see § Sound and haptics.
  offers it, with the feature off under reduced motion.
- **Sound:** none.
- **Accessibility checklist:**
  - every tile letter is 60 px (3 × 3) or 44 px (4 × 4) and high-contrast; nothing is below 16 px;
  - word cards and buttons are 58 px tall and reachable by keyboard focus (3 px ring);
  - each cell has an accessibility name with its row, column and letter;
  - no colour-only cue; the diagonal is paired with text;
  - Reduce motion is visible in the controls, not buried;
  - no timers, no penalties.
  Real device audits with adults 40+ and VoiceOver/TalkBack are still required; headless CI
  does not validate taste or legibility.

## 10. Icon and screenshots

- **Icon:** royal purple field, three cream tiles with dark purple letters, the gold diagonal
  (A, U, N) as the only warm accent. Keep the icon and in-game palette in the same family.
- **Screenshots:** the initial board (empty cells visible), a board with one row placed, the
  solved square with the gold diagonal, and the Reduce motion toggle. Capture on a real phone
  before any store submission.

## QA checklist

1. All 9 grid cells are visible and on screen after the intro (asserted in `tests/test_motion.gd`).
2. Reduce motion on: placement leaves every cell at rest scale with no running tweens.
3. Reduce motion off: after 0.6 s every cell returns to rest.
4. Solve: diagonal cells 1, 5, 9 are gold; off-diagonal stay cream; celebration pieces are freed.
5. Each tile letter reads at 60 px (3 × 3) or 44 px (4 × 4) on a 414 × 896 screen; no clipped letters.
6. Every control keeps a 58 px target and a visible focus ring with keyboard navigation.
7. The palette matches the icon in the store listing and on the launcher.
8. Rules, levels, solutions and save semantics are unchanged (test_rules, test_progress pass).
9. "?" is at least 44 px, named "Help", opens the sheet, explains every board mark, and Close or Escape returns focus to "?" (`test_help_sheet`).
10. Why? explains the last hint for the same board and asks for a new hint after a move (`test_help_sheet`).
11. With the sheet closed, the rules paragraph is off the play screen and board 1's line is at most 8 words (`test_text_budget`).
12. A solved square is not colour-only: diagonal tiles have a 4 px border and a gold fill, others 2 px, and the status says "Square complete." (`test_solve_cue`).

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
