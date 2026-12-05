# Ripple Rooms — design system (v0.2, feel pass)

## Promise

Ripple Rooms gives a calm 4×4 puzzle of irregular rooms to a player who likes to reason about
spacing: each room takes 1 through its size once, and equal numbers in one row or column must
have room between them. Audience: adults 40+; primary band to test: 50–64, unverified.

## 1. Positioning and emotional promise

A calm pond of rooms: each irregular room fills with its numbers, and each finished room ripples outward. No timer, no streaks, no health or cognition claims, no age stereotypes. Picking a square and a number should feel quiet and deliberate, and a completed room should feel like a small, earned ripple.

**Three adjectives:** modular · tidal · patient.

**Signature interaction:** when a room is completed, its squares sweep a warm glow in reading order, 35 ms apart, like a ripple crossing the room. A solved board repeats the sweep across all cells and adds a short burst of soft tiles.

## 2. Color tokens

Derived from the icon: navy-to-blue gradient, cream tiles and light-blue rings.

| Token | Hex | Use |
| --- | --- | --- |
| `bg` | `#F3F7FB` | Screen background (pale water) |
| `surface` | `#FBF4E3` | Cream tile; room tint 2; celebration piece |
| `surface_alt` | `#D3E8F7` | Secondary buttons; room tint 1 |
| `ink` | `#15355A` | Headings, numerals, body text, cell captions |
| `ink_muted` | `#3E5E7A` | Reserved for secondary captions (not yet applied; helper copy uses `ink`) |
| `accent` | `#2F6DA3` | Primary keypad and Next buttons; selected-cell border; kicker |
| `accent_ink` | `#FFFFFF` | Text on `accent` |
| `success` | `#2E6B4F` | Status line when solved (text says "Complete!") |
| `error` | `#A4352F` | Status line on a conflict (text says "Duplicate ... too close") |
| `focus` | `#8A5A00` | 3 px focus ring on every focusable control |
| `rule` | `#6F8CA6` | 1 px cell and button borders (non-text contrast) |
| `glow` | `#FFF3C4` | Warm tint used by the completion sweep (state tint only) |

Room tints (cell backgrounds, cycled by room index): `#D3E8F7`, `#FBF4E3`, `#BFDDF2`, `#F4E4C1`, `#E0ECF6`.

**WCAG contrast (computed):**
- ink on surface 11.34:1; ink on bg 11.55:1; ink on surface_alt 9.86:1; ink on the room tints 8.79 to 10.36:1
- accent_ink on accent 5.47:1
- error on surface 6.12:1; error on bg 6.24:1
- success on bg 5.85:1
- accent on surface 4.99:1 (kicker text)
- focus on bg 5.51:1; rule on surface 3.20:1 (non-text border, meets 3:1)

**State is never color-only:** a given is a 2 px ink border, a locked control and the word "fixed" in its caption (`2 fixed`); the selected cell gets a 3 px accent border; room edges are 3 px where a room ends and 1 px between squares of the same room, so room shapes read without colour; room tints are also named by the letter in each caption; conflict and solved are carried by status text ("Duplicate room digit...", "Complete!"), not only by the status color.

## 3. Typography scale

The default theme font is used with no custom font files (regular weight).

| Role | Size px |
| --- | --- |
| Kicker (`RIPPLE ROOMS / DISTANCE`) | 12 |
| Title ("Every number leaves space.") | 28 |
| Heading (`PUZZLE n OF 100 • name`) | 16 |
| Body and rule copy | 15 |
| Info line (selected room) | 14 |
| Helper and footnote | 13 to 14 |
| Button label | 16 |
| Cell caption (value, then room letter and size) | 17 |

## 4. Spacing and layout

- Base unit 4 px. Screen gutters 16 px left and right; top 20 px; bottom 24 px.
- Column separation 12 px; keypad gap 7 px; action row gap 8 px; cell gap 4 px.
- Cells 76 × 76 px (4 × 4 board). Buttons at least 54 px high (above the 48 px minimum).
- Layout is a vertical scroll on short screens; nothing is shrunk to fit.
- Verified at 414 × 896 logical px (portrait, with 1242 × 2688 store-scale capture).

