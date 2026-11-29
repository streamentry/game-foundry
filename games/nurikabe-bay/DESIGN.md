# Nurikabe Bay — game design spec (upgrade v0.2)

## 1. Positioning and emotional promise

A quiet sea-and-island deduction puzzle for adults who like reasoning on a small board. Every square is sea or island; islands match their numbers, sea stays connected, no 2×2 all-sea block. The promise: calm, legible progress with no timer, no penalty and no health claim.

**Adjectives:** tidal · quiet · precise.

**Signature interaction:** an island "reaches its number" and its squares lift in a single sweep of light, so the player sees the rule satisfied at the moment it happens.

## 2. Color tokens

| Token | Hex | Use |
|---|---|---|
| bg | `#F7F6EE` | Page background (warm paper) |
| surface | `#FFFFFF` | Unknown (blank) squares |
| surface_alt | `#F1DFB9` | Fixed clue squares, island squares, secondary buttons (sand, from the icon) |
| ink | `#304543` | Body text, numbers, island glyph |
| ink_muted | `#4D5F5D` | Eyebrow, captions, help text, disabled button text |
| accent | `#28617A` | Primary button, focus ring, eyebrow emphasis |
| accent_ink | `#FFFFFF` | Text on accent buttons and sea squares |
| sea | `#315D79` | Sea squares (deep blue, matches the icon field) |
| success | `#2E6B4E` | Solved message |
| error | `#9B2D2D` | Rule-conflict message |
| focus | `#28617A` on paper/sand/white; `#FFFFFF` on sea | 3 px focus ring, always the contrast partner of its tile |
| border | `#BBC8BB` | Hairline outline on squares |
| glow | rgb(1.15, 1.20, 1.30) | Brief lift on a completed island (multiplier, not a fill) |

**Contrast (WCAG 2.x, computed):**
- ink on surface 10.20:1; ink on bg 9.41:1; ink on surface_alt 7.77:1
- accent_ink on accent 6.82:1; accent_ink on sea 7.06:1
- error on surface 7.48:1; error on bg 6.90:1
- success on surface 6.31:1; success on bg 5.82:1
- ink_muted on bg 6.23:1; ink_muted on surface_alt 5.14:1
- focus on surface 6.82:1; focus on bg 6.29:1

Every ratio is at least 4.5:1. State is never color-only: sea is "≈", island is "◆", fixed clue is its number, empty is "·", and every state has a text or accessibility label.

## 3. Typography scale

System font, all weights regular (no bundled font file). Sizes in px:

| Role | Size | Weight |
|---|---|---|
| Eyebrow | 12 | regular, uppercase, ink_muted |
| Title | 28 | regular |
| Body / heading / status | 16 | regular |
| Caption / help | 13–14 | regular, ink_muted |
| Button label | 16 | regular |
| Cell digit / glyph | 27 | regular |

Text reflows; the screen scrolls vertically rather than shrinking type.

## 4. Spacing and layout

- Base unit 4 px. Side margins 18 px; top 24 px; bottom 22 px.
- Column rhythm 13 px. Grid gap 4 px. Button gap 8 px.
- Minimum touch target 48 px. Cells 76 × 76 px; buttons 54 px tall; the reduce-motion toggle 48 px tall.
- Designed for 414 × 896 portrait; the board stays centred.

## 5. Components

- **Board cell (unknown):** surface fill, 2 px border, 12 px radius, 2 px shadow, "·" glyph. Hover: same. Pressed: motion dip. Focus: 3 px focus ring.
- **Clue cell (fixed):** surface_alt fill, number in ink, disabled (not tappable).
- **Sea cell:** sea fill, white "≈".
- **Island cell:** surface_alt fill, ink "◆".
- **Primary button (Next bay, Copy challenge):** accent fill, white label, 12 px radius, 3 px shadow. Normal / hover (+8% lightness) / pressed (−12%, 1 px shadow) / focus (3 px accent ring) / disabled (faded sand, no shadow).
- **Secondary button (Undo, Restart, Previous):** surface_alt fill, ink label. Same state set as primary.
- **Reduce-motion toggle:** CheckButton, "Reduce motion", 48 px tall, in the controls area.
- **Status:** heading line, progress line, feedback line. Feedback is ink normally, error when a rule conflicts, success when solved. Conflicts also keep their text, so color is never the only cue.

## 6. States

- **Idle:** unknown cells are white; clues are sand.
- **Selected (just tapped):** press dip, then the new value pops in.
- **Related/peer highlight:** none shipped; no highlighting of unrelated cells.
- **Conflict:** tapped cell shakes; feedback line turns error red and names the rule ("A 2×2 sea square is not allowed.", "Two numbered islands are touching.", "An island has more cells than its number.").
- **Completed island:** the island's squares sweep with the glow when the island first reaches its number.
- **Solved:** the whole board sweeps and a restrained burst of 22 soft tiles falls from the board (accent, success, white). Feedback line reads "Solved!" in success green.

