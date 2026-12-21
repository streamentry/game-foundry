# Hitori Grove — visual system v0.3 (quiet ink on a paper grove)

> **Telemetry:** Configured native releases send minimal first-party usage statistics (such as app opens, sessions and active days) to count monthly active devices (a proxy for MAU). Collection is on by default with a Settings off switch; builds without telemetry configuration, Web exports and forks send nothing. No user content is sent. See [Game Foundry telemetry policy](../../docs/TELEMETRY.md).

## 1. Positioning and emotional promise

A quiet grove of numbers. The player shades repeats, keeps a single white path open, and
the board settles into calm order. Never implies cognitive or health benefit.

**Three adjectives:** hushed · botanical · exact.

**Signature interaction:** a tap cycles a square Shade → Keep note → Plain, on a paper board.
A shaded square is printed as an inked block (dark, with brushed strokes and the number knocked
back, marked "×"); a kept square stays paper and says KEEP under its number; a plain square stays
paper with no mark. The three states are a block with a ×, a word and nothing, so they read
without colour. The board is the object: a paper card with a faint grain, set on the dark forest
ground of the icon.

## 2. Colour tokens

The screen keeps the icon's deep forest ground and mint text. The board is paper and ink.

| Token | Hex | Use |
| --- | --- | --- |
| `bg` | `#0F2A1F` | Screen background |
| `surface` | `#173A2B` | Disabled buttons |
| `surface_alt` | `#22503C` | Secondary button |
| `paper` | `#F3EEDD` | Plain (unshaded) square |
| `paper_card` | `#D9D1B8` | Board card behind the squares, with grain |
| `paper_edge` | `#8E8666` | Plain square border |
| `ink_board` | `#1A2A21` | Digits on paper, focus ring on paper squares |
| `block` | `#0C1B14` | Shaded square: inked block, brushed strokes |
| `block_numeral` | `#86A08F` | Knocked-back digit on a shaded square |
| `ink` | `#E6F2DF` | Headings, body text on the screen |
| `ink_muted` | `#A8C6B0` | Captions, helper text |
| `ink_disabled` | `#7A9784` | Disabled navigation text: dimmer than enabled, 4.8:1 on `bg` |
| `accent` | `#A6E05A` | Primary button fill, selection glow, solved sweep |
| `accent_ink` | `#0B1F16` | Text on accent |
| `success` | `#7BD9A0` | Solved status text and celebration tile |
| `error` | `#FF9D8A` | Conflict status text and conflict outline |
| `focus` | `#F5E68A` | Keyboard/gamepad focus ring (3 px) |

**Contrast (WCAG 2.x, computed):**
- `ink` on `surface` 10.81:1; `ink` on `bg` 13.22:1; `ink` on `surface_alt` 7.95:1
- `ink_board` on `paper` 12.94:1; `ink_board` on `paper_card` 9.85:1; `block_numeral` on `block` 6.6:1 (also clears 4.5:1 for the 20 px digits of 6×6 boards)
- `paper_edge` on `paper` 3.1:1 (non-text border); `focus` on `block` 14.0:1
- `accent_ink` on `accent` 10.99:1
- `error` on `surface` 6.23:1; `error` on `bg` 7.61:1
- Also: `ink_muted` on `bg` 8.29:1; `success` on `surface` 7.32:1; `focus` on `bg` 12.08:1

Every state is never colour-only: shaded = solid block with knocked-back digit and brushed strokes;
kept = paper with the word KEEP under the digit; plain = paper with no mark. The words "shaded", "marked keep"
and "unmarked" stay in each square's accessibility name. Conflict = `error` text plus the status
sentence; solved = status sentence plus celebration.

## 3. Typography scale (px, system sans)

| Role | Size | Weight |
| --- | --- | --- |
| Kicker (`HITORI GROVE / QUIET INK`) | 12 | bold |
| Title (`Leave only one of each.`) | 27 | bold |
| Heading (round line) | 16 | semibold |
| Body / status | 15–16 | regular |
| Button label | 16 | semibold |
| Cell digit | 24 (scales down to 15 on 6×6 and 7×7) | bold |
| Caption / footnote | 13 | regular |

