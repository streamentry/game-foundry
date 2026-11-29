# Quiet Camp — design system (v0.2 playtest, motion pass)

## 1. Positioning & emotional promise

A quiet Tents & Trees clearing where every pine has its own tent and nothing rushes you. The
promise is calm, checkable order: you can see why each tent belongs, and every change answers
at once. No health, memory-improvement or age-stereotype claims.

**Three adjectives:** woodland · clear · deliberate.

**Signature interaction:** a tap cycles a square tent → grass → blank, and the tent *settles*
with a small squash. When a row or column reaches its target count, that line gets a soft
light sweep, so the player sees progress without a number changing alone.

## 2. Color tokens

| Token | Hex | Use |
| --- | --- | --- |
| `bg` | `#F4F8EF` | Page paper behind everything |
| `surface` | `#FDFBF3` | Blank playable grass cells, celebration tiles |
| `surface_alt` | `#E1ECDE` | Secondary buttons (light moss) |
| `ink` | `#273F37` | Headings, body text, rule notes, cell outline on focus-free states |
| `ink_muted` | `#52665D` | Supporting text, disabled labels |
| `accent` | `#2E6955` | Eyebrow, matched counts, primary button, focus ring |
| `accent_ink` | `#FFFFFF` | Text on primary (accent) buttons |
| `success` | `#2E6955` | Completed-status line (same hue as accent, paired with the word "complete") |
| `error` | `#9A5244` | Violation status copy (paired with a text message) |
| `focus` | `#2E6955` | 3 px ring drawn outside the control |
| `tent` | `#F4DCCB` (tile), `#CB7957` (canvas) | Occupied cell and drawn tent |
| `tree` | `#CCE0D1` (tile), `#2E6955` / `#78A489` (canopy) | Fixed trees |

Hover/pressed tints are derived, not separate brand colors: primary hover `#245341`, primary
pressed `#1C4236`; secondary hover `#CFDDCA`, pressed `#BFD2BC`; disabled fill `#DCE4D9`; cell
hover `#F7F4E6`, pressed `#EEEAD8`; tent hover `#EFCDB8`, pressed `#E9BFA5`.

**Contrast (WCAG 2.x, computed):**

| Pair | Ratio | Pass |
| --- | --- | --- |
| ink on surface `#273F37` / `#FDFBF3` | 10.94 : 1 | AA |
| accent_ink on accent `#FFFFFF` / `#2E6955` | 6.43 : 1 | AA |
| error on surface `#9A5244` / `#FDFBF3` | 5.53 : 1 | AA |
| ink_muted on bg `#52665D` / `#F4F8EF` | 5.71 : 1 | AA |
| disabled text `#52665D` on `#DCE4D9` | 4.72 : 1 | AA |
| focus ring accent on bg | 5.97 : 1 | AA (non-text 3:1) |

State is never color-only: a tent is a drawn triangle, grass is a three-tuft mark, a fixed tree
is a drawn pine with a trunk, and every line count is printed. Matched counts also change text
color and gain the word "ok" (the font has no check glyph), and the status line says "Camp complete" or names the conflict in words.

## 3. Typography scale

System face (no bundled fonts).

| Role | Size | Weight | Use |
| --- | --- | --- | --- |
| Eyebrow | 16 px | regular, uppercase | "QUIET CAMP / TENTS AND TREES" |
| Title | 27 px | regular | "Find a place for every tent." |
| Heading | 16 px | regular | Clearing name line |
| Body | 16 px | regular | Instruction paragraph, status line |
| Feedback | 16 px | regular | Progress totals line, button labels |
| Caption / rule note | 16 px | regular | Footnotes |
| Cell digit (counts) | 19 px | regular | Row and column counts |

## 4. Spacing & layout

- Base unit 4 px; vertical rhythm 11 px between blocks.
- Outer side gutter 16 px; top 20 px; bottom 26 px. No horizontal scroll at 320 or 414 px.
- Board cell gutter 3 px. 5 × 5 cells are 56 px; 6 × 6 cells are 49 px.
- Minimum touch target 48 px; buttons, toggle and navigation are 54 px tall.
- Button row gap 8 px. Board is centered in its own container.

## 5. Components

- **Board cell** (`CampCell`, a `Button`): 10 px rounded rect, 1 px `#A7C0AB` border. Blank
  grass uses `surface`; tent uses `tent` tile; fixed tree uses the tree tile and is disabled.
