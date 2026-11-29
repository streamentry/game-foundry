# Akari Evening — visual, motion and accessibility system v0.2

## 1. Positioning and emotional promise

Akari Evening is an original Light Up / Akari puzzle for competent adults: place lamps so every open square is lit, no two lamps see each other, and each numbered wall gets exactly its count. The promise is a quiet evening at a desk with one lamp on, where each placed light visibly spreads across the board. It makes no memory, cognition or health claims.

**Three adjectives:** candlelit · meditative · luminous.

**Signature interaction:** placing a lamp pops the bulb and sends a short gold glow across the squares that lamp newly lights. Blocked placements shake the tapped square and keep the existing text explanation. Solving the board sends one restrained wave across the lit squares and a small burst of amber tiles.

## 2. Color tokens

Palette is drawn from the app icon (night navy `#15034C`, amber `#AD7B3C`, lamp gold `#FCD454`) so the frame reads as the same evening as the icon, while staying light for legibility.

| Token | Hex | Use |
| --- | --- | --- |
| `bg` | `#F6F1E3` | Frame background (paper) |
| `surface` | `#FFFFFF` | Open white squares, secondary panels |
| `surface_alt` | `#F1DFA6` | Squares lit by a lamp (pale candle gold); secondary buttons |
| `ink` | `#15034C` | Rules, numbers, wall squares, text |
| `ink_muted` | `#4A4670` | Explanations, captions, progress hints |
| `accent` | `#AD7B3C` | Primary button fill, active border, focus-adjacent emphasis |
| `accent_ink` | `#15034C` | Text on accent |
| `lamp` | `#FCD454` | Filled lamp square |
| `success` | `#1F6B45` | Solved status text (always with a check mark ✓) |
| `error` | `#A3262E` | Violation status text (always with a warning sign ⚠ and text) |
| `focus` | `#15034C` | 3 px keyboard focus ring |
| `disabled_bg` | `#E4DCC7` | Disabled buttons |

**Contrast (WCAG 2.x, computed):**
- `ink` on `surface`: **18.27:1**; `ink` on `bg`: 16.19:1; `ink` on `surface_alt`: 13.79:1
- `accent_ink` on `accent`: **4.94:1**
- `error` on `surface`: **7.31:1** (`error` on `bg`: 6.48:1)
- `success` on `surface`: 6.47:1; `ink_muted` on `bg`: 7.75:1
- `focus` on `bg`: 16.19:1; `accent` on `bg`: 3.28:1 (non-text, used only as a border)

**State is never color-only.** Lamp = ☀ glyph plus fill; cross note = × glyph; wall = fixed number on ink; lit with no lamp = pale fill plus a • dot (dark = no mark), and the progress text counts lit squares; solved = ✓ text; violation = ⚠ text; focus = thick ring.

## 3. Typography scale

| Role | Size | Weight | Notes |
| --- | --- | --- | --- |
| Kicker (eyebrow) | 16 px | Bold | `accent` on `bg` is 3.28:1, so kicker uses `ink_muted` |
| Title | 28 px | Bold | "Light every open square." |
| Heading (puzzle name) | 16 px | Bold | `PUZZLE n OF 60` line |
| Body / instructions | 16 px | Regular | line wrap on |
| Button label | 17 px | Bold | min 54 px tall |
| Caption / hint | 16 px | Regular | `ink_muted` |
| Cell digit (wall) | 19 px | Bold | fixed numbers |
| Cell glyph (lamp / note) | 19 px | Regular | ☀ and × |

Fallback Godot font; no custom font shipped.

## 4. Spacing and layout

- **Base unit:** 4 px. Vertical rhythm 8–12 px between blocks.
- **Safe margins:** 16 px sides, 20 px top, 24 px bottom; the column scrolls on short screens.
- **Grid:** square boards from 4×4 (levels 1–12) to 7×7 (levels 37–60), 4 px gaps. Cell is 76 px at most and shrinks so the board fits 343 px, keeping cells at least 44 px on a 375-pt phone. Board is centred.
- **Min touch target:** 48 px (controls at 54 px; the reduce-motion check row at 48 px).
- **Target width:** 414×896 logical portrait; no horizontal scroll.

## 5. Components

