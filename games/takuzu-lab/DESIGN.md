# Takuzu Lab — game design spec

> **Telemetry:** Configured native releases send minimal first-party usage statistics (such as app opens, sessions and active days) to count monthly active devices (a proxy for MAU). Collection is on by default with a Settings off switch; builds without telemetry configuration, Web exports and forks send nothing. No user content is sent. See [Game Foundry telemetry policy](../../docs/TELEMETRY.md).

Scope: in-game design for the 4×4 / 6×6 binary logic board. Rules and the daily and free-play generators are unchanged. The build adds 120 fixed boards (boards 1–12 at 4×4, 13–120 at 6×6) with Previous and Next level controls. Save format version stays 1; it adds a `level` mode and a `level` field.

## 1. Positioning & emotional promise

A quiet, tactile logic board for a player who wants to think without a clock. Every tap is a deliberate, reversible choice, and every settled token confirms it. Takuzu Lab is a reference build; it is not a validated product.

- Three adjectives: **calm, tactile, exact**.
- Signature interaction: a tap cycles a cell blank → dark → coral and the new token *settles* with a small squash-and-stretch, so the placement is felt as well as seen.

## 2. Color tokens

Derived from `icon.png` (slate field, cream tiles, coral and dark-slate tokens).

| Token | Hex | Use |
|---|---|---|
| `bg` | #2F4858 | Full-screen slate field (sampled from icon mid-tone) |
| `surface` | #EFEADF | Board panel (icon cream) |
| `surface_alt` | #E2DACA | Editable cell tile; secondary button fill |
| `surface_hover` | #F7F3EA | Editable cell hover |
| `surface_pressed` | #CFC4AE | Cell / button pressed; board panel border |
| `button_hover` | #F3EEE3 | Secondary button hover |
| `given_tile` | #D5CBB8 | Fixed-clue tile (darker cream, ink 8.79 : 1) |
| `tile_border` | #BFB39A | 1 px tile outline |
| `ink` | #1C2D3A | Text on cream; fixed-clue tile border (3 px) |
| `ink_muted` | #4A5B66 | Captions and helper text on cream |
| `ink_on_bg` | #EFEADF | Title and helper text on slate |
| `bg_muted` | #B7C3CB | Footnote text on slate |
| `accent` | #EA6854 | Token value 1, the solid disc (coral); primary button fill |
| `accent_ink` | #14212B | Label on `accent` (buttons; the disc has no text) |
| `accent_soft` | #F6B8A6 | Completed row/column sweep glow (ink 8.30 : 1) |
| `success` | #2E6B57 | Solved status text (paired with the word "Complete") |
| `error` | #A33A2C | Contradiction status text (paired with the word "Contradiction") |
| `focus` | #EFEADF | 3 px focus ring on slate; 3 px `ink` ring on cream |
| `nav_disabled` | #8A9BA8 | Disabled Previous / Next level text on `bg` (3.35 : 1) |

Contrast (WCAG 2.x, computed):

