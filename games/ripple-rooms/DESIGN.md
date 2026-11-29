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
| Heading (`PUZZLE n OF 60 • name`) | 16 |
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
| Conflict | `error` status text; the entered square shakes once (not persistent) |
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

- **Voice:** kalimba in A major, original sounds synthesized by `tools/store_catalog/sfx.py` (no samples). Mid-range only (about 250 Hz to 4.5 kHz), soft attack, quiet peaks; the solve is the loudest moment, the tap the quietest.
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

All 60 boards are 4×4 with irregular rooms of 2 to 4 squares. Every board has one solution under
the full rules (counted by an independent solver in this QA pass, capped at 3; `test_levels.gd`
checks the structure and the reference answer). The board order is set by solver effort (see
**Breathers** below), not by the number of givens. Givens and room count are rough proxies; no
board has been timed.

| Boards (new order) | Givens per board | Rooms per board | Notes |
| --- | --- | --- | --- |
| 1–10 | 3–8 (avg 5.5) | 5–6 (avg 5.9) | Board 1 (Lamp Lane, 8 givens, 6 rooms) is the easiest by solver effort; board 9 is the first breather |
| 11–20 | 3–7 (avg 5.8) | 5–6 (avg 5.1) | Board 18 is the second breather |
| 21–30 | 4–8 (avg 6.3) | 5 | Board 27 is the third breather |
| 31–40 | 4–8 (avg 5.1) | 4–5 (avg 4.9) | Board 36 is the fourth breather |
| 41–50 | 3–8 (avg 4.6) | 4–6 (avg 5.0) | Board 45 is the fifth breather |
| 51–60 | 3–9 (avg 5.1) | 4–6 (avg 4.8) | Board 54 is the sixth breather |

**Rules and twists, first appearance.** Two rules: the room rule (1 through the room size, once
each) and the distance rule (two equal numbers in one row or column need more than k squares
between them). Both appear together on board 1. The distance rule is never taught alone: with the
room rule only, every one of the 60 boards has more than one solution, so the distance rule is
needed on all 60. Twists are the room count (4 to 6) and the givens (3 to 9 across the catalogue).

**Gap against introduce → test → combine.** Not met. Board 1 already combines both rules, and
the order has no introductory board with fewer rules. A fix needs new boards from the generator
(`tools/levelgen/ripple-rooms.py`), which is outside this pass; not done. Each candidate would
need to pass `test_levels.gd` and a unique-solution check first.

**Breathers.** Met (QA checklist L6). Difficulty is solver effort: `difficulty()` in
`tools/levelgen/ripple-rooms.py` counts the legal partial placements of a row-major backtracking
search over the whole board, with no early stop. A digit is legal when no earlier cell in its room
holds it, no earlier equal digit breaks the distance rule in its row or column, and it matches a
given. The same count is in `tests/test_breathers.gd`. The order is a fixed permutation written by
`python3 tools/levelgen/ripple-rooms.py --reorder`: board 1 is the easiest board (or the easiest of
the three easiest), the six breathers take the next six easiest boards, and the remaining boards
keep ascending score order. Names travel with their boards, and no board content changed.

Breathers and their scores (board: nodes), each below the mean of the four boards before it and
below the board after it: 9 (20), 18 (21), 27 (21), 36 (23), 45 (23), 54 (23). Board 1 scores 20.
The scores rise from 20 to 266 across the rest of the order.

**Names.** 60 names, all distinct (asserted in `test_levels.gd`), 2 or 3 words each (average 2.0).

## Content runway

- Estimate, not measured: about 6 minutes per first solve on a 4×4 board with 3 to 9 givens.
- 60 boards × 6 min ≈ **6 hours** of first solves.
- Target (L7): 10 hours at 15 minutes a day = 600 minutes. **Falls short by about 4 hours**, or
  about 40 more boards at the same length.
- Today's board repeats the same 60 boards (the index cycles every 60 days), so it adds no new
  content to the runway. Hints and Undo do not add runway.

## Hints, daily board and badges

- **Hints** (`scripts/hints.gd`, `scripts/hint_log.gd`). Free and unlimited. The first press on a
  board either points at a digit that differs from the solution ("mistake") or highlights the
  empty square with the fewest possible digits (the room or distance reason is given in the
  text, "nudge"). The second press on the same board fills that one square through the normal
  move path, so Undo takes it back. Reveals are counted per board and shown only in the solve
  message ("Solved with 2 hints."). Nothing is scored.
- **Today's board** (`scripts/daily.gd`, `main.gd` `_toggle_daily`). The button sits under Next /
  Previous. It opens the board `Daily.index_for(today, 60)`, the same for everyone on that local
  date. Opening it does not change the journey level, the unlocked boards or the journey
  entries; Next and Previous are off while it is open; `Back to my boards` returns to the
  journey board. Today's entries are kept in memory for the app session only. A solve calls
  `Daily.record_solve`, and the label under the button reads "Today's board is solved." (with
  the streak once it is two or more). Hints on today's board use `Daily.level_key(today)`.
- **Streak.** One missed day is forgiven; two or more start a new streak. Solved dates and the
  streak are saved in `user://daily.json`.
- **Badges** (`scripts/milestones.gd`). Each journey solve calls `Milestones.record` with the
  board's index. Badges: First Ten (10), Quarter Hundred (25), Half Hundred (50) and Every Board
  (all 60). The line under the heading shows earned badges and the next goal, joined by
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