- **Board cell (open):** `surface` fill, 11 px corner, 1 px `#C0CBC4`-equivalent border (`ink` at 25 % alpha). Normal → hover: fill lightens 8 % toward white; pressed: fill darkens 8 % toward `ink` (no raised shadow) plus the press dip; focus: 3 px `focus` ring; disabled: the cell keeps its own fill (walls never change colour).
- **Lit cell (no lamp):** `surface_alt` fill, same border, with a • dot; the progress text counts lit squares.
- **Lamp cell:** `lamp` fill, ☀ glyph in `ink`, 2 px `ink` border.
- **Cross note cell:** `surface` fill, × glyph in `ink_muted`.
- **Wall cell (fixed):** `ink` fill, white number, disabled (not tappable), no focus ring.
- **Primary button (Next):** `accent` fill, `accent_ink` label; normal, hover +6 % lighter, pressed −8 % darker with 1 px lower offset, focus 3 px `focus` ring, disabled `disabled_bg` with `ink_muted` label. Raised: `shadow_size` 3, `shadow_color` `ink` at 18 %.
- **Secondary button (Undo, Restart, Previous, Copy):** `surface_alt` fill, `ink` label; same state rules as primary.
- **Reduce-motion check row:** `CheckButton` labelled "Reduce motion", 48 px tall, `ink` label, placed above the action row.
- **Panels:** the status block is a `surface` panel with 12 px corners and `shadow_size` 2.
- **Status banner:** a text line in the panel; `success` with ✓ when solved, `error` with ⚠ when a rule is violated, `ink` otherwise.

## 6. States