- `ink` on `surface`: **11.78 : 1**
- `ink_muted` on `surface`: **5.88 : 1**
- `ink` on `surface_alt`: **10.17 : 1**
- `ink` on `given_tile`: **8.79 : 1**
- `accent_ink` on `accent`: **5.15 : 1**
- `error` on `surface`: **5.47 : 1**
- `success` on `surface`: **5.21 : 1**
- `ink_on_bg` on `bg`: **8.00 : 1**
- `ink_muted` (light, #B7C3CB) on `bg`: **5.34 : 1**

State is never color-only: the two values are two shapes, a solid **disc** (1) and an open **ring** (0), so they differ by shape as well as colour; a fixed clue has a 3 px `ink` tile border plus the darker tile; a contradiction has text and a shake; a complete line has a glow plus the status word.

Token shapes and colours: value 0 is an open ring of `bg` (#2F4858, 6 px stroke) on the cream tile (6.91 : 1 on `surface_alt`, 5.97 : 1 on `given_tile`); value 1 is a solid `accent` disc (coral, 2.29 : 1 on `surface_alt`, 1.98 : 1 on `given_tile`). The disc is below the 3 : 1 non-text guideline; the shape difference carries the state, and the coral token is unchanged from the earlier build (open item). The words "ring" and "disc" name them in copy, and the accessibility names keep "zero" and "one".

## 3. Typography scale

Default Godot UI font (no bundled font yet), regular weight.

| Role | Size (px) | Weight | Notes |
|---|---|---|---|
| Header title (`Takuzu Lab`, with the round "?" button at its right) | 25 | regular | `ink_on_bg` |
| Title | 25 | regular | `ink_on_bg` |
| Heading / puzzle line, chapter line, badge line | 16 | regular | `ink` / `ink_muted` on `surface` |
| Body (rules), status, footer | 16 | regular | 16 px is the floor (`tests/test_text_size.gd`) |
| Button label | 16 | regular | `ink` on `surface_alt`; `accent_ink` on `accent` for the primary button |
| Hint and status text | 16 | regular | `ink` or `ink_muted`; the board has no text, only shapes |

## 4. Spacing & layout

- Base unit: **8 px**. Used grid gaps: 6 px (board), 7 px (action rows), 17 px (column rhythm).
- Screen margin: 18 px sides, 28 px top and bottom. Content column min width 344 px fits 414 px portrait with margins; the 6×6 board (324 px) fits the panel's 10 px padding.
- Minimum touch target: **48 px**. 4×4 cells are 74 px; 6×6 cells are 49 px (≥ 48 px).
- Board sits in a cream `surface` panel with 16 px padding and 16 px corner radius.
- Layout is portrait 414×896. Landscape is not optimised for this build.

## 5. Components

- **Board panel:** cream `surface`, 16 px radius, 10 px padding, 1 px `#D5CBB8` border, shadow 6 px.
- **Board cell (editable):** cream `surface` tile, 9 px radius. Empty shows no token. A placed value shows a circular token (diameter 70% of the cell, centred).
  - Value 1: solid coral disc (`accent`), no digit.
  - Value 0: open ring (`bg` stroke, 6 px), no digit.
  - normal: as above. hover: tile tint `#F7F3EA`. pressed: token scale 0.92 (motion `press`). focus: 3 px `ink` ring. disabled: n/a for editable cells.
- **Clue cell (given):** tile `given_tile` with a 3 px `ink` tile border, the same token shapes inside. Always `disabled` (not focusable for input, still read by screen readers as "Fixed clue").
- **Controls / action row (order Undo, Redo, Hint, Restart):** `Undo` is the one tonal button: `surface_alt` fill, 1 px `ink` border, `ink` label (10.17:1), 48 px tall, focus 3 px `ink` ring. `Redo`, `Hint` and `Restart` are secondary outline buttons: no fill at rest, a 2 px `bg_muted` outline, `ink_on_bg` label, 12 px radius, 48 px tall.
  - normal: 2 px `bg_muted` outline. hover: 2 px `ink_on_bg` outline. pressed: 3 px `ink_on_bg` outline. focus: 3 px `ink_on_bg` ring. disabled: 1 px outline at 50%, label `bg_muted`.
- **Board choice (Today / Small board / Large board):** one quiet text row, no frame and no fill. The current board is bold `ink_on_bg` text with a 3 px `ink_on_bg` underline bar; the others are regular `bg_muted` text (5.34:1). The bar and weight carry the choice, not colour.
- **Navigation (Previous level / Next level):** quiet text row, no fill or border, `bg_muted` text. Disabled uses `nav_disabled` `#8A9BA8` (3.35:1 on `bg`, non-text 3:1 met), with no outline, so it reads as unavailable without near-invisibility.
- **Board panel meta:** on today's board the date line ("Today's board · 30 Nov") is `ink_muted` meta text, not a headline. The chapter and badge goal share one `ink_muted` line below it (journey boards: chapter first).
- **Help:** the play screen has no rule text. A round "?" button (48 px, label "Help") in the header opens the help sheet (`scripts/help_sheet.gd`): the rules in three drawn steps, a key for every mark (ring, disc, fixed clue, conflict, hint highlight, chapter pips), "Why?" for the last hint on this board, and "Saves on this device, plays offline, no timer." Close, or a tap on the dimmed area, returns focus to the "?" button.
- **Primary:** the board tokens are the main action (no input pad), so no button is filled.
- **Reduce-motion toggle:** `CheckButton` labelled "Reduce motion", `ink_on_bg` text, in the actions area.
- **Panels:** cream `surface` with 16 px radius and a 1 px `#D5CBB8` border plus `shadow_size` 6 px, `shadow_color` `#0F1A22` at 35%.
- **Chapter pips** (`scripts/chapter_pips.gd`, journey only): one 12 px mark per board of the chapter, 22 px apart, in `ink` under the chapter line. Solved = filled disc, not solved = 2 px ring, board on screen = an extra outer ring; shape carries the state. Not a touch target; spoken as "Chapter progress: n of 10 boards solved."
- **Journey button:** inside the journey it reads "Next level". From the daily board or free play it reads "Continue journey" and opens the first board not yet solved (`scripts/journey.gd`, read from the badges file; no new save file).
- **Status banner:** text line under the board. Neutral: empty (the rules are already on screen). Solved: `success` with "Complete." Contradiction: `error` with the named broken rule (`scripts/conflicts.gd`, for example "Contradiction: Row 1 has three rings in a row."), or the fallback "Contradiction: this board cannot be completed."

## 6. States

- **Idle:** all editable tiles `surface`, no token.
- **Selected (focused cell):** 3 px `ink` ring, tile unchanged.
- **Related / peer highlight:** not used in this build (no peer highlight is shipped).
- **Conflict:** the placed cell shakes. The status line names the first broken rule in words ("Contradiction: Row 2 has three discs in a row.", "… has more than three rings.", "… Row 1 and Row 4 are the same.") and the squares that break it carry a 3 px `error` ring on the tile (`scripts/conflicts.gd`; order: three in a row, balance, matching lines; rows before columns). A board that breaks no rule yet but can no longer be completed keeps the general sentence and has no ring. On a ringed square the focus ring is drawn 3 px outside the tile, so focus never hides the conflict ring.
- **Completed group (row or column):** when the placed value fills its row or column, that line sweeps with a cream glow.
- **Solved:** all tokens sweep, then a coral and cream burst from the board centre; status "Complete." In the journey, the chapter pips pop once, and Next level becomes the primary button (`accent` fill, `accent_ink` label) and takes focus.

## 7. Motion system

Shared module timings from `scripts/motion.gd` (copied, not rewritten).

| Name | Trigger | Duration (ms) | Easing | Property |
|---|---|---:|---|---|
| press | Tap a cell | 90 | back-out | `offset_transform_scale` 0.92 → 1 |
| pop | Value placed or changed | 180 | back-out | `offset_transform_scale` 1.16/0.90 → 1 (squash-stretch) |
| shake | Placement creates a contradiction | 260 | sine in-out | `offset_transform_position` x ±7 px, damped |
| sweep | Row or column becomes complete (glow `#F6B8A6`); solved (default cream glow) | 35 step, 260 each | sine out, back out | `offset_transform_scale` 1.08 → 1 and `self_modulate` glow → white |
| stagger_in | Board built, restart | 16 step (cap 420), 220 | back-out / cubic-out | scale 0.86 → 1, position y 10 → 0, alpha 0 → 1 |
| slide_swap | New puzzle opened (daily or new size) | 280 | cubic out | board x ±48 px → 0, alpha 0 → 1 |
| celebrate | Solved | ≤ 1100 (22 pieces) | cubic out | piece position, rotation, alpha; freed after |

**Signature moment:** a placed token settles with a pop (squash-stretch). Solving sweeps the board in reading order, then a restrained burst of 22 coral and cream tiles rises from the board centre and fades. No flashing.

## 8. Reduced motion

- `reduced_motion` on: every `motion` call applies the final state synchronously. No tweens are created, and no shake, sweep, stagger, slide or celebrate runs.
- The celebration burst is omitted. The status text still says "Complete."
- No flashing at any setting.
- Setting persists in `user://settings.json` as `{"reduced_motion": bool}` and loads on start.

## 9. Haptics & accessibility

- **Haptics:** light patterns for tap, place, mistakes and solve, each switchable with Vibration; see § Sound and haptics.
- **Accessibility checklist:**
  - Every cell has a screen-reader name ("Row r, column c: value") and description ("Fixed clue" or "Editable cell…").
  - Touch targets ≥ 48 px.
  - Contrast ≥ 4.5 : 1 for all text pairs above.
  - No timers.
  - Reduce-motion toggle visible in the controls.
  - Keyboard and focus ring on every control.
- **Icon & screenshot guidance:** the icon (slate field, cream tiles, coral and dark-slate tokens) is the in-game palette source. Screenshots should show a half-filled 6×6 board with a visible contradiction and the reduce-motion toggle.

## 10. QA checklist

1. Icon and in-game palette match: slate field, cream tiles, coral disc (1) and dark slate ring (0) tokens.
2. Every token shows its shape (disc or ring) at both 4×4 and 6×6, legible at 414×896, and the two shapes read apart in grayscale.
3. Fixed clues are distinguishable without color (3 px ink tile border and tile shade).
4. Reduce-motion on: a select + place completes at rest with no tweens running.
5. Reduce-motion off: a placed token returns to scale 1 within about 0.3 s.
6. A contradiction shakes the cell and shows the "Contradiction" text.
7. Solving sweeps the board and celebrates, then leaves no stray pieces.
8. No overflow or clipped text at 414×896 and 320 px-wide content.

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

Takuzu Lab gives an adult who enjoys quiet logic a calm, exact 4×4 and 6×6 board with one fair answer, no timer and no guessing, for adults 40+ (primary band to test: 50–64, unverified).

## Core loop

```
read the clues and the row or column  (fixed clues have a heavy ink tile border)
        |
        v
decide: pick an empty square  --->  Hint names the rule that forces it
        |                           (no three in a row, or a line already half full)
        v
act: tap cycles blank -> ring (0) -> disc (1) -> blank; Undo, Redo, Hint, Restart
        |
        v
feedback: the token pops; a broken rule shakes and reads "Contradiction";
          a finished row or column glows
        |
        v
solve: every square filled and every rule holds  --->  "Complete.", sweep, burst
        |
        v
next: Next level (journey), Today (one shared board a day), Small board or Large board (4×4 or 6×6)
```

## Level plan

120 fixed boards, read from `scripts/level_data.gd`. Every board has exactly one solution under the three rules, checked by the in-game solver (`tests/test_levels.gd`) and by the generator. The rules are the same from board 1; the game's validator always enforces all three. What the player meets one at a time are the **ideas** a board needs. Each idea is computed from the board data by `ideas_in()` in `scripts/level_plan.gd` (mirrored by `idea_tags()` in `tools/levelgen/takuzu-lab.py`):

- a rule the board's unique solution needs: the solver is run with that rule switched off, and the board counts as using the rule when the count is not 1;
- a feature of the clues (size, corner, centre, clue count, uniform tokens, an empty or crowded line).

Board 1 uses no idea: a 4×4 board whose unique solution needs only the balance rule (equal 0s and 1s in each line). The no-three rule is redundant on 4×4 (balance already forbids it), so it is first met on 6×6.

**Idea schedule** (introduce → test → combine; the test is checked in `tests/test_level_plan.gd`, which also prints the schedule):

| Board | New idea | What it means |
| --- | --- | --- |
| 2 | identical | two finished lines may not match |
| 13 | size6 | the first 6×6 board |
| 25 | triple | no three equal tokens in a row |
| 37 | corner | a clue in a corner square |
| 49 | centre | a clue in one of the four centre squares of a 6×6 board |
| 61 | few_clues | 5 or fewer clues on 4×4, 10 or fewer on 6×6 |
| 73 | many_clues | 20 or more clues on 6×6 |
| 85 | uniform | every clue has the same token |
| 97 | empty_line | a row or column with no clue |
| 109 | crowded_line | 5 or more clues in one row or column of a 6×6 board |

- Each new idea appears on the next two boards too (the test step), then is mixed with the earlier ideas.
- No board introduces two ideas. The gaps between introductions are 11 or 12 boards; the last idea falls at board 109, after the cut-off at board 108 (N − 12).
- **Size 8×8 is not added.** At 414 pt width the board panel has 324 pt for the grid; eight cells with 6 pt gaps would be 35 pt each, below the 44 pt minimum, so the UI does not fit it. Eight-by-eight would need a layout change first.
- The game's rules are not taught by a separate screen. The hint text may name a rule that the board does not need; this is not checked.

**Breathers** (QA L6): boards 9, 18, 27, …, 117 (13 of them). Each breather is the lowest-effort board of its pool. Effort is the solver's effort for the board: row placements made by a full search that stops only at the end (`LevelPlan.effort`, the same search as `solve()` in the generator). It is a proxy, not a measured solve time. A breather is below the mean of the four boards before it and below the board after it. Board 1 is the easiest board of all 120 by effort (rank 1).

| Breather | Effort | Mean of 4 before | Next |
| --- | --- | --- | --- |
| 9 | 6 | 6.50 | 8 |
| 18 | 7 | 28.25 | 22 |
| 27 | 10 | 41.25 | 20 |
| 36 | 21 | 44.00 | 51 |
| 45 | 43 | 44.00 | 90 |
| 54 | 6 | 34.00 | 28 |
| 63 | 14 | 42.50 | 53 |
| 72 | 11 | 51.25 | 16 |
| 81 | 23 | 23.75 | 27 |
| 90 | 26 | 31.75 | 35 |
| 99 | 7 | 49.25 | 69 |
| 108 | 41 | 44.75 | 63 |
| 117 | 17 | 67.00 | 147 |

- **Ramp (L4):** no board's effort is above max(1.25 × next, next + 1) of the largest of the next five boards. Boards are reordered inside their size band (`tools/levelgen/takuzu-lab.py` `ramp_order`); the idea schedule, the breathers and board 1 are checked after every move.
- The effort score replaces the earlier size × blanks score, which was too flat (6×6 boards scored 616–624).
- **Daily and free play:** not affected. They use `Factory.for_day` and `Factory.make`, not the level table.
- **Names:** 120 names, all distinct (checked in `tests/test_levels.gd`), drawn from places, weather and plants.

## Content runway

Estimates only; no solve time has been measured in play.

| Board size | Boards | Estimated minutes per board (unmeasured) | Subtotal |
| --- | --- | --- | --- |
| 4×4 | 12 | 3 | 36 min |
| 6×6 | 108 | 6 | 648 min |
| **Total** | **120** | | **684 min ≈ 11.4 hours** |

The checklist target (L7) is about 600 minutes. **The runway is over the target by about 84 minutes (684 against 600)** on these estimates. The estimates were not changed to meet the target. At 15 minutes a day the 120 boards last about 46 days. Today's 4×4 board and free play are generated, so they are not counted here.

## Hints, daily board and badges

- **Hints** (`scripts/hints.gd`, `scripts/hint_log.gd`, `main.gd` `_hint()`): two presses on the same board. Press one names a mistake (the wrong token is shown; the board does not change), or the rule that forces the next square ("no three in a row", "already has two rings"), or else the line with the fewest empty squares. Press two fills in one correct square through the normal move path, so Undo removes it. Hint is disabled on a solved board. Reveals are counted per board key: `level-N` for journey levels, `daily-YYYY-MM-DD` for the daily board (`Daily.level_key`), and size and seed for free play. The solve line reads "Solved with N hints."
- **Named deductions** (`scripts/hints.gd`): every hint carries a `rule`. In order: `mistake`; `pattern` (no three in a row); `half` (a line already holds its share of one token); `line` ("Every way to finish Row 4 puts a disc in this square": all legal finishes of the line agree); `twin` ("Row 2 may not match Row 5": a finished parallel line rules a finish out); `fewest` (fallback: points at the line with the fewest empty squares, and the reveal reads the answer). Measured by `tests/test_deduction_trace.gd` on 2026-12-10: named rules alone finish **113 of 120** boards; boards 38, 61, 71, 84, 96, 103 and 106 reach the fallback once each (steps: pattern 1364, half 747, twin 126, line 65, fewest 7). Those seven need a deduction across two lines that the hint does not name yet. The test guards 113 as a floor.
- **Today** (`scripts/daily.gd`, `main.gd` `_open_daily()`, heading "Today's board · 30 Nov" from `_short_date()`): one shared 4×4 board per local date, from `Factory.for_day(today, 4)`. The game keeps its existing daily mode and adds no second daily button. A solve calls `Daily.record_solve(day)`; the streak forgives one missed day. A label under the buttons shows `Daily.status_text(today)` and is refreshed on every change. Daily solves do not count toward badges. Known limit: the game keeps one saved board, so opening the daily board replaces a journey level in progress, and Next from the daily board opens level 1.
- **Badges and next goal** (`scripts/milestones.gd`, `main.gd` `_record_completion()` and `_progress_line()`): each journey solve calls `Milestones.record(level number, Factory.COUNT)`; a new milestone line joins the solve message. The meta line under the board name (the chapter first, on a journey board) shows the badges earned and the next goal, joined by "  •  ". Badges come at 10 (First Ten), 25 (Quarter Hundred), 50 (Half Hundred) and at all 120 boards (Every Board). Re-solving a board earns nothing new.

## Content pipeline (L8)

`python3 tools/levelgen/takuzu-lab.py --fresh SEED [--count 20]` makes new boards from SEED (every fourth is 4x4, the rest 6x6) with the same solver and checks as shipped boards: the three rules, exactly one solution, no symmetric duplicate of a shipped board, and unique names. It never writes into `games/`; `--out PATH` writes the boards as JSON to a path you give. Result line, seed 20261201: `FRESH takuzu-lab seed=20261201 made=20 verified=20 shipped_duplicates=0 seconds=0.1`. Fresh names pair the first and second words of the existing names, so no new hand-written content is needed.

## Events

The game collects no game-specific event-funnel analytics. Store reports provide installs and crashes; shared first-party telemetry provides monthly active device counts. The events below are named by the checklist (E2); the game does not send any of them.

| Event | Where it happens in code |
| --- | --- |
| First launch | `main.gd` `_ready()`: no saved progress from `Store.restore()`, so the board opens as today's daily 4×4. |
| Level start | `main.gd` `_open_level()` (launch, Previous and Next) via `_begin_puzzle()`. |
| Level solve | `main.gd` `_apply_move()` calls `_record_completion()` once the board is solved (also reached from a Hint reveal). |
| Level quit | No hook. The game has no quit handler, and Previous and Next change the board without a separate quit event. |
| Hint | `main.gd` `_hint()`, with the `HintLog.step()` result: mistake, nudge or reveal. |
| Daily play | `main.gd` `_open_daily()` (start) and `_record_completion()` in daily mode (solve, `Daily.record_solve`). |