- **Count labels**: 19 px digits in a fixed square; accent when satisfied, ink otherwise.
- **Primary button** ("Next clearing"): accent fill, white text, 12 px radius, 4 px soft shadow
  that drops to 0 when pressed. Hover `#245341`, pressed `#1C4236`, disabled uses the flat
  disabled fill.
- **Secondary button** (Undo, Restart, Previous, Copy): `surface_alt` fill, ink text, same
  radius and shadow. Hover `#CFDDCA`, pressed `#BFD2BC`.
- **Reduce motion toggle** (`CheckButton`): 54 px tall, in the controls area under Undo and
  Restart, ink text.
- **Focus** (all controls): 3 px accent ring drawn 3 px outside the control, no fill.
- **Status banner**: one line under the totals; muted while open, accent with "Camp complete!"
  when solved.

## 6. States

- **Idle**: flat paper cells, no outline.
- **Hover** (desktop/pointer): one step darker tint; no movement.
- **Pressed / selected**: a 90 ms dip to 0.92 scale on the tapped cell.
- **Related / peer highlight**: none in v0.2 (the line sweep is the only group feedback).
- **Conflict**: the tapped tent cell shakes once, and the existing text cue ("Two tents touch",
  "Too many tents in row n") stays on screen.
- **Completed group**: a row or column whose count has just reached its target gets a 35 ms
  stagger light sweep across its cells.
- **Solved**: every cell gets the sweep, then a soft burst of 22 small tiles in accent, forest
  pale and paper colors. The burst is skipped when reduced motion is on.

## 7. Motion system

Shared timings from `scripts/motion.gd` (copied from the store-catalog template). All motion is
visual only and goes through `offset_transform_*` or `modulate`; game state changes first.

| Name | Trigger | Duration | Easing | Property |
| --- | --- | --- | --- | --- |
| press | tap a cell | 90 ms | back / out | `offset_transform_scale` 0.92 → 1 |
| pop | tent, grass or blank placed | 180 ms | back / out | scale overshoot 1.16 × 0.90 → 1 |
| shake | placed tent causes a conflict | 260 ms | sine / in-out | `offset_transform_position` x, damped ±7 px |
| sweep | row/column satisfied (and solve) | 35 ms stagger, 260 ms | sine + back / out | scale 1.08 then 1, `self_modulate` lift |
| intro | load level or restart | 16 ms stagger (cap 420 ms), 220 ms | back / out | scale 0.86 → 1, y +10 → 0, alpha 0 → 1 |
| slide | next or previous clearing | 280 ms | cubic / out | board x ±48 → 0, alpha 0 → 1 |
| celebrate | solved | ≤ 1100 ms | cubic / out | 22 tiles, position and alpha, freed after |

**Signature moment:** the tent pop on placement plus the line sweep when a row or column count
is met. Solving adds the celebrate burst; it is restrained, has no flashing, and is removed when
reduced motion is on.

## 8. Reduced motion

A visible "Reduce motion" toggle, saved in `user://settings.json` as `{"reduced_motion": bool}`
and applied on load and on every change. When on: every motion call applies its final state
instantly with no tweens, the solve burst is not created, and nothing flashes. Stored boards and
progress are not affected by this setting. Default is off.

## 9. Haptics intent & accessibility & icon/screenshot

- **Haptics:** light patterns for tap, place, mistakes and solve, each switchable with Vibration; see § Sound and haptics.
- **Accessibility checklist:** native `Button` for every cell with a row/column accessible name;
  fixed trees disabled and named; 48 px minimum targets; focus ring on every control; counts
  printed as numbers; motion can be turned off; no timer.
- **Known gap:** grid positions are not yet a fully accessible play route. VoiceOver, TalkBack
  and large text need direct user testing before any release.
- **Icon:** existing `icon.png` (terracotta tent beside a tall pine on sage paper). The palette
  above uses the same greens and terracotta, so the game matches the icon.
- **Screenshots:** first 5 × 5 clearing with counts; a marked grass cell; a text-explained
  diagonal conflict; a 6 × 6 solved clearing. These are future device captures, not existing
  assets.

## 10. QA checklist

