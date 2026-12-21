# Star Atlas — visual and motion system (v0.2, upgrade)

> **Telemetry:** Configured native releases send minimal first-party usage statistics (such as app opens, sessions and active days) to count monthly active devices (a proxy for MAU). Collection is on by default with a Settings off switch; builds without telemetry configuration, Web exports and forks send nothing. No user content is sent. See [Game Foundry telemetry policy](../../docs/TELEMETRY.md).

## 1. Positioning and emotional promise

Star Atlas is a quiet night-sky chart. Each round is a small constellation to map: one star per row, column and lettered region, none touching, on a board of 5 to 8 squares a side. The promise is calm, deliberate satisfaction. The sky is dark and steady; the gold stars are the only things that glow. This is a logic playtest for competent adults, not a treatment or training claim.

**Three adjectives:** nocturnal · steady · luminous.

**Signature interaction:** a tap places a star that settles with a small overshoot and then keeps a slow, gentle twinkle, so the player can see at a glance which stars are placed. Region boundaries are drawn as thick gold lines, so the lettered regions read as map borders rather than as tiny letters alone.

## 2. Color tokens

| Token | Hex | Use |
| --- | --- | --- |
| `bg` | `#0E1638` | Sky base; background gradient runs `#1E2A5E` (top) to `#0A0F2C` (bottom) |
| `surface` | `#1C2A5C` | Board cells (region tints vary slightly around this value) |
| `surface_alt` | `#26366B` | Secondary buttons, cell hover |
| `surface_hover` | `#30437F` | Hover fill of secondary buttons |
| `tonal` | `#2E4280` | Undo: the one soft-filled action below the board (ink text on it 8.4 : 1) |
| `ink` | `#F4F1E6` | Headline, body, status, labels (warm white, not pure white) |
| `ink_muted` | `#B9C2E0` | Helper text, meta line, navigation text, secondary outlines, dots |
| `accent` | `#F5D27A` | Pale-gold stars, region outlines, primary button fill, kicker |
| `accent_ink` | `#0A0F2C` | Text on gold buttons |
| `success` | `#9FE3B5` | Solved status text (always with the word "stars") |
| `error` | `#FF9B8A` | Conflict status text (always with the explanation) |
| `focus` | `#9CC3FF` | Keyboard focus ring, 3 px |

Region tints for cells (subtle, all close to `surface`), cycled by region letter, A first: `#1C2A5C`, `#213166`, `#18244F`, `#26366B`, `#1F2D5E`. Region letters follow reading order of each region's first square (the region met first, top-left to bottom-right, is A); the same letter is used on the board, in hint text and in accessibility names (`Rules.region_letter`).

**Contrast (WCAG 2.x, computed):**
- `ink` on `surface`: **12.1:1** (`ink` on `surface_alt` 10.2:1, on `bg` 15.6:1)
- `accent_ink` on `accent`: **12.9:1**
- `error` on `surface`: **6.7:1** (on `bg` 8.7:1)
- `success` on `surface`: **9.2:1**
- `ink_muted` on `surface`: **7.7:1**
- `focus` on `surface`: **7.6:1**

