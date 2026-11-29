# Takuzu Lab — game design spec

Scope: in-game design for the 4×4 / 6×6 binary logic board. Rules and the daily and free-play generators are unchanged. The build adds 60 fixed levels (levels 1–12 at 4×4, 13–60 at 6×6) with Previous and Next level controls. Save format version stays 1; it adds a `level` mode and a `level` field.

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
| `ink` | #1C2D3A | Text on cream; dark-slate token value 0 fill is `bg` |
| `ink_muted` | #4A5B66 | Captions and helper text on cream |
| `ink_on_bg` | #EFEADF | Title and helper text on slate |
| `bg_muted` | #B7C3CB | Footnote text on slate |
| `accent` | #EA6854 | Token value 1 (coral); primary button fill |
| `accent_ink` | #14212B | Digit and label on `accent` |
| `accent_soft` | #F6B8A6 | Completed row/column sweep glow (ink 8.30 : 1) |
| `success` | #2E6B57 | Solved status text (paired with the word "Complete") |
| `error` | #A33A2C | Contradiction status text (paired with the word "Contradiction") |
| `focus` | #EFEADF | 3 px focus ring on slate; 3 px `ink` ring on cream |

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

State is never color-only: a value is a filled token with a printed digit (0 or 1); a fixed clue has a cream inner ring plus a darker tile; a contradiction has text and a shake; a complete line has a glow plus the status word.