## 5. Components

- **Board cell:** room-tint background, 12 px corner, `rule` border with room edges: 3 px on each side where the room ends (another room or the board edge), 1 px between squares of the same room. Given: `ink` border at least 2 px, disabled, keeps tint, caption says "fixed". Editable: hover lightens 6 %, pressed darkens 8 %. Selected: 3 px `accent` border on all sides. Focus: 3 px `focus` ring.
- **Keypad digits 1 to 4 (primary):** `accent` fill, `accent_ink` label, 12 px corners, raised 4 px shadow (ink at 22 %). Hover +6 % lightness; pressed −8 % lightness with the shadow removed; focus ring; disabled blends 45 % toward `bg`.
- **Secondary buttons (Undo, Erase, Restart, Previous, Copy challenge):** `surface_alt` fill, `ink` label, 1 px `rule` border, no shadow. Same hover, pressed, focus and disabled rules.
- **Next puzzle (primary):** as keypad primary; disabled until the current board is solved.
- **Panels:** no card chrome; sections are separated by 12 px rhythm on the `bg`.
- **Status banner:** 16 px line under the progress count. `ink` by default, `error` on a conflict, `success` when solved. Always carries text.
- **Reduce motion toggle:** a `CheckButton` labelled "Reduce motion", stored in `user://settings.json` as `{"reduced_motion": bool}`.

## 6. States

| State | Shown by |
| --- | --- |
| Idle | Room tint, rule border |
| Selected | 3 px accent border, info line names room and size |
| Related / peer | Same room letter in the caption; no extra highlight (kept minimal) |
| Conflict | `error` status text; the entered square shakes once; every square in the clash (`Rules.conflict_cells`) shows `! ` before its digit and a 3 px `error` border until fixed, and its spoken name ends in "clash" |
| Ripple reach | When the selected square holds k, every other square in its row and column within k steps (`Rules.reach_cells`) shows ` ~` after its room label and is spoken as "in reach"; the info line adds "A k here keeps other ks out of the squares marked ~." |
| Completed room | Sweep of that room's squares with `glow` |
| Solved | Status "Complete!" in `success`, sweep of all squares, celebration burst, Next unlocked |

## 7. Motion system

Shared timings from `scripts/motion.gd`:

| Name | Trigger | Duration ms | Easing | Property |
| --- | --- | --- | --- | --- |
| press | Tap a square (selection) | 90 | Back, ease-out | `offset_transform_scale` 0.92 → 1 |
| pop | Value placed or erased | 180 | Back, ease-out | `offset_transform_scale` 1.16 × 0.90 → 1 (squash and stretch) |
| shake | Entry creates a conflict | 260 | Sine, ease-in-out | `offset_transform_position` x, damped 7 px |
| sweep | Room completed (cells staggered 35 ms) | 260 per cell | Sine out, Back out | scale 1.08 and `self_modulate` to `glow`, then back |
| intro | Board load or Restart (16 ms stagger, capped at 420 ms) | 220 | Back and Cubic, ease-out | scale 0.86 → 1, y 10 → 0, alpha 0 → 1 |
| slide | Next or Previous puzzle | 280 | Cubic, ease-out | x ±48 px to 0, alpha 0 → 1 |
| celebrate | Solved | ≤ 1100 | Cubic, ease-out | 22 soft tiles, fade in the last half, freed after |

Game state updates immediately; every animation only follows it, and every tween ends at its exact rest value.

**Game-specific signature:** the completed-room sweep (ripple across the room in reading order) and the solved burst from the board centre.

## 8. Reduced motion

When "Reduce motion" is on, every motion call becomes instant: cells rest at scale 1, the intro and slide are not played, the sweep applies no tint, and the celebration is omitted entirely. Nothing flashes at any setting; the only glow is a single soft tint per completed room. The setting persists across launches.