**State is never color-only.** A star is a drawn five-point shape; a dot is a drawn circle; a region is identified by its thick gold outline (the letter names it once, in the region's first square); conflict and solved are stated in text; the focus ring is a border, not only a tint.

## 3. Typography scale

| Role | Face | Size (px) | Weight |
| --- | --- | --- | --- |
| Kicker (`STAR ATLAS / ...`) | system sans | 12 | bold, letter-spaced by caps |
| Title (`Stars. A little order.`) | serif (Georgia, fallback system serif) | 27 | bold |
| Body / instructions | system sans | 15 | regular |
| Heading (`ROUND n OF N`, N = board count) | system sans | 16 | semibold |
| Status / progress | system sans | 15 | semibold |
| Buttons | system sans | 16 | semibold |
| Cell region letter (one per region) | system sans | 18 | regular, `ink` (top-left of the region's first square) |
| Helper / footer | system sans | 13 | regular |

Scale is set with theme overrides on the existing nodes. Text reflows; it never clips at 414 px width.

## 4. Spacing and layout

- Base unit **6 px**; side margin **18 px**; vertical rhythm **12 px** between blocks.
- Board: n × n cells (n = 5 to 8), centred. Cell size = the largest that fits a 380 px board, capped at 64 px: 5×5 uses 64 px cells with 6 px gaps (344 px); 6×6 uses 58 px with 6 px gaps (378 px); 7×7 uses 50 px with 4 px gaps; 8×8 uses 44 px with 4 px gaps (380 px). Cell touch target is the cell size (min 44 px).
- Controls: 54 px tall buttons, 8 px gap in a row.
- Reference size 414 x 896. The screen scrolls on short heights; nothing essential is shrunk.

## 5. Components

- **Board cell (Button):** fill = region tint, 1 px `#2D3D7A` border, 10 px corner radius. Normal / hover (`surface_alt`) / pressed (`#16214A`) / focus (3 px `focus` border) / disabled-not-used. Children: a star or dot drawn by `StarMark` (mouse ignored). The region letter (18 px, never smaller) is printed once per region, inset about 6 px from the top-left corner of that region's first square in reading order, clear of the gold wall lines (`_region_letter` in `scripts/main.gd`); no other square carries a letter. Each cell's accessibility name still states its region letter.
- **Star mark:** five-point polygon, outer radius 0.32 of the cell, inner radius 0.42 of outer, fill `accent`. Dot: circle radius 6 px in `ink_muted`.
- **Region outlines:** one overlay drawn above the cells. Regions are told apart by these borders and by the subtle tint, so they stay distinct in grayscale. Thick 4 px `accent` lines on every boundary between cells of different regions, and on the outer board edge. Walls run through the gaps between cells and reach half a gap plus half the line width past each corner, so walls meet and close at every corner with no notch.
- **Primary button** ("Next puzzle", only once the round is solved): fill `accent`, text `accent_ink`; hover lightens 6 %; pressed darkens 8 %; focus ring `focus`; disabled = 40 % opacity.
- **Undo (tonal):** `tonal` fill with a 1 px `ink_muted` edge and `ink` text, the same size as the others; the one soft-filled button under the board, so it reads heavier than the outlines in grayscale. Hover lightens 6 %, pressed darkens 8 %.
- **Secondary button** (Hint, Restart): no fill at rest, a 2 px `ink_muted` outline, text `ink`; hover fills `surface_alt`; pressed `#16214A`; focus ring; disabled = `ink_muted` outline at 50 % and text at 45 %.
- **Navigation** (Previous, Next puzzle, Today's board): a quiet text row in a wrapping container, no fill or border, `ink_muted` text; disabled = `ink_muted` at 50 %, no fill. Next takes the primary style only after a solve. Atlas and Copy challenge sit in a second quiet text row under it, never bordered buttons.
- **Layout order:** headline and rules once; the meta line; the first-board coach line (journey board 1 only); progress count ("N of M stars placed") and one status line that is empty while nothing is wrong; the board (the main action, so no filled button before a solve); the action row in this order (Undo tonal, Hint and Restart outlined, Restart last); the navigation row (Previous, Next puzzle, Today's board); today's status; the quiet extras row (Atlas, Copy challenge); Reduce motion; the Sound and Vibration switches; the footer ("No countdown, ads, or score penalty.").
- **Meta line:** one muted line under the headline: "Chapter 1 of 10 · name  •  badge goal" (journey) or the badge goal alone (today's board). Badge and goal text are part of this one line.
- **Toggle:** "Reduce motion" `CheckButton` in the controls area, 48 px tall, text `ink`.
- **Panel / status banner:** status text line under the board; no filled box, so it does not compete with the sky.

## 6. States

- **Idle:** navy cell, no mark.
- **Selected / just tapped:** press dip (see motion), focus ring if keyboard.
- **Star placed:** gold five-point star, gentle twinkle (off with reduce motion).
- **Dot (marked no-star):** small `ink_muted` dot.
- **Related / completed group:** when a region receives its single star, its cells glow briefly (sweep).
- **Conflict:** placed star violates the rules: the cell shakes, the first clashing pair (row, then column, region, touch) each get a dashed `error` ring (10 dashes, 2 px, radius 0.42 of the cell; a shape, so it reads in grayscale), their accessibility names end in "clashing", and the status names the clash exactly ("Two stars share row 2.", "Two stars share region C.", "Two stars touch (row 3, column 2 and row 4, column 3)."). `Rules.first_clash()` is pure and tested.
- **Solved:** status reads "N stars, one per row, column and region. Beautiful." in `success`; all cells sweep once; a short burst of soft tiles; and the board's **constellation** appears: gold lines join the stars in a fixed nearest-neighbour chain (`scripts/constellation.gd`, start at the lowest square), 2 px `accent` at 70 % over a 6 px 15 % glow, drawn one segment per 120 ms (instant with Reduce motion, and on reopening a solved board). Undo or Restart removes it.

## 7. Motion system

| Name | Trigger | Duration | Easing | Property |
| --- | --- | --- | --- | --- |
| press | tap on any cell | 90 ms | back-out | cell `offset_transform_scale` 0.92 → 1 |
| pop | a value changes (star, dot, clear) | 180 ms | back-out | cell scale 1.16 x / 0.90 y → 1 |
| shake | placed star conflicts | 260 ms | sine in-out | cell `offset_transform_position` x, damped |
| stagger_in | level load / restart | 16 ms step (cap 420 ms), 220 ms each | cubic / back-out | scale 0.86 → 1, y +10 → 0, alpha |
| sweep | a region becomes complete, and on solve | 35 ms step, 260 ms each | sine out | scale 1.08 → 1, `self_modulate` to gold-white and back |
| slide_swap | next / previous level, after state applied | 280 ms | cubic out | board x ±48 → 0, alpha |
| celebrate | solved | ≤ 1100 ms, 22 pieces | cubic out | position, rotation, alpha, then freed |
| constellation | the solving move | 120 ms per segment | ease out | line length, segment by segment (instant under reduce motion) |
| coach fade | coach line text changes | 200 ms | linear | label alpha 0 → 1 (instant under reduce motion) |
| twinkle (signature) | a star is placed | 1400 ms half-cycle, looping | sine in-out | star mark `scale` 1 → 1.07 → 1 |

Game state updates first; every animation only follows. Twinkle is the one loop, kept small (7 %) and slow.

## 8. Reduced motion

A visible "Reduce motion" toggle in the controls area; persisted to `user://settings.json` as `{"reduced_motion": bool}`.

- Every motion call becomes instant: the final rest value is applied synchronously.
- Twinkle is not started; star marks stay still.
- Celebration is omitted (no pieces); the solved status text still appears.
- No flashing anywhere. The sweep glow is a single tint change, not a blink, and it is replaced by an instant tint under reduce motion.

## 9. Haptics, accessibility, icon and screenshots

- **Haptics:** light patterns for tap, place, mistakes and solve, each switchable with Vibration; see § Sound and haptics.
- **Accessibility checklist:** cell accessibility names state row, column, region and star/dot/empty; cells 44 px or larger; focus ring on all controls; status always in words; contrast ratios above; reduce-motion toggle; no timers.
- **Icon:** deep navy night sky gradient, pale-gold stars, thick gold region outlines around cell groups. The in-game palette uses the same navy and gold family; the in-game outlines are thicker than the icon's to read at phone size.
- **Screenshots:** capture a 5x5 board mid-play with two stars placed and one region swept, and a solved board. Real device capture still pending.

## 10. QA checklist

1. Stars draw as five-point shapes; no `★` glyph remains in any cell.
2. Region outlines appear on every boundary between different regions, and on the board edge.
3. Every motion tween ends at its rest value (scale 1, position 0, alpha 1) within its duration.
4. With reduce motion on: no tweens are running on cells; no twinkle loop exists.
5. Tap during an animation still changes state immediately.
6. Conflict shake fires only when a placed star breaks the rules, and the status text names it.
7. Layout fits 414 x 896 and scrolls on short heights; no clipped labels at larger text.
8. Keyboard focus ring visible on every control.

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

Star Atlas gives an adult who likes quiet logic a calm, honest constellation to map, with one fair answer, no timer and no hidden solution, for adults 40+ (primary band to test: 50–64, unverified).

## Core loop

```
read the board: 5 to 8 squares a side, letters mark the regions
        |
        v
decide: which row, column and region can take a star without touching one?
        |
        v
act: tap a square (Star -> Dot -> Blank), or Hint, Undo, Restart
        |
        v
feedback: a clashing star shakes and the status line names the clash;
          a region that gets its star sweeps gold; a placed star twinkles
        |
        v
solve: one star per row, column and region, none touching  --> sweep, celebration
        |
        v
next: Next puzzle (journey), or Today's board (one shared board a day)
```

## Level plan

One hundred authored boards, read from `scripts/level_factory.gd` (round N = 100, see `tools/levelgen/star-atlas.py`). The only rules are one star per row, column and region, and no touching, and they never change. Each board has exactly one solution (checked by `tests/test_levels.gd`).

| Boards | Size | Smallest region (cells) | Largest region (cells) | What is new |
| --- | --- | --- | --- | --- |
| 1–18 | 5×5 | 2 | 9 | Board 1 is the bare board (no idea beyond its size). Two originals (North Lights, Driftwood) sit in this band. |
| 19–50 | 6×6 | 2 | 11 | 6×6 first appears at board 19. |
| 51–80 | 7×7 | 3 | 19 | 7×7 first appears at board 51; no 2-square regions from here. |
| 81–100 | 8×8 | 3 | 25 | 8×8 first appears at board 81 (the largest board). A 9×9 board is not used: 9 cells a side in the 378 pt board width gives cells of at most 42 pt even with no gaps, below the 44 pt touch target. |

**Ideas.** An idea is a board size or a shape a region has. `ideas_in()` in `scripts/level_plan.gd` reads each board's ideas from its data alone (the generator's `ideas()` mirrors it). `IDEA_NAMES` gives the plain description of each tag.

| Board | Idea arrives | Plain description |
| --- | --- | --- |
| 1 | size5 | the 5×5 board, the core rule alone |
| 2 | tiny | a region of two squares |
| 10 | edge | a region lying only along the outer border |
| 19 | size6 | the 6×6 board |
| 29 | bar | a straight region of three or more squares in one row or column |
| 40 | l_shape | an L-shaped region of three squares |
| 51 | size7 | the 7×7 board |
| 60 | inland | a region that does not touch the border |
| 70 | large | a region of at least twice the board's side in squares |
| 81 | size8 | the 8×8 board |
| 90 | t_shape | a T-shaped region of four squares |

- **Rules checked by `tests/test_level_plan.gd`:** board 1 has the fewest ideas; each board adds at most one idea not seen before; the gap between arrivals is at most 12 (largest gap here: 11, boards 29 to 40, 40 to 51, 70 to 81); the last arrival (board 90) is at or after board 88; every idea has a name. The test also checks that the two boards after each arrival use that idea again.
- **Introduce → test → combine:** each idea arrives on an easy board of its band, the next two boards use it again (test), and from board 10 on, 85 boards combine two or more of the non-size ideas.
- **Unused idea:** `block` (a 2×2 region) is named in `IDEA_NAMES` but not in the plan, so no board uses it.
- **Difficulty score:** the number of search nodes a row-by-row solver visits over the whole board (each legal star placement tried, one star per row, column and region, no touching; no early stop). It is a pure function of the board. `tools/levelgen/star-atlas.py` `difficulty()` and `tests/test_breathers.gd` compute the same count. It is measured solver effort, not a played-time measure.
- **Floor:** board 1 is the bare 5×5 board with score 23. Generated boards score at least 23, so board 1 is among the three easiest. The originals (scores 26 and 34) are the only exceptions and are not below 23.
- **Breathers:** boards 9, 18, 27, 36, 45, 54, 63, 72, 81, 90 and 99. Each scores below the mean of the four boards before it and below the board after it. Scores at the breathers: 9 = 23 (before-mean 30.5, after 34), 18 = 23 (34.8, 40), 27 = 37 (58.2, 67), 36 = 36 (82.2, 91), 45 = 35 (108.0, 121), 54 = 63 (114.5, 181), 63 = 64 (223.2, 271), 72 = 24 (352.2, 404), 81 = 91 (520.2, 300), 90 = 57 (626.2, 876), 99 = 76 (1522.5, 2297). `tests/test_breathers.gd` checks board 1 is among the 3 easiest and a breather exists in each window 8–10, 17–19, …, 98–100 (eleven windows).
- **Schedule and order:** `schedule()` in the generator places boards 1 to 100 in one pass: at arrival boards it chooses from boards that add exactly the planned idea, at other boards it uses only ideas already seen, breathers take the easiest eligible board of their band, and the rest follow a difficulty ramp within their band. `verify()` asserts the plan, the breathers and the uniqueness rules, so `--write` fails if any rule breaks.
- **Reorder note:** this changed which board sits at each number, and board 1 is no longer North Lights. Saved progress and badges keyed by board number now point at different boards for anyone who played an earlier build.
- **Names:** 100 names for the 98 generated boards, plus North Lights and Driftwood. All distinct (checked by `verify()` and `tests/test_levels.gd`), 8 to 13 characters, drawn from sky, water and weather words.

## Content runway

Estimates only; no solve time has been measured in play.

| Board size | Boards | Estimated minutes per board (unmeasured) | Subtotal |
| --- | --- | --- | --- |
| 5×5 | 18 | 3 | 54 min |
| 6×6 | 32 | 5 | 160 min |
| 7×7 | 30 | 7 | 210 min |
| 8×8 | 20 | 9 | 180 min |
| **Total** | **100** | | **604 min ≈ 10.1 hours** |

The checklist target (L7) is 10 hours for a player who plays 15 minutes a day, which is 600 minutes. **The runway meets it:** 604 minutes at these estimates. At 15 minutes a day, the 100 boards last about 40 days. Today's board draws from the same 100, so it adds no new content.

## First board coach

On journey board 1 a first-time player sees one gold line above the board (`scripts/coach.gd`, saved in `user://coach.json`): "Tap any square to place a star." → after a tapped star, "Tap a star again to make it a dot: a note that no star goes there." → after that star becomes a dot, "One star in every row, column and region. Stars never touch." Only real taps advance it (Hint reveals do not). Solving board 1 by any route ends it for good. It never shows on today's board, on other boards, or for a player whose save has already unlocked board 2.

## Atlas

The **Atlas** button (beside Copy challenge) opens a full-screen panel (`scripts/atlas_panel.gd`): ten chapters, each with "n of 10 mapped" and its ten rounds as 56 px buttons. Rounds reached are enabled; a solved round carries a small drawn gold star; the current round has a gold border; locked rounds are shown but disabled. Choosing a round loads it and saves, like Previous and Next. Disabled on today's board. Close returns focus to the Atlas button.

## Hints, daily board and badges

- **Hints** (`scripts/hints.gd`, `scripts/hint_log.gd`, `scripts/deduce.gd`): a two-press hint. The first press names the next step without changing the board: a wrong star or a dot on a solution square is pointed out first; otherwise, when the rules force a star from the player's correct stars and dots ("Row 4 has only one square left that can hold a star."), that reason is named and its row, column or region highlighted; otherwise the region with the fewest squares that can still hold its star is highlighted and named.
- **Deduction trace (G3):** `scripts/deduce.gd` applies three sound rules (a row, column or region with one candidate left; a region confined to one row or column; a square that every remaining candidate of a unit touches). `tests/test_deduce.gd` checks every step on all 100 boards against the unique solution (no unsound step) and that these rules alone finish **28 of 100** boards (5×5 10, 6×6 10, 7×7 7, 8×8 1), asserted as a floor. The other 72 need deeper reasoning than these three rules; uniqueness is still checked by the exhaustive solver. The second press on the same board places that one star through `_set_entry`, so Undo removes it. Hint is disabled once the board is solved. Reveals are counted per board on this device and shown as "Solved with N hints." Journey hints use the board number as their key; daily hints use `Daily.level_key(today)`.
- **Today's board** (`scripts/daily.gd`, `scripts/main.gd` `_toggle_daily`): one board per local date, `Daily.index_for(today, 100)`. Pressing it copies the journey state, plays the daily board in that copy, and disables Previous and Next. The saved journey, its position and its unlocked boards are never written while the daily board is open. **Back to my boards** returns to the journey board. The label under the button shows `Daily.status_text`, refreshed after each solve. A solve calls `Daily.record_solve`; the streak forgives one missed day.
- **Badges and next goal** (`scripts/milestones.gd`): each journey solve calls `Milestones.record(board number, 100)`, and a new milestone line is added to the solve message. The meta line under the heading (section 5) shows the badges earned and the next goal, joined by "  •  ". Badges come at 10 (First Ten), 25 (Quarter Hundred), 50 (Half Hundred) and at all 100 boards (Every Board). Daily solves do not count toward badges.
- **Known gap (G4):** Undo after the move that solves a journey board restores the board, but not the unlocked count, so the next board stays unlocked. Undo restores the board in every other case. `tests/test_undo_fuzz.gd` starts each random board with at most n−2 correct stars, so its 1,000 taps never complete a board and do not reach this case. Not changed here.

## Content pipeline (L8)

`python3 tools/levelgen/star-atlas.py --fresh SEED [--count 20]` makes new one-star boards from SEED, sizes 5, 6, 7 and 8 in turn, with the same builder and checks as shipped boards: connected regions of the minimum size, exactly one solution, no symmetric duplicate of a shipped board, unique titles. It never writes into `games/`; `--out PATH` writes the boards as JSON to a path you give. Result line, seed 20261201: `FRESH star-atlas seed=20261201 made=20 verified=20 shipped_duplicates=0 seconds=0.3`. Fresh titles pair the first and second words of the existing names, so no new hand-written content is needed.

## Events

The game collects no game-specific event-funnel analytics. Store reports provide installs and crashes; shared first-party telemetry provides monthly active device counts. The events below are named by the checklist (E2); the game does not send any of them.

| Event | Where it happens in code |
| --- | --- |
| First launch | `main.gd` `_ready()`: the save file is absent, so `Progress.load_saved()` returns a fresh state. |
| Level start | `main.gd` `_load_level()`, called on launch, Previous, Next, Today's board and Back to my boards. |
| Level solve | `main.gd` `_set_entry()` calls `_on_solved()` once per solve; the solved branch of `_refresh()` shows it. |
| Level quit | No hook. The app has no quit handler, and Previous and Next change the board without a separate quit event. |
| Hint | `main.gd` `_hint()`, with the `HintLog.step()` result: nudge, reveal or mistake. |
| Daily play | `main.gd` `_enter_daily()` (start) and the daily branch of `_on_solved()` (solve, `Daily.record_solve`). |