Token colors: value 0 is `bg` (#2F4858) with a cream digit (8.00 : 1); value 1 is `accent` with an `accent_ink` digit (5.15 : 1).

## 3. Typography scale

Default Godot UI font (no bundled font yet), regular weight.

| Role | Size (px) | Weight | Notes |
|---|---|---|---|
| Eyebrow (`TAKUZU LAB`) | 13 | regular | `ink_on_bg`, uppercase |
| Title | 25 | regular | `ink_on_bg` |
| Heading / puzzle line | 15 | regular | `ink` on `surface` |
| Body (rules) | 14 | regular | `ink` on `surface` |
| Caption (footer, helper) | 13 | regular | `ink_muted` |
| Button label | 14 | regular | `ink` on `surface_alt` / `accent_ink` on `accent` |
| Cell digit, 4×4 | 16 | regular | inside a 74 px cell's token |
| Cell digit, 6×6 | 16 | regular | inside a 49 px cell's token (on-board text is 16 px or larger at both sizes) |

## 4. Spacing & layout

- Base unit: **8 px**. Used grid gaps: 6 px (board), 7 px (action rows), 17 px (column rhythm).
- Screen margin: 18 px sides, 28 px top and bottom. Content column min width 344 px fits 414 px portrait with margins; the 6×6 board (324 px) fits the panel's 10 px padding.
- Minimum touch target: **48 px**. 4×4 cells are 74 px; 6×6 cells are 49 px (≥ 48 px).
- Board sits in a cream `surface` panel with 16 px padding and 16 px corner radius.
- Layout is portrait 414×896. Landscape is not optimised for this build.

## 5. Components

- **Board panel:** cream `surface`, 16 px radius, 10 px padding, 1 px `#D5CBB8` border, shadow 6 px.
- **Board cell (editable):** cream `surface` tile, 9 px radius. Empty shows no token. A placed value shows a circular token (diameter 70% of the cell, centred).
  - Value 1: coral token, `accent_ink` digit.
  - Value 0: dark-slate token (`bg`), cream digit.
  - normal: as above. hover: tile tint `#F7F3EA`. pressed: token scale 0.92 (motion `press`). focus: 3 px `ink` ring. disabled: n/a for editable cells.
- **Clue cell (given):** tile `surface_alt`, same token colours, plus a 3 px cream inner ring on the token. Always `disabled` (not focusable for input, still read by screen readers as "Fixed clue").
- **Controls / action row:** `Undo`, `Redo`, `Hint`, `Restart` as secondary buttons (fill `surface_alt`, `ink` label, 12 px radius, 48 px tall).
  - normal: `surface_alt`. hover: `#F3EEE3`. pressed: `#D5CBB8`. focus: 3 px `focus` ring. disabled: 40% opacity `ink`.
- **Reduce-motion toggle:** `CheckButton` labelled "Reduce motion", `ink_on_bg` text, in the actions area.
- **Panels:** cream `surface` with 16 px radius and a 1 px `#D5CBB8` border plus `shadow_size` 6 px, `shadow_color` `#0F1A22` at 35%.
- **Status banner:** text line under the board. Neutral: `ink_muted`. Solved: `success` with "Complete." Contradiction: `error` with "Contradiction."

## 6. States

- **Idle:** all editable tiles `surface`, no token.
- **Selected (focused cell):** 3 px `ink` ring, tile unchanged.
- **Related / peer highlight:** not used in this build (no peer highlight is shipped).
- **Conflict:** the placed cell shakes; status text switches to `error` "Contradiction", naming the cause in words.
- **Completed group (row or column):** when the placed value fills its row or column, that line sweeps with a cream glow.
- **Solved:** all tokens sweep, then a coral and cream burst from the board centre; status "Complete."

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

1. Icon and in-game palette match: slate field, cream tiles, coral (1) and dark slate (0) tokens.
2. Every token shows its digit at both 4×4 and 6×6, legible at 414×896.
3. Fixed clues are distinguishable without color (inner ring and tile shade).
4. Reduce-motion on: a select + place completes at rest with no tweens running.
5. Reduce-motion off: a placed token returns to scale 1 within about 0.3 s.
6. A contradiction shakes the cell and shows the "Contradiction" text.
7. Solving sweeps the board and celebrates, then leaves no stray pieces.
8. No overflow or clipped text at 414×896 and 320 px-wide content.

## Sound and haptics

- **Voice:** soft piano in C♯ major, original sounds synthesized by `tools/store_catalog/sfx.py` (no samples). Mid-range only (about 250 Hz to 4.5 kHz), soft attack, quiet peaks; the solve is the loudest moment, the tap the quietest.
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

Takuzu Lab gives an adult who enjoys quiet logic a calm, exact 4×4 and 6×6 board with one fair answer, no timer and no guessing, for adults 40+ (primary band to test: 50–64, unverified).

## Core loop

```
read the clues and the row or column  (fixed clues have a cream inner ring)
        |
        v
decide: pick an empty square  --->  Hint names the rule that forces it
        |                           (no three in a row, or a line already half full)
        v
act: tap cycles blank -> 0 -> 1 -> blank; Undo, Redo, Restart
        |
        v
feedback: the token pops; a broken rule shakes and reads "Contradiction";
          a finished row or column glows
        |
        v
solve: every square filled and every rule holds  --->  "Complete.", sweep, burst
        |
        v
next: Next level (journey), Daily 4×4 (one shared board a day), New 4×4 or 6×6
```

## Level plan

Sixty fixed levels, read from `scripts/level_data.gd` (every one has exactly one solution, checked in `tests/test_levels.gd`). The rules are the same from level 1: equal 0s and 1s in each line, no three equal in a row, and no two finished lines alike. Only the board size and the number of starting clues change.

| Levels | Size | Starting clues | What changes |
| --- | --- | --- | --- |
| 1–12 | 4×4 | 10 falling to 6 | Teaching range. All three rules apply at once from level 1. |
| 13–60 | 6×6 | 20 falling to 12 | Board size changes at level 13. No rule is added after that. |

- **Introduce → test → combine:** not met. The rules are not introduced one at a time; all three apply from level 1, and the 6×6 board arrives at level 13 with no step between.
- **Breathers:** designated at levels 9, 18, 27, 36, 45 and 54 (checked in `tests/test_breathers.gd`). The order is a fixed permutation of the 60 boards made by `breather_order()` in `tools/levelgen/takuzu-lab.py`; board content and names are unchanged.
  - **Score:** size × 100 + blank cells (`difficulty_score`). It is a proxy only, not a validated difficulty rating. The spread is narrow: 4×4 boards score 406–410 and 6×6 boards 616–624, so a breather is only 1–3 blank cells easier than its neighbours.
  - **Placement:** board 1 stays first. Within each size band, the lowest-scored boards fill the breather slots in ascending order, and the rest fill the other slots in ascending score.
  - **Scores at each breather (score / mean of the 4 before / next):** 9 = 406 / 408.5 / 410; 18 = 616 / 617.25 / 618; 27 = 616 / 618.75 / 619; 36 = 616 / 620.0 / 620; 45 = 617 / 621.25 / 622; 54 = 617 / 622.75 / 623.
  - **Old → new board number:** 1→1, 2→9, 3→2, 4→3, 5→4, 6→5, 7→6, 8→7, 9→8, 10→10, 11→11, 12→12, 13→18, 14→27, 15→36, 16→45, 17→54, 18→13, 19→14, 20→15, 21→16, 22→17, 23→19, 24→20, 25→21, 26→22, 27→23, 28→24, 29→25, 30→26, 31→28, 32→29, 33→30, 34→31, 35→32, 36→33, 37→34, 38→35, 39→37, 40→38, 41→39, 42→40, 43→41, 44→42, 45→43, 46→44, 47→46, 48→47, 49→48, 50→49, 51→50, 52→51, 53→52, 54→53, 55–60 unchanged. Level 1 is unchanged, so the journey and badge flows are unaffected.
- **Daily and free play:** not affected. They use `Factory.for_day` and `Factory.make(seed, size)`, not the level table.
- **Depth (one new idea every 8–12 levels):** met once, at level 13 (board size). Not met from level 14 to 60: 47 boards with no new idea.
- **Names:** 60 names, all distinct (checked in `tests/test_levels.gd`), 7–13 characters, drawn from places, weather and plants (Small Start, Fogbell, Last Ember).

## Content runway

Estimates only; no solve time has been measured in play.

| Board size | Boards | Estimated minutes per board (unmeasured) | Subtotal |
| --- | --- | --- | --- |
| 4×4 | 12 | 3 | 36 min |
| 6×6 | 48 | 6 | 288 min |
| **Total** | **60** | | **324 min ≈ 5.4 hours** |

The checklist target (L7) is 10 hours for a player who plays 15 minutes a day, which is 600 minutes. **The runway falls short:** by about 276 minutes (4.6 hours) on these estimates. At 15 minutes a day, the 60 boards last about 22 days. Matching the target at the 6×6 estimate needs about 46 more 6×6 boards. Daily 4×4 and free play are generated rather than authored, so they are not counted here.

## Hints, daily board and badges

- **Hints** (`scripts/hints.gd`, `scripts/hint_log.gd`, `main.gd` `_hint()`): two presses on the same board. Press one names a mistake (the wrong token is shown; the board does not change), or the rule that forces the next square ("no three in a row", "already has two 0s"), or else the line with the fewest empty squares. Press two fills in one correct square through the normal move path, so Undo removes it. Hint is disabled on a solved board. Reveals are counted per board key: `level-N` for journey levels, `daily-YYYY-MM-DD` for the daily board (`Daily.level_key`), and size and seed for free play. The solve line reads "Solved with N hints."
- **Daily 4×4** (`scripts/daily.gd`, `main.gd` `_open_daily()`): one shared 4×4 board per local date, from `Factory.for_day(today, 4)`. The game keeps its existing daily mode and adds no second daily button. A solve calls `Daily.record_solve(day)`; the streak forgives one missed day. A label under the buttons shows `Daily.status_text(today)` and is refreshed on every change. Daily solves do not count toward badges. Known limit: the game keeps one saved board, so opening the daily board replaces a journey level in progress, and Next from the daily board opens level 1.
- **Badges and next goal** (`scripts/milestones.gd`, `main.gd` `_record_completion()` and `_progress_line()`): each journey solve calls `Milestones.record(level number, 60)`; a new milestone line joins the solve message. A line under the level heading shows the badges earned and the next goal, joined by "  •  ". Badges come at 10 (First Ten), 25 (Quarter Hundred), 50 (Half Hundred) and at all 60 boards (Every Board). Re-solving a board earns nothing new.

## Events

The game collects no analytics. Measurement uses App Store Connect and Play Console reports. The events below are named by the checklist (E2); the game does not send any of them.

| Event | Where it happens in code |
| --- | --- |
| First launch | `main.gd` `_ready()`: no saved progress from `Store.restore()`, so the board opens as today's daily 4×4. |
| Level start | `main.gd` `_open_level()` (launch, Previous and Next) via `_begin_puzzle()`. |
| Level solve | `main.gd` `_apply_move()` calls `_record_completion()` once the board is solved (also reached from a Hint reveal). |
| Level quit | No hook. The game has no quit handler, and Previous and Next change the board without a separate quit event. |
| Hint | `main.gd` `_hint()`, with the `HintLog.step()` result: mistake, nudge or reveal. |
| Daily play | `main.gd` `_open_daily()` (start) and `_record_completion()` in daily mode (solve, `Daily.record_solve`). |