## 4. Spacing and layout

- Base unit 4 px. Side margin 18 px, top/bottom 24 px. Column rhythm 12 px.
- Cell grid: n columns (n = 4 to 7 by level), 4 px gap. Cells are 77 px on 4×4 and shrink on larger boards so the grid plus the settled-line ticks fits a 360 px content width: the grid gets 336 px, and the 20 px tick column with its 4 px gap takes the rest (64 px on 5×5, 52 px on 6×6, 44 px on 7×7), never below 44 px.
- Settled-line ticks: a 20 px-wide column of ✓ marks right of the grid (one per row) and a row of them below (one per column), 4 px gaps, 16 px text in accent green, 24 px tall under the grid. A tick shows only when that line has no repeated unshaded number; it never claims the line is solved. Caption under the board area at 16 px, muted ink.
- Minimum touch target 48 px (cells 77 px, buttons 54 px, check toggle 48 px high).
- Layout scrolls vertically on short screens; nothing shrinks below 48 px.

## 5. Components

- **Board card:** `paper_card` panel, 10 px radius, with a faint fixed-seed grain under the squares. It has no layout margin: its frame is drawn 4 px beyond the grid, in the gap the ticks use, so the ticks stay aligned with the rows and columns.
- **Board cell:** 6 px corner radius, 2 px border, states below.
  Focus: 3 px ring, `focus` on a shaded square, `ink_board` on paper squares.
  - Plain: `paper` fill, `paper_edge` border, `ink_board` digit.
  - Shaded: `block` fill, `block` border, brushed strokes (5 % white diagonals), `block_numeral` digit.
  - Keep: `paper` fill, `ink_board` digit, with KEEP text under it.
- **Given/clue cells:** no separate given state; every digit is a clue and is always tappable.
- **Primary button** (Next puzzle, only after a solve): `accent` fill, `accent_ink` text, radius 12.
  - normal `accent` · hover `#B8E86E` · pressed `#8FC94A` · focus 3 px `focus` ring · disabled: `surface` fill, `ink_muted` text.
  - Hitori has no number or tool pad: the board is the input, so before a solve no button is filled. This is a deliberate choice for this round, not an omission.