## 7. Motion system

Timings use the shared `motion.gd` module without change.

| Name | Trigger | Duration (ms) | Easing | Property |
|---|---|---|---|---|
| press | tap on an editable square | 90 | back-out | offset scale 0.92 → 1 |
| pop | value changes (sea / island / empty) | 180 | back-out | offset scale (1.16, 0.90) → 1 |
| shake | rule conflict on the tapped square | 260 | sine in-out | offset x ±7 px, damped |
| sweep | an island first reaches its number; or solved (whole board) | 35 stagger, 260 | sine / back-out | offset scale 1.08 → 1, self_modulate → glow → white |
| intro | level load and restart | 16 stagger (max 420), 220 | back-out / cubic | offset scale 0.86 → 1, offset y 10 → 0, alpha 0 → 1 |
| slide | next / previous bay | 280 | cubic-out | offset x ±48 px, alpha 0 → 1 |
| celebrate | solved | ≤ 1100 | cubic-out | 22 soft tiles move and fade, freed after |

**Game state never waits for motion.** Every tap updates the board, the rule text and the saved progress immediately; motion only follows.

**Signature moment:** the sweep on an island that reaches its number. It is the only motion tied to a rule, so it teaches the player what counts as correct.

## 8. Reduced motion

- A visible **Reduce motion** toggle is persisted in `user://settings.json` as `{"reduced_motion": bool}`. It is read on launch and applied on change.
- When on, every motion call completes instantly: squares settle at rest, no shake, no sweep, no slide, no intro stagger.
- The solved celebration (falling tiles) is omitted entirely.
- No flashing: the glow is a single brief multiplier, never repeated or strobing.

## 9. Haptics, accessibility, icon and screenshots

- **Haptics:** light patterns for tap, place, mistakes and solve, each switchable with Vibration; see § Sound and haptics.
- **Accessibility checklist:** squares carry row/column/state accessibility names; buttons are 48 px or more; focus ring on every control with contrast partner; reduce-motion toggle; no timer; state never color-only; text reflows.
- **Icon:** deep blue sea field with warm sand islands and a single large numeral, matching the palette above. Do not add copied iconography.
- **Screenshots (planned):** untouched numbered shore; an island reaching its number mid-sweep; a 2×2 conflict message; the solved bay.

## 10. QA checklist

1. Each motion ends exactly at rest (scale ONE, offset zero, alpha 1); `test_motion.gd` checks this for the tapped square.
2. With reduced motion on, no tweens run after a tap and the celebration does not appear.
3. Game state (entries, saved progress, rule text) is correct immediately after each tap, before any motion finishes.
4. Every tile remains readable at 414 × 896 with no clipped text, in both states of the reduce-motion toggle.
5. Focus ring is visible on sea squares (white) and on sand or white squares (accent) when navigating with a keyboard.
6. Physical-phone checks (VoiceOver, device safe areas, 200% text) are **not yet done**; they require real hardware.

## Sound and haptics

- **Voice:** kalimba in D♯ major, original sounds synthesized by `tools/store_catalog/sfx.py` (no samples). Mid-range only (about 250 Hz to 4.5 kHz), soft attack, quiet peaks; the solve is the loudest moment, the tap the quietest.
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

Nurikabe Bay gives players 60 solver-checked island puzzles with no timer and no penalty, so adults 40+ who enjoy careful reasoning can solve one calm bay at a time (adults 40+; primary band to test: 50–64, unverified).

## Core loop

```
 read the board (numbers fixed, rules line)
        |
        v
 decide one square: sea, island, or leave it blank
        |  tap (cycles sea -> island -> blank; Undo steps back)
        v
 feedback: count line, rule message, or a sweep when an island reaches its number
        |
        v
 solved? --no--> read the board again   (Hint: nudge, then reveal one square)
        |
       yes
        v
 "Solved!" + hint note + badge line + streak line --> Next bay, or Today's board
```

## Level plan

Source: `scripts/level_factory.gd` (60 fixtures; every board is proven to have one solution).

| Bays | Board | Clues per board | Island squares | Largest clue |
|---|---|---|---|---|
| 1–14 | 4×4 | 2–4 | 5–7 | 2–5 |
| 15–48 | 5×5 | 3–4 | 9–11 | 3–7 |
| 49–60 | 6×6 | 4–6 | 12–15 | 3–6 |