## 9. Haptics, accessibility and icon guidance

- **Haptics:** light patterns for tap, place, mistakes and solve, each switchable with Vibration; see § Sound and haptics.
- **Accessibility checklist:** touch targets at least 54 px; each cell has a row, column, fixed-or-editable and value accessibility name; focus rings on all controls; status conveyed by text as well as color; motion toggle present; no timer; no color-only state. Still to verify on device: VoiceOver and TalkBack reading order, 200% text scale, safe areas.
- **Icon:** keep the navy-to-blue field, cream tiles and light-blue rings from `icon.png`. Any screenshot should use the same palette.
- **Screenshots:** 01 (puzzle start with room letters and sizes), 02 (after taps, a room selected), then a completed room and the solved screen once a board is solved on a real device.

## 10. QA checklist

1. All four test files exit 0 with zero failures, no `SCRIPT ERROR`, `Parse Error` or `ERROR:` lines.
2. Every room tint and text pair meets the contrast ratios in section 2.
3. Tap a square: it dips (press) and is selected; placing a value pops it.
4. An entry that breaks a rule shakes once and the status line turns `error` with text.
5. Completing a room sweeps only its squares; solving sweeps the whole board and shows "Complete!" in `success`.
6. "Reduce motion" on: no tween runs on placement, restart or level change; relaunch keeps the setting.
7. At 414 × 896 nothing overlaps or clips; the lower buttons are reachable by scrolling.
8. Real-device check (VoiceOver, TalkBack, 200% text) recorded before any store submission.

## Sound and haptics

- **Voice:** plucked family, CC0 clips from Kenney's sound library (kenney.nl), filtered and levelled by `tools/store_catalog/sfx.py`; exact clips in `assets/sfx/sources.json`. Mid-range only (high-pass 150 Hz, low-pass 6 kHz), soft attack, quiet peaks; the solve is the loudest moment, the tap the quietest.
- **Events** (fired from `scripts/motion.gd`, so they play even with Reduce motion on):

| Event | Sound | Vibration |
|---|---|---|
| tap | soft rollover tick | 8 ms, light |
| place | light pluck | 14 ms |
| error | soft low cue, never a buzzer | two 22 ms pulses |
| row / region / word complete | gentle rising tone | two short pulses |
| solved | confirmation with a pluck | three pulses, the last strongest |
| next / previous level | quiet sweep | none |

- **Control:** separate **Sound** and **Vibration** switches sit under Reduce motion and are saved on the device (`user://feedback.json`). Both default on. The game is fully playable muted; on iOS the ring/silent switch is respected.

## Core loop

```
 read board  ->  decide  ->  act  ->  feedback  ->  solve  ->  next
 (room letters   (tap a       (keypad 1-4,       (status line,   (Complete!,      (Next puzzle,
  and sizes,      square;      Erase, Undo,       room sweep,     badge line,      or Today's
  thick room      inspector    Restart, Hint      shake on a      sweep of all     board)
  edges, givens   names the    twice)             conflict)       squares)
  marked fixed)   room)
   ^                                                                                  |
   '----------------------------------------------------------------------------------'
```

## Level plan

All 100 boards are 4×4 with irregular rooms of 2 to 4 squares. Every board has exactly one
solution under the full rules (exhaustive count in `tools/levelgen/ripple-rooms.py`; `test_levels.gd`
re-checks the structure and the reference answer). The generator is the source of truth:
`python3 tools/levelgen/ripple-rooms.py --write` rebuilds `scripts/level_data.gd` deterministically
(seed 20261129) and runs the plan, breather, uniqueness and symmetry checks before writing.