1. Every tap changes state immediately; motion never delays a count, status or save.
2. A conflict shakes the tapped tent and the text cue matches the rule (touch, too many, pairing).
3. A row or column count reached sweeps only its own cells; undo does not replay a celebration.
4. Solving plays the sweep and burst once; undoing and redoing does not replay the burst.
5. Reduced motion on: no tween is left running and every cell rests at scale 1, offset 0.
6. Reduced motion survives a restart of the app (settings file).
7. Layout holds at 320, 375, 414 and 768 px wide, in portrait and landscape, with 150% text.
8. Focus ring visible on every control with a keyboard or controller.

## Evidence boundary

Uniqueness and constraint tests are not commercial or age-specific validation. Motion and
reduced-motion settings are not usability evidence for adults 40+. This is a GF-006
**hypothesis**. See [experiment brief](../../docs/research/next-game-experiments-2026-11-22.md).

## Sound and haptics

- **Voice:** wooden marimba in C major, original sounds synthesized by `tools/store_catalog/sfx.py` (no samples). Mid-range only (about 250 Hz to 4.5 kHz), soft attack, quiet peaks; the solve is the loudest moment, the tap the quietest.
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

A calm Tents & Trees clearing where every pine gets its own tent and you can check each step yourself; for adults 40+ (primary band to test: 50–64, unverified), with no timer and no score penalty.

## Core loop

```
 read board  -->  decide  -->  act  -->  feedback  -->  solve  -->  next
 (trees,        (which        (tap: tent,   (tent pops; count    (all counts,     (Next
  row and        square can    grass,        shows "ok"; line    no touching,     clearing
  column         hold a tent?) blank;        sweeps; conflict    pairing:         or
  counts)                      Undo,         shakes + text;      "Camp complete", Today's
                               Restart,      Hint nudges,        burst, badge)    board)
                               Hint)         then reveals)
```

## Level plan

Source: the 60 entries in `scripts/level_factory.gd`, read directly. Sizes and tree counts by clearing:

| Clearings | Size | Trees | What is new |
| --- | --- | --- | --- |
| 1–4 | 5 × 5 | 3–4 | One tent per tree, no touching (diagonals included), row and column counts. A zero count appears in clearing 1. |
| 5–8 | 6 × 6 | 4–5 | First 6 × 6 board (clearing 5). |
| 9–14 | 5 × 5 | 3 | Lowest tree count in the set; a run of six 3-tree boards. |
| 15–22 | 5 × 5 | 4 | First count of 3 in a line (clearing 15). |
| 23–28 | 5 × 5 | 5 | First clearings where a tree has only one open square beside it at the start (24–25); a count of 3 in a line (24). |
| 29–36 | 6 × 6 | 4 | 6 × 6 with four trees. |
| 37–48 | 6 × 6 | 5 | Counts of 3 again (38, 41, 46). |
| 49–60 | 6 × 6 | 6 | Largest boards; counts of 3 in 56, 57, 59, 60. |

**Introduce, test, combine (L5), as measured from the data.** The order does not follow that pattern. All three rules are present from clearing 1 and combined from the start. The first clearing where one tent serves two trees is clearing 3 (also 9, 12, 15–17, 22–24, 28, 33, 34). Diagonal-neighbour trees first appear in clearing 3, and the forced single-square tree in 24–25. So a rule is not shown alone before it is combined. This is a gap against L5.

**Breathers (L6).** The difficulty score of a board is solver effort: the number of tent placements a tree-by-tree backtracking search makes over the whole board, with no early stop, trees in the order the board lists them (`difficulty()` in `tools/levelgen/quiet-camp.py`; `tests/test_breathers.gd` counts the same placements). Board 1 is among the three easiest (score 3). Breathers sit at boards 10, 18, 27, 36, 45 and 54, one in each window 8–10, 17–19, 26–28, 35–37, 44–46 and 53–55. Each breather scores below the mean of the up to four same-band boards before it and below the board after it:

| Breather | Score | Before (same band) | After |
| --- | --- | --- | --- |
| 10 | 3 | 4 (board 9 only: shorter comparison, band starts at 9) | 4 |
| 18 | 3 | 5 (boards 14–17) | 5 |
| 27 | 3 | 7.25 (boards 23–26) | 9 |
| 36 | 4 | 5 (boards 32–35) | 5 |
| 45 | 5 | 6.5 (boards 41–44) | 7 |
| 54 | 5 | 10.25 (boards 50–53) | 12 |