- **Idle:** open squares white; lit squares pale gold.
- **Selected (pressed/tapped):** the square dips to 92 % scale for 90 ms.
- **Related / peer highlight:** every lit square (the lamp's reach) is pale gold, the same signal lamps use.
- **Conflict:** the tapped square shakes; the status line names the conflict in text ("Two lamps see each other…"); no colour-only change.
- **Completed group:** not used; Akari has no row or column completion rule.
- **Solved:** all white squares lit and no lamps see each other; the status reads "All white squares lit…" with ✓; one wave and a celebration burst.

## 7. Motion system

Timings come from the shared `motion.gd` module (unchanged).

| Name | Trigger | Duration (ms) | Easing | Property |
| --- | --- | ---: | --- | --- |
| press | tap any open cell | 90 | BACK / OUT | `offset_transform_scale` 0.92 → 1 |
| pop | lamp, note or blank placed | 180 | BACK / OUT | `offset_transform_scale` overshoot → 1 |
| shake | placement rejected (conflict) | 260 | SINE / IN_OUT | `offset_transform_position` x |
| lamp glow sweep | lamp placed; newly lit squares | 260 per square, 35 ms stagger | SINE / OUT then BACK / OUT | scale 1.08 + `self_modulate` gold → white |
| intro | level load or restart | 220, 16 ms stagger (cap 420 ms) | BACK / OUT and CUBIC / OUT | scale 0.86 → 1, offset y 10 → 0, alpha |
| slide | Next / Previous | 280 | CUBIC / OUT | board `offset_transform_position` ±48 px, alpha |
| celebrate | solved | ≤ 1100, 22 pieces | CUBIC / OUT | piece position, rotation, alpha |

**Signature moment:** the lamp glow. Newly illuminated squares are found with the existing `Rules.illuminated` before and after each placement (cheap, 16 cells), and only those squares receive the sweep, so the light visibly travels outward from the lamp.

## 8. Reduced motion

- A visible "Reduce motion" `CheckButton` sits in the controls area; its value is saved to `user://settings.json` as `{"reduced_motion": bool}` and applied on load and when toggled.
- With it on, every `Motion` call applies the final state synchronously: no tweens, no offsets, no alpha ramps, no sweep, no slide.
- The celebration burst is omitted entirely (the module already skips it).
- No flashing anywhere. Gold glows are single transitions, never repeated.

## 9. Haptics, accessibility and icon

- **Haptics:** light patterns for tap, place, mistakes and solve, each switchable with Vibration; see § Sound and haptics.
- **Accessibility checklist:** each cell has an `accessibility_name` ("Row r, column c, <state>"); all controls ≥ 48 px; no timers; Undo and Restart always visible; no colour-only state; status lines carry text; keyboard focus ring on every enabled control; 200 % text still requires a real phone audit.
- **Icon and screenshots:** the existing icon (navy night, amber tiles, glowing lamp) is kept untouched. Screenshot target: initial board, a legal intermediate placement with its glow, a conflict with its text cue, and a solved board. Captures are reviewed by eye; no store copy is claimed here.

## 10. QA checklist

1. Palette hexes in `scripts/main.gd` match section 2.
2. Every required contrast pair stays at or above 4.5:1 and the status text still matches its colour and glyph.
3. Tap a blank square: press then pop; a rejected lamp shakes and the text cue stays.
4. Restart and level changes run the intro; Next/Previous slide.
5. Reduce motion on: placements, shakes, slides and solved burst all instant; state matches reduced-off.
6. Reduce motion persists across relaunch via `user://settings.json`.
7. Layout fits 414×896 with no clipped text; the board stays centred.
8. All three test files and `test_motion.gd` exit 0 with no `SCRIPT ERROR`, `Parse Error` or `ERROR:` output.

## Sound and haptics

- **Voice:** glass bell in G♯ major, original sounds synthesized by `tools/store_catalog/sfx.py` (no samples). Mid-range only (about 250 Hz to 4.5 kHz), soft attack, quiet peaks; the solve is the loudest moment, the tap the quietest.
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

Akari Evening gives an adult who likes a quiet logic puzzle one honest board with one answer, placed by hand, with no timer, for adults 40+ (primary band to test: 50–64, unverified).

## Core loop

```
read the board (walls with their numbers, lit squares, lamps already placed)
        |
        v
decide: pick a white square that must hold a lamp, or one that must stay dark
        |
        v
act: tap a white square  ->  lamp (☀)  ->  cross note (×)  ->  blank
     (Undo, Restart, Hint available at any time)
        |
        v
feedback: the lamp pops and a gold glow sweeps the squares it newly lights;
          a lamp that sees another lamp shakes and the status line says why
        |
        v
solve: every open square lit, no two lamps see each other, every wall
       has its count  --->  ✓ status line, one wave, amber burst
        |
        v
next: Next puzzle (journey), or Today's board (one shared board a day)
```

## Level plan

Sixty authored boards, read from `scripts/level_factory.gd`. Each board has exactly one solution, checked by the solver in `scripts/rules.gd` (`count_solutions`) for all 60 levels. The rules never change: lamps light their row and column until a wall, no two lamps may see each other, and each numbered wall counts its lamps among its open sides. The order changes board size, clue density and lamp count.

| Boards | Size | Open squares | Numbered walls | Lamps | What is new |
| --- | --- | --- | --- | --- | --- |
| 1–12 | 4×4 | 7–12 | 4–9 | 3–6 | Board 1 (Teacup Hour) uses clues 0 to 2 only. Clue 3 first appears at board 2 (Reading Nook). Breather at 9 (Paper Moon). |
| 13–22 | 5×5 | 15–20 | 5–10 | 5–7 | Board size steps up at 13 (Hearth Stones). Clues stay 0 to 3. Breather at 18 (Tallow Lane). |
| 23–36 | 6×6 | 24–30 | 6–12 | 5–9 | Board size steps up at 23 (Blue Hour Market). Breathers at 27 (Brass Clock) and 36 (Ember Gate). |
| 37–60 | 7×7 | 32–40 | 9–17 | 8–13 | Board size steps up at 37 (Thistle Path). The clue 4 returns at 39 (Tin Teapot). Breathers at 45 (Cobble Glow) and 54 (Maple Lane). |

- **Clue 4 first appears** at board 17 (Fireside Quilt), then at 21 (Window Seat) and 39 (Tin Teapot). Boards 1 to 16 never use it.
- **Introduce → test → combine:** not met. Board 1 uses the rules, clues 0 to 2 and the lamp rule together; clue 3 arrives at board 2. Each size step arrives with a fresh layout, not a separate teaching board. First Light, the old board 1 that carried all four clue values, is now board 3: by the difficulty score below it was not among the three easiest, so the rule moved the easiest board to the front. This removes the one-board tutorial that taught every clue at once.
- **Difficulty score and breathers** (`tests/test_breathers.gd`): score = open squares (size × size minus numbered walls) + lamps in the solution. Lower is easier. Inside each size band the boards are sorted by score, ascending, except six breathers, which are the easiest boards of their band. Breathers at 9 (Paper Moon, score 13; the four boards before it average 14.75), 18 (Tallow Lane, 22; average 22.75), 27 (Brass Clock, 30; average 33.25), 36 (Ember Gate, 31; average 36.50), 45 (Cobble Glow, 42; average 45.75) and 54 (Maple Lane, 43; average 47.50). Each breather scores below the average of the four boards before it and below the board after it. The margin at 18 is 0.75 points, so that breather is marginal. The score is a count from the data, not a playtested difficulty.
- **Depth (one new idea every 8–12 levels):** new ideas arrive at 13 (5×5), 17 (clue 4), 23 (6×6) and 37 (7×7). The gap from 17 to 23 is 6 boards, from 23 to 37 it is 14, which is one board too long. After 37 nothing new arrives: boards 37 to 60 change only the layout.
- **Names:** 60 names, each distinct (checked in `tests/test_levels.gd`), 9 to 17 characters, drawn from evening, household and seasonal things (lantern, candle, kettle, orchard, harbor). The data has no named packs, so there is no chapter structure yet.
- **No duplicate boards (L3):** `tests/test_level_symmetry.gd` finds no pair equal under the 8 rotations and reflections, with the wall numbers compared as they are. All 60 keys are distinct.

## Content runway

Estimates only; no solve time has been measured in play.

| Board size | Boards | Estimated minutes per board (unmeasured) | Subtotal |
| --- | --- | --- | --- |
| 4×4 | 12 | 3 | 36 min |
| 5×5 | 10 | 5 | 50 min |
| 6×6 | 14 | 8 | 112 min |
| 7×7 | 24 | 10 | 240 min |
| **Total** | **60** | | **438 min ≈ 7.3 hours** |

The checklist target (L7) is 10 hours for a player who plays 15 minutes a day, which is 600 minutes. **The runway falls short:** about 2.7 hours (roughly 162 minutes) short on these estimates. At 15 minutes a day, the 60 boards last about 29 days. Matching the target would need about 17 more 7×7 boards at the estimated 10 minutes each. Today's board draws from the same 60, so it adds no new content.

## Hints, daily board and badges

- **Hints** (`scripts/hints.gd`, `scripts/hint_log.gd`): a two-press hint. Press one names a mistake (a lamp off the solution, or a cross on a lamp square) or points at the numbered wall or dark square to look at; the board does not change. Press again on the same board and one correct lamp is placed through the normal tap path, so Undo removes it. Hint is disabled once the board is solved. Reveals are counted per board on this device and shown as "Solved with N hints." Journey hints use the board number as their key; daily hints use `Daily.level_key(today)` (`_level_key()` in `main.gd`).
- **Today's board** (`scripts/daily.gd`, `scripts/main.gd` `_toggle_daily`): one board per local date, `Daily.index_for(today, 60)`. Pressing it copies the journey state, plays the daily board in that copy, and disables Previous and Next. Only the copy changes; `_save()` writes the saved journey while the daily board is open, so its position and unlocked boards are never moved. Pressing **Back to my boards** returns to the journey board. The label under the button shows `Daily.status_text`, refreshed on every move. A solve calls `Daily.record_solve`; the streak forgives one missed day.
- **Badges and next goal** (`scripts/milestones.gd`): each journey solve calls `Milestones.record(board number, 60)`; a new milestone line is added to the solve message. A line under the heading shows the badges earned and the next goal, joined by "  •  ". Badges come at 10 (First Ten), 25 (Quarter Hundred), 50 (Half Hundred) and at all 60 boards (Every Board). Daily solves do not count toward badges. The checklist's 100-board milestone is not reachable with 60 boards, so Every Board stands in for it.

## Events

The game collects no analytics. Measurement uses App Store Connect and Play Console reports. The events below are named by the checklist (E2); the game does not send any of them.

| Event | Where it happens in code |
| --- | --- |
| First launch | `main.gd` `_ready()`: the save file is absent, so `Progress.load_saved()` returns a fresh state. |
| Level start | `main.gd` `_load_level()`, called on launch, Previous, Next, Today's board and Back to my boards. |
| Level solve | `main.gd` `_set_entry()` when `_on_solved()` runs (once per solve); the solved branch of `_refresh()`. |
| Level quit | No hook. The app has no quit handler, and Previous and Next change the board without a separate quit event. |
| Hint | `main.gd` `_hint()`, with the `HintLog.step()` result: nudge, reveal or mistake. |
| Daily play | `main.gd` `_enter_daily()` (start) and the daily branch of `_on_solved()` (solve, `Daily.record_solve`). |

- **Source of the order:** the breather order lives in `scripts/level_factory.gd`; `tools/levelgen/akari-evening.py --gdscript` still prints the original order, so reapply the order (see `tests/test_breathers.gd`) after any regeneration.