- **Introduce, test, combine: not met.** The order is set by board size (ascending bands) and then by solver effort with breathers, not by rule. All four rules (island size, one number per island, connected sea, no 2×2 all-sea block) apply from bay 1, and none is taught on its own first. A rule-by-rule order is a follow-up, not something this pass changes.
- **Breathers: placed at bays 9, 18, 27, 36, 45 and 54** (QA checklist L6). Difficulty score = solver effort: the search nodes of the full exhaustive solver search (row-major, land before sea, each partial board checked by the rules, no early stop). It is the same count as `difficulty()` in `tools/levelgen/nurikabe-bay.py`, and `tests/test_breathers.gd` recomputes it in GDScript. Size bands stay ascending: bays 1–14 are 4×4, 15–48 are 5×5, 49–60 are 6×6. Within each band the easiest boards fill the breather slots, and the rest rise by score. Bay 1 is the easiest board of the first band (Quiet Inlet, 25 nodes), because the old bay 1 (Shell Cove, 46 nodes) was not among the three easiest. Each breather scores below the mean of up to four earlier boards in its band and below the next board:
  - bay 9 Moss Shore 29 (earlier 46, 53, 89, 95; next 108)
  - bay 18 Lantern Inlet 35 (earlier 75, 76, 90; next 90)
  - bay 27 Salt Meadow 63 (earlier 148, 151, 158, 163; next 173)
  - bay 36 Heron Bank 69 (earlier 205, 237, 278, 302; next 321)
  - bay 45 Calm Lagoon 72 (earlier 475, 529, 533, 535; next 675)
  - bay 54 Long Lagoon 88 (earlier 212, 438, 455, 493; next 832)
  
  The score is a solver-effort proxy, not playtest data. Nothing here has been playtested. The order was applied with `python3 tools/levelgen/nurikabe-bay.py --reorder`, which changes only the order of the 60 fixtures (contents checked before writing). No board was renamed, and no test pins a board's index to its content.
- **Names:** 60 distinct names, all two words except "Fern Hollow Bay" (bay 33) and "Sea Lantern Cove" (bay 37). `tests/test_levels.gd` checks that names are unique.
- **Duplicates:** `tests/test_level_symmetry.gd` checks the 60 boards under the 8 rotations and reflections. All 60 are distinct. Clue numbers are island sizes and are never relabelled.

## Content runway

Estimates, not measurements: 4×4 about 2 min, 5×5 about 5 min, 6×6 about 10 min per bay.

- 14 × 2 min + 34 × 5 min + 12 × 10 min = 318 min, about **5.3 hours** of content.
- Checklist target: 10 hours at 15 min per day. **Falls short by about 4.7 hours.**
- Today's board repeats the same 60 bays, so it adds no new content. Each bay comes up once every 60 days.

## Hints, daily board and badges

- **Hints** (`scripts/hints.gd`, `scripts/hint_log.gd`): a mistake is named first ("This sea square is part of an island"). Otherwise the first press nudges toward the next forced square (a numbered island with one open square left, a square no island can reach, and so on). A second press on the same board fills in that one square through the normal undoable tap. Hints are free and unlimited. The count of reveals is kept per bay on the device and shown as "Solved with N hints." after the solve, never scored.
- **Today's board** (`scripts/daily.gd`, `scripts/main.gd`): the same bay for everyone on a given date, from `Daily.index_for`. Pressing **Today's board** swaps to that bay on a copy of the journey save; the journey save is never written while it is open. **Back to my boards** returns to the journey bay with its saved position and unlocks unchanged. Hints on today's board use the key `daily-YYYY-MM-DD`. A solve calls `Daily.record_solve` and updates the status line ("Today's board is solved." plus a streak after two days). One missed day keeps the streak; two or more restart it. A daily solve earns no journey badge.
- **Badges** (`scripts/milestones.gd`): each journey bay solved counts once. Badges at 10 (First Ten), 25 (Quarter Hundred), 50 (Half Hundred) and all 60 (Every Board). The line under the heading shows earned badges and the next goal, for example "9 more boards to the First Ten badge."
- **Undo** also takes back the unlock of a bay that the undone move solved, so Next never skips an unsolved bay.

## Events

The checklist events, with where each happens in code. Nothing is sent anywhere. The game collects no analytics; measurement uses App Store Connect and Play Console reports.

| Event | Where in code | Notes |
|---|---|---|
| First launch | `scripts/progress.gd` `load_saved()` returns `fresh()` when no save file exists | Inferred from the missing save file; no separate flag. |
| Level start | `scripts/main.gd` `_load_level()` | Runs on launch, Next, Previous, Today's board and Back to my boards. |
| Level solve | `scripts/main.gd` `_set_entry()` through `_record_solve()` | Fires only on the move that first completes the board. |
| Level quit | not instrumented | No quit hook; the last `_save()` is the only record. |
| Hint | `scripts/main.gd` `_hint()` | Covers the nudge and the reveal, keyed by bay or by the daily key. |
| Daily play | `scripts/main.gd` `_start_daily()` | Opening today's board. The solve is `Daily.record_solve`. |