| Boards | Givens per board | Rooms per board | Solver score |
| --- | --- | --- | --- |
| 1–10 | 6–8 (avg 7.1) | 6–6 (avg 6.0) | 19–34 |
| 11–20 | 6–8 (avg 7.0) | 6–6 (avg 6.0) | 20–61 |
| 21–30 | 6–8 (avg 7.1) | 6–6 (avg 6.0) | 21–52 |
| 31–40 | 4–8 (avg 5.9) | 6–6 (avg 6.0) | 21–45 |
| 41–50 | 4–5 (avg 4.7) | 5–6 (avg 5.5) | 24–65 |
| 51–60 | 2–5 (avg 3.5) | 5–6 (avg 5.3) | 32–129 |
| 61–70 | 3–4 (avg 3.5) | 4–6 (avg 5.1) | 20–260 |
| 71–80 | 0–4 (avg 2.5) | 5–5 (avg 5.0) | 33–638 |
| 81–90 | 0–4 (avg 2.9) | 5–6 (avg 5.2) | 29–226 |
| 91–100 | 3–4 (avg 3.3) | 4–6 (avg 5.1) | 34–406 |

**Core (board 1).** The room rule (1 through the room size, once each) and the distance rule (two
equal numbers in one row or column need more than k squares between them), on rooms of 2 and 3
squares, six or more givens. With the room rule alone no board has one solution, so the two rules
are taught together as one idea.

**Ideas, one at a time (QA L5, G6).** `scripts/level_plan.gd` computes each board's idea tags from
its rooms and givens. Each idea arrives on the board right after a breather, is required on that
board and the next two (test), and is then mixed with earlier ideas. `tests/test_level_plan.gd`
checks that board 1 has the fewest tags, each board adds at most one new tag, gaps between new ideas
are at most 12 boards, the last idea lands at board 88 or later, and every tag has a name.

| Board | Idea | Meaning |
| --- | --- | --- |
| 10 | `room4` | a room of four squares |
| 19 | `clue4` | a given digit 4 |
| 28 | `double4` | two or more rooms of four squares |
| 37 | `sparse` | five or fewer given digits |
| 46 | `few_rooms` | five or fewer rooms |
| 55 | `very_sparse` | three or fewer given digits |
| 67 | `triple4` | three or more rooms of four squares |
| 79 | `no_givens` | no given digits: the board starts empty |
| 91 | `corner` | a given digit in a corner square |

Seven or more rooms (mostly rooms of two) was tried as an idea and dropped: almost no such 4×4
layout has a unique ripple solution. A straight four-square room was dropped for the same reason.

**Breathers (QA L6).** Difficulty is solver effort: `difficulty()` counts the legal partial
placements of a row-major backtracking search (capped at 5,000), and `tests/test_breathers.gd`
recomputes it. Boards 9, 18, …, 99 take the easiest board of their pool; each scores below the
mean of the four boards before it and below the board after it (the generator keeps the board
after a breather harder). Breathers (board: nodes): 9 (20), 18 (20), 27 (21), 36 (21), 45 (24), 54 (32), 63 (20), 72 (33), 81 (29), 90 (46), 99 (34). Board 1 scores 19. Between
breathers the pick rises from the 20th to the 80th percentile of a 12-board pool.

**Names.** 100 names, all distinct (asserted by the generator and `test_levels.gd`).

## Content runway

- Estimate, not measured: about 6 minutes per first solve on a 4×4 board.
- 100 boards × 6 min ≈ **600 minutes (10 hours)** of first solves, meeting the L7 target of
  10 hours at 15 minutes a day.
- Today's board repeats boards from the same 100 (`Daily.index_for(today, Factory.COUNT)`), so it
  adds no new content. Hints and Undo do not add runway.

## First-board coach and house plan

- **Coach** (`scripts/coach.gd`, pure). On the journey's first board only, the info line starts with one of three steps: "Tap an empty square." → "Now tap a number below." → "Fill every square of one room to see it ripple." It moves on only when the player selects a square, places a number, then completes a room (or solves). Steps never go back, nothing blocks input, and the selected-square text stays after the step. Finishing saves `"coach_done": true` in `user://settings.json` next to `reduced_motion`; a settings file without the key starts the coach again on board 1 only.
- **House plan** (`Chapters.house_line`). Under the chapter line: "House plan: 1 of 10 rooms finished. Morning Kitchen: 3 of 10 boards." Boards solved = `unlocked − 1`, plus board 100 when it is solved; "Every room is finished." at the end. Hidden on Today's board.

