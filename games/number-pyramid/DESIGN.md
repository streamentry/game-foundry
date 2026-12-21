# Number Pyramid — visual, motion and QA system v0.2

> **Telemetry:** Configured native releases send minimal first-party usage statistics (such as app opens, sessions and active days) to count monthly active devices (a proxy for MAU). Collection is on by default with a Settings off switch; builds without telemetry configuration, Web exports and forks send nothing. No user content is sent. See [Game Foundry telemetry policy](../../docs/TELEMETRY.md).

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

- **Board stone (editable, "input"):** 69×65 px, `surface` fill, 1 px `ink_muted` border with a 4 px bottom ledge (the foundation you build), 12 px radius, 4 px soft shadow. Selected: 3 px `accent` border, ledge kept.
- **Clue stone (fixed):** `surface_alt` fill, a 2 px `ink` outline (the shape cue, so a clue is not told apart by colour alone), disabled, same geometry, no hover.
- **Derived stone (upper, computed, "sum"):** `bg` fill, no shadow, 1 px `#CDB18F` border, `ink_muted` digits (6.82:1 on `bg`), disabled, shows `?` until its inputs are known.
- **Clue check mark:** once every bottom stone a printed upper clue depends on is filled, the clue reads `= 14` when the player's stones make 14 and `≠ 14` when they do not; a mismatched clue gets a 3 px `error` border, and the status line names it in words ("The printed 14 on the left stone of the middle row: your stones make 12."). The theme font has no ✓/✗ glyphs, so = and ≠ are used. `Rules.clue_report()` is the pure source.
- **Board key:** one `ink_muted` line under the pyramid: "Outlined stones are printed clues. The bottom row is yours. The rest are sums of the two below."
- **First-board coach:** three steps under the key ("Step n of 3: …"), advanced by selecting a stone, entering a digit and solving (`scripts/coach.gd`); "Skip tips" (112×48) ends it. Saved as `coach_done` in `user://settings.json`; never shown on the daily board or to players who already unlocked board 2.
- **Set in stone plaque:** after a solve a `surface` panel with a 2 px `ink` border above the pyramid reads "SET IN STONE • Board n • name" (daily: "Today's board"), 18 px. Next reads "Next: <next board name>" and takes focus.
- **Keypad digit buttons (primary):** `accent` fill, `accent_ink` text. States: normal = accent; hover = accent lightened 8%; pressed = accent darkened 7% with a 1 px shadow; focus = 3 px `focus` ring; disabled = accent fill at 60% opacity is not used; disabled buttons keep full contrast and are skipped by focus.
- **Utility row, directly under the keypad, in this order: Undo, Erase, Hint, Restart.** It is always shown; Undo and Hint disable when there is nothing to undo or hint. Undo is the one tonal button: `surface_alt` fill, 2 px `ink` outline (the same weight as the other outlines), `ink` text. Erase, Hint and Restart are outlines of the same size: `surface` paper fill, 2 px `ink` outline, `ink` text, same state rules. The keypad is the only filled group. Reduce motion sits below this row, so the row is above the fold on a 375 pt phone.
- **Quiet buttons (Previous, Next, Today's board, Copy challenge):** no fill, no border, `ink_muted` text (6.8:1 on `paper`), 54 px tall, focus ring.
- **Panels:** `surface` with 12 px radius and a 4 px shadow at 16% opacity.
- **Status line:** text line under the board. While unsolved it reads "Bottom n/4. Every higher number is the sum of two below." (plus any named clue mismatch); when solved it switches to `success` and says "All ten sums match every printed clue.". The progress line above the board reads "n of 4 bottom stones filled".
- **Preview line:** under the board. Shows "Tap a number to fill in the selected bottom stone." while a stone is selected; on the first journey board with nothing selected it shows "Tap a bottom stone, then a number."; otherwise empty. "There is no timer or penalty." sits as its own line under the keypad on every board, so the first board does not say it twice.
- **Meta line:** one muted 16 px line under the heading: chapter and badge goal together on a journey board; the badge goal alone on today's board. The paragraph about calculated top numbers is removed (the rules paragraph under the headline says it).
- **Reduce motion toggle:** CheckButton, 48 px tall, `ink` text, 16 px, labelled "Reduce motion".

## 6. States

| State | Visual |
| --- | --- |
| Idle | Stones at rest, no outline |
| Selected | 3 px `accent` border on the foundation stone, and the line under the board reads "Tap a number to fill in the selected bottom stone." |
| Related / peer | Derived stones above that depend on the selected stone are not highlighted; their values update instead |
| Conflict | A printed clue that disagrees with the player's stones shows `≠ n`, a 3 px `error` border and a named status line. The rejected-entry shake is wired but rarely visible |
| Completed group | Not a separate state; the foundation row is covered by the solved sweep |
| Solved | Every clue reads `= n`; sweep wave from foundation to apex, confetti burst, plaque appears with a soft pulse; status text becomes `success` |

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
8. `test_clue_report`, `test_stone_kinds`, `test_coach`, `test_solve_plaque` and `test_deduction_trace` (hints solve all 200 boards one true stone at a time) exit 0.
9. Real phone check (iPhone compact and large, Android) is still required before any release.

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
feedback: sums above recompute, stone pops, progress line     _set_entry(), _refresh()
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

All 200 boards share one shape: four editable bottom stones (digits 1–9), six computed sums, and the apex, which is ten stones in four rows. Each board has exactly one base answer (checked by brute force over 9^4 bases). The printed clues set the difficulty.

**Ideas.** An idea is one feature a board can add: how many clues are printed, how many foundation digits are printed, a sum printed on a row, a large or small printed sum, or a printed 9 or 1 on the foundation. `ideas_in()` in `scripts/level_plan.gd` computes a board's idea tags from its clues, and `ideas_of()` in `tools/levelgen/number-pyramid.py` mirrors it. `tests/test_level_plan.gd` walks the boards in order and prints the schedule.

- **Board 1** uses the base set only: four printed clues, one foundation digit and three middle-row sums (`four_clues`, `one_bottom`, `mid`, `mid_all`). Some later boards use three ideas (five clues, three foundation digits, two middle-row sums), so board 1 is at most the base size, not the strict minimum.
- **One at a time.** Each later board adds at most one idea not seen on an earlier board. The first introduction is on board 2 (the second printed foundation digit, the gentlest step from board 1). The 17 introductions after board 1 come every 11 or 12 boards, and the last one is at board 192. The 17th idea (`bottom_one`, a printed 1 on the foundation) exists because 16 introductions could not reach board 188 from board 2 (2 + 15 × 12 = 182).
- **Not used:** subtraction reasoning and two-step chains. These are solving techniques, and no board-data feature measures them without a deduction solver. Board difficulty is measured separately by the solver score below.

**Idea schedule** (board → idea introduced):

| Board | Idea introduced |
| --- | --- |
| 1 | Base set: four printed clues, one foundation digit, three middle-row sums |
| 2 | Two foundation digits printed (`two_bottom`) |
| 14 | A sum on the second row (`row2`) |
| 26 | The top stone printed (`apex`) |
| 38 | Five printed clues (`five_clues`) |
| 50 | Three foundation digits printed (`three_bottom`) |
| 61 | Six printed clues (`six_clues`) |
| 73 | Both end foundation stones printed (`outer_pair`) |
| 85 | Both second-row sums printed (`row2_both`) |
| 97 | A middle-row sum of 4 or less (`small_mid`) |
| 109 | A middle-row sum of 15 or more (`big_mid`) |
| 121 | A second-row sum of 30 or more (`big_row2`) |
| 133 | A top sum of 50 or more (`big_apex`) |
| 144 | A top sum of 20 or less (`apex_small`); breather |
| 156 | A foundation digit of 1 printed (`bottom_one`) |
| 168 | A foundation digit of 9 printed (`nine_bottom`) |
| 180 | Seven printed clues (`seven_clues`) |
| 192 | No foundation digit printed (`no_bottom`) |

**Difficulty score (solver effort).** A bottom-up backtracking search tries the four bottom digits in order x0..x3, values 1..9 ascending. A digit is legal when every printed clue whose stone is now fully determined holds; the digit each stone waits for is `DEPTH_OF` in `tools/levelgen/number-pyramid.py`. Every legal placement counts one node; the search runs over the whole tree with no early stop. The score is that node count, computed by `difficulty()` in the generator and by `tests/test_breathers.gd`. A board with a foundation digit at x0 scores 4; boards with no printed foundation digit or with only sums score higher.

**Breathers.** Boards 9, 18, 27, …, 198 (every ninth board, 22 in all) score below the mean of the four boards before them and below the board after them (`tests/test_breathers.gd` checks all 22 windows). Breather scores run from 4 to 26, against neighbours from 12 to 127. Breathers carry no reward or theme change. Board 144 is a breather that also introduces an idea.

**Ramp.** The generator aims at a geometric score curve from 12 (board 2) to 130 (board 200) and keeps each board in a band around that curve. The median score for each block of 20 boards is 12, 19, 20, 28, 28, 50, 50, 80, 93, 100. The rise is stepped, not smooth: the printed-clue patterns cluster at low scores (4–28) and at high scores (about 90–145), so the middle of the curve is thin. Seven boards (73 and 91–96) needed the wider of the two bands to satisfy their idea. No board is a ramp spike (QA L4: harder than max(1.25 × the next five boards' top score, that top + 1)); the generator repairs and refuses any spike, and `tests/test_breathers.gd` prints `ramp spikes=0 worst_ratio=1.20`.

## Content runway

- Boards: 200.
- Estimate (unmeasured): about 3 minutes per board for a first solve.
- Runway: 200 × 3 min = 600 min = **10.0 hours**, the L7 target (10 hours at 15 minutes a day). The estimate is unmeasured.
- Today's board repeats after 200 days, because it draws from the same 200 boards.

## Content pipeline (L8)

`python3 tools/levelgen/number-pyramid.py --fresh 20261201 --count 20` makes 20 new boards from a seed the shipped set does not use. Each board passes the same unique-solution, rules and duplicate checks as the shipped boards, and any board equal to a shipped one is rejected. Nothing is written to `games/` (`--out PATH` writes JSON to a path you give). Result line: `FRESH number-pyramid seed=20261201 made=20 verified=20 shipped_duplicates=0 seconds=0.4`. The generator exits 0 only when made = verified = count. Fresh boards use the same sampler and reuse the existing name lists, and they do not follow the idea schedule.

- **Names:** 200 distinct two-word names, no repeats, checked by `test_levels.gd`.
- **Duplicates:** none. The mirror-canonical clue sets are all distinct (`test_level_symmetry.gd`). Five pairs share a base answer with different clues (boards 2 and 100, 38 and 174, 65 and 94, 115 and 125, 149 and 186). Those are not duplicate boards.

## Hints, daily board and badges

- **Hints** (`scripts/hints.gd`, pure logic, and `scripts/hint_log.gd`): a mistake is flagged first (a bottom digit that differs from the answer). Otherwise the hint names the bottom stone with the fewest possible digits, given the digits placed and the printed clues. The first press is a nudge: it pulses the upper stones and names the printed clue to look at, and it changes nothing. A second press on the same board fills that one stone through the normal, undoable move path. Hints are free and unlimited. Reveals are counted per board and shown on the solve message ("Solved with 1 hint."). The Hint button is disabled once the board is solved.
- **Hint key:** the journey board number, or `Daily.level_key(today)` while today's board is open.
- **Today's board** (`scripts/daily.gd`): the same board for everyone on a local date, `Daily.index_for(today, 200)`. The button sits under the Previous/Next row (54 pt tall). Pressing it copies the state, keeps the journey in `journey_state` and never writes it while the daily board is open, and disables Previous/Next. Pressing the same button again ("Back to my boards") returns to the journey board. A daily solve calls `Daily.record_solve(today)`. The streak forgives one missed day. The label under the button reads `Daily.status_text(today)`. A daily solve does not unlock journey boards and does not count toward badges.
- **Badges** (`scripts/milestones.gd`): each distinct journey board solved calls `Milestones.record(board number, 200)`, which returns the badge line appended to the solve message. Badges at 10 (First Ten), 25 (Quarter Hundred) and 50 (Half Hundred), and "Every Board" at 200. The line under the heading shows `Milestones.badges_text(200)` and `Milestones.next_text(200)`, joined by "  •  ".
- **Known gap:** an in-progress daily board is not written to disk, so it is lost if the app is closed before the solve. Only the daily solve (streak) is saved.

## Events

Planned events for E2. None is emitted yet; the game has no third-party analytics SDK and no gameplay network calls.

| Event | Where it happens in code |
| --- | --- |
| First launch | `main.gd` `_ready()`, when `Progress.load_saved()` finds no save file and returns `fresh()` (`scripts/progress.gd`). |
| Level start | `main.gd` `_load_level()`, the one place a board is loaded (journey start, today's board, Next, Previous). |
| Level solve | `main.gd` `_set_entry()`, where `Rules.complete()` turns true (`_on_solved()`). |
| Level quit | No hook. `main.gd` saves after every move (`_save()`), so leaving never loses progress, but no quit event is sent. |
| Hint | `main.gd` `_hint()`, on each `HintLog.step()` result: "nudge", "reveal", "mistake" or "none". |
| Daily play | `main.gd` `_enter_daily()`, when today's board starts. |

The game collects no game-specific event-funnel analytics. Store reports provide installs and crashes; shared first-party telemetry provides monthly active device counts.