Size bands run 5 × 5 (boards 1–4), 6 × 6 (5–8), 5 × 5 (9–28), 6 × 6 (29–60). The order keeps these bands as they were; they are not re-sorted by size. Breathers are compared only within their band. The order is fixed: `python3 tools/levelgen/quiet-camp.py --reorder` moves the existing entries as whole text, checks that the set of boards is unchanged and that each board has exactly one solution, and then writes the file. Two tests pinned boards by index and were updated: `test_rules.gd` (the false-positive example now uses board 2, where it exists) and the tree cell used in `test_progress.gd`, `test_scene.gd` and `test_rules.gd` (now cell 3). The clearing-by-clearing notes above and the L5 paragraph describe the pre-L6 order and no longer match the numbers; the size bands still hold.

**Names (L9).** 60 clearing names, all distinct, 7–18 characters each (for example "First clearing", "Tin mug", "Last light"). There are no themed packs yet (garden, harbor, winter).

## Content runway

- **Estimate, not measured:** about 4 minutes for a 5 × 5 clearing and about 7 minutes for a 6 × 6 clearing, with the hint and undo time included.
- **Calculation:** 28 boards of 5 × 5 × 4 min = 112 min; 32 boards of 6 × 6 × 7 min = 224 min; total 336 min, about **5.6 hours**.
- **Target (L7):** 10 hours at 15 minutes a day, which is 600 minutes. At 15 minutes a day the 60 boards last about 22 days on these estimates.
- **Result:** the current estimate **falls short** of 10 hours by about 4.4 hours. It reaches the target only if an average board takes about 10 minutes. Until a median solve time is measured on players, treat this as an open gap.
- **Daily board:** it reuses the same 60 boards and adds no new content. Its index walks the whole set before any board repeats (60 days), so it does not extend the runway.

## Hints, daily board and badges

**Hints (G8).** The Hint button works in two presses on the same board. The first press (a "nudge") points at a wrong mark, a tree whose only open square is its tent, or the row or column that must fill, and it moves focus to that square. Nothing on the board changes. A second press with the board unchanged reveals one correct tent through the normal tap path, so Undo removes it. Hints are free, unlimited, and never scored. Each reveal is counted per clearing on this device and shown in the solve message ("Solved with 2 hints."). Logic is in `scripts/hints.gd`; counting is in `scripts/hint_log.gd`.

**Today's board (P3).** The "Today's board" button plays `Daily.index_for(Daily.today(), 60)`. It is a session copy: the journey position and unlocked clearings are saved aside and are written back unchanged when the player taps "Back to my boards". While the daily board is open, Previous and Next are disabled, and the saves write the journey copy. Solving it calls `Daily.record_solve(today)`, and the label under the button reads `Daily.status_text(today)` ("Today's board is solved." after a solve). Hints in this session use the key `daily-<date>`. The streak forgives one missed day (`scripts/daily.gd`).

**Known gap:** the marks on today's board are kept only while the session is open. Leaving the board or closing the app clears them. Today's solve is still recorded.

**Badges (P2, P4).** Solving a journey clearing calls `Milestones.record(index, 60)` once. A new badge (First Ten, Quarter Hundred, Half Hundred, or Every Board) appends a line to the solve message. A label under the heading shows `Milestones.badges_text(60)` and `Milestones.next_text(60)`, joined by "  •  ". Daily solves never count toward badges.

## Events

The checklist asks for these events. The game collects **no analytics**: nothing is sent off the device, and measurement uses App Store Connect and Play Console reports (installs, first opens, retention, crashes). The events below are the code paths where each would be recorded if an analytics plan is added later.

| Event | Where in code | Notes |
| --- | --- | --- |
| First launch | `scripts/main.gd` `_ready()` through `Progress.load_saved()`, which returns `fresh()` when no save file exists | Also measured by store reports. |
| Level start | `main.gd` `_load_level()`, called from `_ready`, `_next`, `_previous`, `_enter_daily` and `_leave_daily` | Journey clearings and today's board. |
| Level solve | `main.gd` `_set_mark()` calls `_on_solved()` on the first move that makes `Rules.complete` true | Journey: `Milestones.record`. Daily: `Daily.record_solve`. |
| Level quit | None. The app has no reliable quit hook; progress is saved on each change by `_save()` | Not measured in the game. |
| Hint | `main.gd` `_hint()` through `HintLog.step`: "nudge" on the first press, "reveal" (counted by `HintLog.add`) on the second | |
| Daily play | `main.gd` `_enter_daily()` (start) and `_on_solved()` in daily mode (solve) | |