## Solver evidence (G3)

`scripts/solver.gd` is an independent GDScript solver in the shipped project. `tests/test_solver.gd` checks that every board has exactly one solution (count capped at 2) equal to the reference answer, and replays a deduction trace that uses only "one digit fits this square" and "this digit has one place left in its room": 82 of 100 boards solve fully that way; on the other 18 every deduced step agrees with the answer, and the rest needs the distance rule applied across squares (as the hint text explains).

## Hints, daily board and badges

- **Hints** (`scripts/hints.gd`, `scripts/hint_log.gd`). Free and unlimited. The first press on a
  board either points at a digit that differs from the solution ("mistake") or highlights the
  empty square with the fewest possible digits (the room or distance reason is given in the
  text, "nudge"). The second press on the same board fills that one square through the normal
  move path, so Undo takes it back. Reveals are counted per board and shown only in the solve
  message ("Solved with 2 hints."). Nothing is scored.
- **Today's board** (`scripts/daily.gd`, `main.gd` `_toggle_daily`). The button sits under Next /
  Previous. It opens the board `Daily.index_for(today, Factory.COUNT)`, the same for everyone on that local
  date. Opening it does not change the journey level, the unlocked boards or the journey
  entries; Next and Previous are off while it is open; `Back to my boards` returns to the
  journey board. Today's entries are kept in memory for the app session only. A solve calls
  `Daily.record_solve`, and the label under the button reads "Today's board is solved." (with
  the streak once it is two or more). Hints on today's board use `Daily.level_key(today)`.
- **Streak.** One missed day is forgiven; two or more start a new streak. Solved dates and the
  streak are saved in `user://daily.json`.
- **Badges** (`scripts/milestones.gd`). Each journey solve calls `Milestones.record` with the
  board's index. Badges: First Ten (10), Quarter Hundred (25), Half Hundred (50), Full Hundred
  (100) and Every Board (all 100). The line under the heading shows earned badges and the next goal, joined by
  "  •  ". A badge is never removed, even if a solve is undone.

## Events

The checklist (E2) names six events. None is sent anywhere: the game has no analytics SDK and
makes no network calls. Measurement comes from App Store Connect and Play Console reports.

| Event | Where it happens in code |
| --- | --- |
| First launch | `main.gd` `_ready()`: `Progress.load_saved()` returns a fresh state when `user://ripple_rooms_v1.json` does not exist |
| Level start | `main.gd` `_load_level()` (journey boards, Today's board, Next, Previous, `?level=` links) |
| Level solve | `main.gd` `_set_entry()` when the board first becomes complete (also reached by a Hint reveal); `_on_solved()` records the badge or the daily solve |
| Level quit | No single hook. Leaving a board happens in `_next()`, `_previous()` and `_toggle_daily()`. Closing the app has no handler. Not instrumented |
| Hint | `main.gd` `_hint()`; `HintLog.step()` decides nudge, reveal or mistake |
| Daily play | `main.gd` `_toggle_daily()` opens today's board; `_on_solved()` records a daily solve |


## Content pipeline (L8)

`python3 tools/levelgen/ripple-rooms.py --fresh 777 --count 20` makes 20 new boards from seed 777 with the
generator's own builder and checks (unique solution, rules, duplicates under symmetry; the idea schedule is not applied). Boards equal
to a shipped board are rejected, nothing is written under `games/`, and `--out PATH` writes the boards as JSON
only to a path the caller gives. The last line of the run is
`FRESH ripple-rooms seed=777 made=20 verified=20 shipped_duplicates=0 seconds=0.3`; the exit code is 0 only
when made == verified == count. The default run (no `--fresh`) still writes the same `level_data.gd`.