- **Tonal button** (Undo, the one tonal action in the row): `paper_card` fill, 1 px `ink` border, `ink_board` text, radius 12, 54 px tall; hover lightens and pressed darkens the fill slightly · focus ring · disabled: `surface` fill with `ink_muted` border and text.
- **Secondary button** (Hint, then Restart last): one compact outline row beside Undo, in the order Undo, Hint, Restart: transparent fill, 2 px `ink` border, `ink` text, radius 12. hover and pressed add an 8 % and 16 % `ink` veil · focus ring · disabled border and text `ink_muted`.
- **Navigation** (Previous, Next before a solve, Today's board in one flow row, 16 px apart, wrapping rather than clipping at +30 % text; Copy challenge on its own): quiet text style, no fill or border, `ink_muted` text (disabled: `ink_disabled`, so an unavailable step reads dimmer), 54 px hit area, 8 % and 16 % `ink` veil on hover and press, focus ring.
- **Reduce-motion toggle:** `CheckButton` labelled "Reduce motion", `ink` text, 48 px high.
- **Panels:** no raised cards on this screen; the board sits directly on `bg`, on the paper card described above.
- **Status banner:** the status label, 15 px `ink`; blank when there is nothing to report (the rules are stated once, in the headline paragraph); the chapter line and the badge line sit under the heading in muted ink; conflict sentences switch to `error`,
  solved to `success`.

## 6. States

- **Idle:** plain squares, no highlight.
- **Selected (tap in progress):** the square dips to 92 % (press), then holds its new state.
- **Related / repeats:** after a tap or keyboard focus, the other copies of that number in its row and column show a small ringed dot in the top-right corner (`scripts/peer_dot.gd`, `Rules.peers`). A shape, not colour; hidden on a solved board. The status line adds "Number N: K more unshaded in this row and column." when K > 0 and there is no conflict.
- **Conflict:** the tapped square shakes once; status turns `error` and names the rule
  ("Two shaded squares share a side", "Shade duplicate numbers ...").
- **Settled line:** a ✓ beside each row and under each column whose unshaded squares hold no repeated number (`Rules.settled_lines`), with a caption saying exactly that. It does not claim the line is solved. A tap that newly settles a line plays the `chime` event, except on the solving tap.
- **Solved:** every square sweeps in a lime wave, then a small celebration of tiles drifts
  from the board; status turns `success` and the "Next puzzle" button enables. Each
  shaded square shows a drawn leaf in place of its "×" (the number stays).

## 7. Motion system

| Name | Trigger | Duration ms | Easing | Property |
| --- | --- | --- | --- | --- |
| press | tap a square | 90 | BACK out | `offset_transform_scale` 0.92 → 1 |
| pop | square value changes | 180 | BACK out | `offset_transform_scale` 1.16/0.90 → 1 |
| shake | tap creates a conflict | 260 | SINE in-out | `offset_transform_position` x |
| sweep | puzzle solved | 35 stagger / 260 | SINE out / BACK out | scale 1.08 → 1, `self_modulate` glow |
| intro | level load / restart | 16 stagger / 220 | BACK out / CUBIC out | scale, position, alpha |
| slide | next / previous level | 280 | CUBIC out | board `offset_transform_position` x ±48, alpha |
| celebrate | puzzle solved | ≤ 1100 (22 tiles) | CUBIC out | position, rotation, alpha |

**Signature moment:** a solved grove. The board sweeps a lime wave through the squares,
then a few small leaf-like tiles drift away from the grid over about a second.

The solved-board leaves are static: they appear at once with no tween, so Reduced motion
needs no change for them.

## 8. Reduced motion

Every motion becomes instant: final state set synchronously, no tweens, no sweep, no
celebration, no shake, no slide. Nothing flashes. The setting persists in
`user://settings.json` as `{"reduced_motion": bool}` and applies on load and on toggle.

## 9. Haptics, accessibility, icon and screenshots

- **Haptics:** light patterns for tap, place, mistakes and solve, each switchable with Vibration; see § Sound and haptics.
- **Accessibility checklist:** 48 px targets; `accessibility_name` on every cell and button;
  focus ring on every control; text cues for every state; reduce-motion toggle; no timer.
  Pending: VoiceOver/TalkBack, 200 % text and real-device contrast checks.
- **Icon:** existing icon kept (dark forest, mint digits, lime leaves). The palette here is
  taken from it, so the in-game look is the same family.
- **Screenshots:** a fresh board (plain squares), a board with shaded squares and a conflict
  status, and a solved board with the "Next puzzle" enabled.

## 10. QA checklist

1. Board renders at 414×896 with no clipped digits, buttons or status text.
2. Every state (plain, shaded, keep, conflict, solved) is distinguishable without colour.
3. Focus ring is visible on each button and cell when navigating with the keyboard.
4. Tapping a cell changes state immediately; animation never delays the state.
5. Reduce motion on: no tweens run after a tap, a level change or a solve.
6. Undo and Restart restore state and stay reachable while animations run.
7. Solved board shows the success status and unlocks "Next puzzle" without a flash.
8. Tests: rules, progress, scene and motion all exit 0 with no SCRIPT ERROR lines.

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

## Promise

Hitori Grove gives an adult who likes quiet logic one fair grid to settle, with one answer per board, no timer and no score penalty, for adults 40+ (primary band to test: 50–64, unverified).

## Core loop

```
read the board: 4 to 7 squares a side, each square a number
        |
        v
decide: which repeated number must be shaded, so that no two shaded squares touch
        and the white squares still form one connected path?
        |
        v
act: tap a square (Shade -> Keep note -> Plain), or Hint, Undo, Restart
        |
        v
feedback: a tap that breaks a rule shakes and the status line names the rule;
          a Hint press points at a row or column first, then shades one square
        |
        v
solve: no repeated white number in any row or column, shades never touch,
       white path connected  -->  lime sweep, celebration
        |
        v
next: Next puzzle (journey), or Today's board (one shared board a day)
```

## Level plan

Eighty-four authored boards, read from `scripts/level_factory.gd`. Each has one shade set, proven to be the only answer by the exhaustive solver in the repository's `tools/levelgen/hitori-grove.py`, and each is decided by the deduction rules in `scripts/level_plan.gd`. The rules never change. `tests/test_levels.gd` and `tests/test_level_symmetry.gd` check each board, and `tests/test_level_plan.gd` checks the schedule.

**Ideas are solving techniques.** A board's ideas are the techniques its deduction solver needs: remove one technique and the solver no longer decides every square. The techniques, all sound:

- **core:** a shaded square has no shaded neighbour, a white number shades its other copies in its row and column, and an unshaded square whose shading would cut the white squares apart stays white. Connectivity is part of the basic rules.
- **sandwich:** a number between two matching numbers in a line stays white.
- **pair:** two matching numbers side by side in a line leave one of them white, so every other copy of that number in the line is shaded.

Plus two board properties: the size (5×5, 6×6 or 7×7 each have a tag) and **dense** (the answer shades at least 33% of the squares, computed from the solution).

A triple (three matching numbers in a line) was tried as a fourth technique and dropped: pair and core already derive everything it would add, so removing it never stops a board from being solved. Triples appear in many boards but never as a needed idea.

| Board | Idea introduced | Notes |
| --- | --- | --- |
| 1 | core | 4×4 only, decided by core alone. |
| 12 | 5×5 | First 5×5 board. |
| 24 | 6×6 | First 6×6 board. |
| 36 | sandwich | |
| 48 | dense | First board whose answer shades at least a third of the squares. The 7×7 candidates in the pool had none, so dense sits in the 6×6 band. |
| 60 | 7×7 | First 7×7 board. |
| 72 | pair | |

Gaps between introductions: 11, then 12 each time. The last idea arrives at board 72, which is at least N − 12 = 72. Each board adds at most one new idea, and the two boards after each introduction use it again.

- **Breathers:** boards 9, 18, 27, 36, 45, 54, 63, 72 and 81 are breathers, one in each window 8–10, 17–19, … 80–82. Difficulty is the solver effort of each board's uniqueness proof (the search-node count of the row-major backtracking solver in `tools/levelgen/hitori-grove.py`, `difficulty()`, stopping after 2 answers). It is computed from the numbers alone, and `tests/test_breathers.gd` recounts it in GDScript. A breather is below the average of up to 4 earlier boards of its size band and below the board after it (same band only). Efforts: board 9 (89 nodes, next 176), 18 (122 / 427), 27 (133 / 509), 36 (128 / 859), 45 (354 / 1465), 54 (698 / 2520), 63 (229 / 1492), 72 (922 / 4114), 81 (1989 / 9859). Effort is a proxy: it has not been measured in play.
- **Names:** 84 names, all distinct, 8 to 14 characters, drawn from grove, orchard, harbor and winter words.

## Content runway

Estimates only; no solve time has been measured in play.

| Board size | Boards | Estimated minutes per board (unmeasured) | Subtotal |
| --- | --- | --- | --- |
| 4×4 | 11 | 2 | 22 min |
| 5×5 | 12 | 4 | 48 min |
| 6×6 | 36 | 7 | 252 min |
| 7×7 | 25 | 10 | 250 min |
| **Total** | **84** | | **572 min ≈ 9.5 hours** |

The checklist target (L7) is 600 minutes. **The runway falls 28 minutes short** of it at this mix (about 5%). Matching the target would need roughly three more 7×7 boards or a longer per-board estimate. Today's board draws from the same 84, so it adds no new content.

### Content pipeline (L8)

`python3 tools/levelgen/hitori-grove.py --fresh SEED [--count 20] [--out PATH]` makes new boards
from any seed with the same builder and checks (exactly one answer that the generated shade set
matches, the deduction rules decide every square, no shipped board under rotation or reflection,
unused names). It never writes into `games/`; `--out` writes JSON only where the caller points.
Fresh boards skip the idea schedule and breather rule, and use sizes 4, 5 and 6 in turn (7×7 is
left out for speed). Result line, for seed 777001: `FRESH hitori-grove seed=777001 made=20
verified=20 shipped_duplicates=0 seconds=2.1`. Running without `--fresh` writes the same factory
file as before, byte for byte.

## Hints, daily board and badges

- **Hints** (`scripts/hints.gd`, `scripts/hint_log.gd`): a two-press hint. The first press names the next step without changing the board. A shaded square that the answer keeps white, or a keep note on a square the answer shades, is pointed out first. Otherwise a repeated number whose other copies are already white is named as the next shade; failing that, the row or column with the most repeats still undecided is named with how many squares remain. The second press on the same board shades that one square through `_set_entry`, so Undo removes it. Hint is disabled once the board is solved. Reveals are counted per board on this device and shown as "Solved with N hints." Journey hints use the board's index (0 to 83) as their key; daily hints use `Daily.level_key(today)`.
- **Today's board** (`scripts/daily.gd`, `scripts/main.gd` `_toggle_daily`): one board per local date, `Daily.index_for(today, 84)`. Pressing it copies the journey state, plays the daily board in that copy, and disables Previous and Next. The saved journey, its position and its unlocked boards are never written while the daily board is open. **Back to my boards** returns to the journey board. The label under the button shows `Daily.status_text`, refreshed after each solve. A solve calls `Daily.record_solve`; the streak forgives one missed day.
- **Badges and next goal** (`scripts/milestones.gd`): each journey solve calls `Milestones.record(board index, 84)`, and a new milestone line is added to the solve message. A line under the heading shows the badges earned and the next goal, joined by "  •  ". Badges come at 10 (First Ten), 25 (Quarter Hundred), 50 (Half Hundred) and at all 84 boards (Every Board). Daily solves do not count toward badges.
- **Undo and solves (G4):** each undo history item holds the marks and the unlocked count from before the move, so Undo after the move that solves a journey board also re-locks the next board. The solve record is idempotent (`Milestones.record` per board, `Daily.record_solve` per date), so re-solving after an undo does not count twice. `tests/test_undo_fuzz.gd` covers both 1,000 random taps and 60 completing moves, comparing the full state after each undo.

- **First-board coach** (`scripts/coach.gd`, `scripts/main.gd` `_build_coach`): a three-step line above the board on the first board only (journey board 1, not a daily board) until it is finished. Step 1 asks the player to shade a repeated number; a shade moves to step 2, which asks for a keep mark; a keep mark moves to step 3, which asks them to finish the board. Each step advances only on the matching move made through `_set_entry`, and solving the board finishes the coach. "Skip" (88 x 48 pt) hides it at any step. Finishing or skipping saves `coach_done` in `user://settings.json` next to `reduced_motion`, so it never returns. A missing or non-boolean `coach_done` counts as not done, and an older file with only `reduced_motion` still loads. The step is not saved: a player who quits mid-way sees step 1 again on the next launch.

## Events

The game collects no game-specific event-funnel analytics. Store reports provide installs and crashes; shared first-party telemetry provides monthly active device counts. The events below are named by the checklist (E2); the game does not send any of them.

| Event | Where it happens in code |
| --- | --- |
| First launch | `main.gd` `_ready()`: the save file is absent, so `Progress.load_saved()` returns a fresh state. |
| Level start | `main.gd` `_load_level()`, called on launch, Previous, Next, Today's board and Back to my boards. |
| Level solve | `main.gd` `_set_entry()` calls `_on_solved()` on the first solve of a board; the solved branch of `_refresh()` shows it. |
| Level quit | No hook. The app has no quit handler, and Previous and Next change the board without a separate quit event. |
| Hint | `main.gd` `_hint()`, with the `HintLog.step()` result: nudge, reveal or mistake. |
| Daily play | `main.gd` `_enter_daily()` (start) and `_on_solved()` in daily mode (solve, `Daily.record_solve`). |
