# Number Pyramid — visual, motion and QA system v0.3

> **Telemetry:** Configured native releases send minimal first-party usage statistics (such as app opens, sessions and active days) to count monthly active installs (a proxy for MAU). Collection is on by default with a Settings off switch; builds without telemetry configuration, Web exports and forks send nothing. No user content is sent. See [Game Foundry telemetry policy](../../docs/TELEMETRY.md).

## 1. Positioning and emotional promise

A quiet stone-carving puzzle for adults who like arithmetic they can reason through. You rebuild the four foundation stones from a handful of printed sums, and every stone above them settles into place as the pieces fit. The mood is patient and constructive, never urgent.

**Adjectives:** stonework · calm · constructive.

**Signature interaction:** entering a foundation digit updates the sum stones above it at once, and a solved pyramid lets a wave of light climb from the foundation to the apex, row by row, once the sums check out against every clue.

## 2. Look and color tokens

**Limestone blocks on a sunny quarry ledge.** The pyramid is a real stack of painted stones in front of a morning valley; a cream sheet below holds the keys and the text. A solved pyramid turns to gold. The art is original, made for this game with Codex's built-in image generation on 2026-12-24; sources in [assets/art/SOURCES.md](assets/art/SOURCES.md).

| Token | Hex | Use |
| --- | --- | --- |
| `sky` | `#C3E7FC` | Behind the name, chapter and tips |
| `sheet` | `#FBF5E8` | Cream sheet for keys and text |
| `ink` | `#1D3140` | Text and numbers on stones |
| `ink_muted` | `#44596A` | Supporting text on the sheet |
| `accent` | `#2F6349` | Number keys and the way on, with a `#1F4633` lower edge |
| `accent_ink` | `#FFFFFF` | Text on `accent` |
| `tool` | `#EFE4CC` | Undo, Hint, Restart, Erase |
| `focus` | `#1F5FA8` | Chosen stone and focus ring |
| `error` | `#A5301F` | Ring round a clue that does not match |
| `success` | `#27613F` | Outcome text |

**Contrast (WCAG 2.x, computed):** `ink` on `sky` 10.7:1; `ink` on `sheet` 12.3:1; `ink_muted` on `sheet` 6.7:1; `accent_ink` on `accent` 7.0:1; `success` on `sheet` 6.7:1. `tests/test_contrast.gd` checks text against the flat colours and `tests/test_stone_kinds.gd` checks each number against its painted stone (4.5:1 or more; 7:1 with High contrast).

**Stone kinds differ by shape, not only by color.** A printed clue is a carved block with a drawn inner line, also after the pyramid turns gold. A sum that is not known yet is a see-through block with "?". Your bottom stones are plain solid blocks. A clue that matches shows "=", one that does not shows "≠" and a red ring.

## 3. Typography scale

Arvo for the puzzle name and every number, Figtree (weight 500, 750 for the way on) for the rest. Both OFL, in `fonts/`.

| Role | Size | Example |
| --- | --- | --- |
| Screen title, stone numbers | 26 (big pyramids 18 to 26) | "Puzzle 1", "17" |
| Number keys | 24 | "7" |
| Way on, chapter names on the map | 20 | "Next: Summit Walls" |
| Plaque, stones on the map | 18 | "SET IN STONE" |
| Tools, help sentences | 17 | "Undo" |
| Everything else | 16 | Chapter, tips, status, switches |

Words in a title use Arvo only in languages whose every letter it has; elsewhere they use Figtree Bold, so one word never mixes two faces. Letters neither font has come from the device; Chinese comes from bundled Noto Sans subsets.

## 4. Spacing and layout

- **Play first.** The play screen holds the title, the chapter, the pyramid, one status line, the keys and the tools. Three round buttons in the header lead to the quarry map, the "?" sheet and the Menu. At most 14 words on it (`tests/test_help_sheet.gd`).
- **First screen:** pyramid, keys and tools fit at iPhone, iPhone SE and iPad shapes with normal text (`tests/test_first_screen.gd`), in all 37 languages (`tests/test_locales.gd`).
- **Pyramid:** stones touch, so it reads as one stack. Four stones fill a phone's width; height, safe area and Larger text limit them (50–96 px high).
- **Scene (`scripts/quarry_view.gd`):** anchored at its foot, so the ledge stays under the pyramid at every size.
- Gutters 16 px; 12 px between blocks on the sheet. Keys 58 px high, tools 54 px, way on 64 px.

## 5. Components

- **Number keys:** 1 to 9 and Erase in two rows of five.
- **Way on:** after a win one button takes the keys' place: "Next: name", "Back to my boards" after today's board, "Today's board" after the last puzzle; under it "See it in the quarry" opens the map. Undo or Restart brings the keys back.
- **Plaque:** white with a gold line, above the pyramid after a win.
- **Tools:** Undo, Hint and Restart, sand-coloured with a lower edge; faded when there is nothing to do.
- **Quarry map** (`scripts/quarry_map.gd`): a chapter has ten boards and 1 + 2 + 3 + 4 is ten, so each chapter is a pyramid of ten stones. A solved board is a gold stone with a carved line and a tick; the current one has the blue ring; locked ones are see-through. Big pyramids stand in four pyramids of fifteen.
- **"?" sheet** (`scripts/help_sheet.gd`): three pictures made of real stones, a key to every mark, and the reason for the last hint. The answer joins the reason only after the second press of Hint.
- **Menu** (`scripts/menu_sheet.gd`): Previous, Next, Today's board, badges, switches, language, privacy policy, help and contact.
- **Look** (`scripts/look.gd`): the one place for colours, buttons and stones.
- **Switches:** green with a tick when on, sand with a dark knob when off.

## 6. States

| State | Visual |
| --- | --- |
| Idle | Stones at rest, no outline |
| Selected | 4 px `focus` border on the foundation stone,  |
| Related / peer | Derived stones above that depend on the selected stone are not highlighted; their values update instead |
| Conflict | A printed clue that disagrees with the player's stones shows `≠ n`, a 4 px `error` border and one line: "Your stones make 15, not 13." The rejected-entry shake is wired but rarely visible |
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
- **Accessibility checklist:** 48 px targets; text 16 px or larger with 200% scaling still scrolls rather than clipping; contrast table above; focus ring on every control; accessibility names on stones (`Stone N, value`, clue flagged); reduce-motion toggle visible on the first screen; no timer; no color-only signals.
- **Icon:** six limestone blocks with a glowing top stone under a blue sky; same art family as the game (2026-12-24). Google Play has the earlier icon live, and only the owner replaces a live icon, so Android builds keep it (`icon_live*.png` in the Android preset) until the owner decides.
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

## Big pyramids

Sixty pyramids, boards 1 to 30 with five stones along the bottom and 31 to 60 with six, all open from the start. The player writes on every stone that is not carved; numbers have up to three digits.

- **Three steps finish every one** (`scripts/big_rules.gd`): *add* two neighbours; *take* one part from their sum; *middle*: for neighbours a, b, c the stone two rows up is a + 2b + c, so b is half of what is left. No step is a guess. Because each step needs only clues and earlier answers, any correct set of filled stones leaves a next step.
- **Levels** (`tools/levelgen/number-pyramid-big.py`): whether the steps finish a board depends only on where its clues stand, so every pattern of positions was graded and each board has a pattern of its own (mirror images count as the same). Score = steps + 2 per subtraction + 5 per middle step + 1 for each moment with only one stone to work out: 13 to 35, then 34 to 53. The middle step comes alone on board 3 and twice on 17 boards (four of them five wide). Every tenth board but 30 and 60 is a rest. An independent count finds exactly one solution for each.
- **A sum that does not work** rings its three stones and says "17 and 13 make 30, not 29." It waits while the number being typed could still become right.
- **Hints:** the first press lights the stones to look at and asks the question; the second writes the number and shows the sum.
- **Saved** apart from the journey in `user://big_pyramids_v1.json`; every board keeps its stones. They do not count toward badges.

## Return nudges

Not built. No build has a notification bridge, nothing is asked and nothing is sent.

## Store review request

After three finished pyramids on three days, at most once per version and per 120 days, 2.5 quiet seconds after a win with nothing on top (`scripts/foundry/review_gate.gd`, `tests/test_pages.gd`).

## Level plan

All 200 journey boards share one shape: four editable bottom stones (digits 1–9), six computed sums, and the apex, which is ten stones in four rows. Each board has exactly one base answer (checked by brute force over 9^4 bases). The printed clues set the difficulty.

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

- **Saved stones:** a journey board left half done keeps its stones when another is opened from the map; a solved board opens fresh. Restart is one Undo step.
- **Which stones light up:** the fewest printed clues that settle one bottom stone, never more than three (`tests/test_regressions.gd` proves it on all 200 boards).
- **Hints** (`scripts/hints.gd`, pure logic, and `scripts/hint_log.gd`): a mistake is flagged first (a bottom digit that differs from the answer). Otherwise it names the bottom stone that the fewest printed clues settle. The first press is a nudge: it pulses the upper stones and lights the printed clue to look at; the reason in words is behind "?"; it changes nothing. A second press on the same board fills that one stone through the normal, undoable move path. Hints are free and unlimited. Reveals are counted per board and shown on the solve message ("Solved with 1 hint."). The Hint button is disabled once the board is solved.
- **Hint key:** the journey board number, or `Daily.level_key(today)` while today's board is open.
- **Today's board** (`scripts/daily.gd`): the same board for everyone on a local date, `Daily.index_for(today, 200)`. The button sits under the Previous/Next row (54 pt tall). It is on the quarry map and in the Menu. Pressing it copies the state, keeps the journey in `journey_state` and never writes it while the daily board is open, and disables Previous/Next. Pressing the same button again ("Back to my boards") returns to the journey board. A daily solve calls `Daily.record_solve(today)`. The streak forgives one missed day. The label under the button reads `Daily.status_text(today)`. A daily solve does not unlock journey boards and does not count toward badges.
- **Badges** (`scripts/milestones.gd`): each distinct journey board solved calls `Milestones.record(board number, 200)`, which returns the badge line appended to the solve message. Badges at 10 (First Ten), 25 (Quarter Hundred) and 50 (Half Hundred), and "Every Board" at 200. The line under the heading shows `Milestones.badges_text(200)` and `Milestones.next_text(200)`, joined by "  •  ".
- Today's board keeps its stones when the app is closed (`scripts/daily_board.gd`).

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

The game collects no detailed gameplay analytics. Store reports provide installs and crashes; shared first-party telemetry provides monthly active install counts.
