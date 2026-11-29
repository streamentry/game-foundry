# Bridge Isles — visual and motion system (v0.2, icon-harmonized)

## 1. Positioning and emotional promise

Bridge Isles is a short, untimed harbor puzzle for competent adults: join the islands so every
number is satisfied and the whole archipelago stays connected. The promise is calm certainty:
the board is always honest about what is right, what is not, and what is left to do. Nothing in
this game claims to treat, train or improve any cognitive or medical condition.

**Three adjectives:** sunlit · steady · legible.

**Signature interaction:** tap one island, then its neighbor. The two islands dip and rebound
and a bridge line is drawn between them. Tapping the same pair again cycles 0 → 1 → 2 bridges.
The pair of islands is the only "cell" the player ever needs to think about.

## 2. Color tokens

The palette is taken from the app icon: a deep teal ground, warm gold islands and dark teal
numerals. Teal carries structure and action; gold marks islands; ink carries all information.

| Token | Hex | Use |
| --- | --- | --- |
| `bg` | `#F3EFE2` | Screen background (warm paper, the icon's gold family, lightened) |
| `surface` | `#FFFCF3` | Board card, raised panels |
| `surface_alt` | `#DCEBE8` | Secondary button, selected helper chip |
| `water` | `#E6F0EC` | Board water inside the map |
| `ink` | `#173B42` | All text, island numerals, island outlines (icon numerals) |
| `ink_muted` | `#4D6A6E` | Helper and caption text |
| `accent` | `#1E6E76` | Primary button fill, bridges, kicker label (icon ground) |
| `accent_hover` | `#17606A` | Primary hover |
| `accent_pressed` | `#114B53` | Primary pressed |
| `accent_ink` | `#FFFFFF` | Text on `accent` |
| `pale_hover` | `#CFE4E0` | Secondary hover |
| `pale_pressed` | `#C5DFDD` | Secondary pressed |
| `gold` | `#F2C46D` | Island fill (decorative), completed-island glow |
| `success` | `#2F6B3E` | Solved banner text (always with the word "Solved") |
| `error` | `#A3352A` | Invalid-move text (always with a sentence explaining why) |
| `focus` | `#B5770D` | Keyboard / switch focus ring, selected island ring |
| `disabled_bg` | `#E4E8E3` | Disabled button fill |
| `disabled_ink` | `#56686B` | Disabled button text |

**Contrast (WCAG 2.2, computed):**
- `ink` on `surface` **11.76 : 1**; `ink` on `bg` **10.49 : 1**.
- `accent_ink` on `accent` **5.92 : 1** (and on `accent_hover` 7.20, on `accent_pressed` 9.74).
- `error` on `surface` **6.60 : 1**; `error` on `bg` 5.89 : 1.
- Also: `success` on `surface` 6.22; `ink_muted` on `surface` 5.68; `ink` on `pale_hover` 9.09.
- Non-text: `accent` on `water` 5.09; `ink` outline on `water` 10.36; `focus` on `bg` 3.25 and on `surface` 3.65 (meets the 3:1 focus-indicator minimum).
- Gold on water is only 1.40:1, so gold never carries meaning alone: the **ink outline** (10.36:1) defines the island shape and the numerals carry the number.

**State is never color-only:** selected = larger focus ring + "Island B selected" text;
connected = bridge line plus "N of M island totals matched"; error = text sentence starting
"Those islands cannot connect directly"; solved = "Solved" banner; disabled = greyed
fill plus the button's native disabled state.

## 3. Typography scale

System font (no bundled font in this release). All sizes in px at 414 pt width.

| Role | Size | Weight | Notes |
| --- | --- | --- | --- |
| Kicker (`BRIDGE ISLES / STILL WATERS`) | 12 | regular, caps | `accent` |
| Title (`Connect the islands.`) | 29 | bold | `ink` |
| Heading (`HARBOR n OF 60 • name`) | 16 | semibold | `ink` |
| Body / instructions / status | 15 | regular | `ink`, line wrap on |
| Button label | 16 | semibold | min 48 px tall |
| Island numeral (cell digit) | 23 | bold | `ink` on island fill |
| Island letter | 13 | regular | `ink`, above island |
| Helper text | 13 | regular | `ink_muted` |

## 4. Spacing and layout

- **Base unit:** 4 px. Side margin **17 px**, top 22, bottom 24.
- **Vertical rhythm:** 11 px between column items; 8 px gap between grid and row buttons.
- **Board:** minimum 340 px tall, expands horizontally, island ring at least 23 px radius.
- **Touch target:** minimum **48 px** (buttons 54 px, island buttons 54 px tall, 4 per row).
- **Safe margins:** the scroll container handles short screens; no essential control is shrunk below 48 px.
- Layout is the same in portrait at 414×896 and at smaller phone sizes; nothing sits under the bottom safe area.

## 5. Components

- **Board island (cell):** `water` map; ink 2 px outline circle (r 23) with `gold` fill (r 19) and
  an ink numeral (23 px). Selected: `focus` ring (r 25) plus an outer `focus` ring (r 31, 3 px), and
  the island's accessibility description ends with ", selected". Completed (total matched): a small
  `water` disc with an ink check mark at the island's upper right, plus the gold glow sweep; the
  accessibility description reads "Required n, currently n bridges".
- **Bridge:** guide line `#C9D6CF` 3 px under; one bridge = `accent` 7 px line; two bridges = two
  parallel `accent` 5 px lines offset 5 px.
- **Island letter buttons (nonprecision alternative):** 54 px tall, `surface_alt` fill, ink text.
- **Primary button (Next harbor):** normal `accent`; hover `accent_hover`; pressed `accent_pressed`;
  focus 3 px `focus` border; disabled `disabled_bg`/`disabled_ink`; radius 12; subtle shadow
  (2 px, `#000000` at 15 %, offset y 2).
- **Secondary button (Undo, Restart, Previous, Copy challenge):** normal `surface_alt`;
  hover `pale_hover`; pressed `pale_pressed`; focus 3 px `focus` border; disabled as above.
- **Reduce motion toggle:** `CheckButton` labelled "Reduce motion", 48 px tall, `ink` text,
  placed under the navigation row.
- **Status banner (feedback label):** 16 px `ink` text with a leading word that states the state
  ("Solved", "Cannot connect", "Island B selected"). Never a color-only indicator.

## 6. States

| State | Visual | Text / non-color cue |
| --- | --- | --- |
| Idle | island gold, ink outline, no ring | counts line |
| Selected | `focus` ring r 25 and outer ring r 31 | "Island B selected. Now choose its neighbor." |
| Related / peer | none shipped; the board does not highlight neighbors | the helper line names the rule |
| Conflict | the two islands shake 7 px (medium tier) | "Those islands cannot connect directly; choose a visible neighbor." |
| Completed island | check mark at the upper right; gold glow sweep on that island (medium tier) | "N of M island totals matched" |
| Solved | every island sweeps, then 22-piece burst (large tier) | "Solved" banner from `Rules.status` |

## 7. Motion system

All motion is visual only. Game state updates first; motion follows. Timings use the shared module.

| Name | Trigger | Duration (ms) | Easing | Property |
| --- | --- | --- | --- | --- |
| press | first island tapped | 90 | back / out | `offset_transform_scale` 0.92 → 1 |
| pop | bridge placed (both endpoints) | 180 | back / out | `offset_transform_scale` (strength 0.6: 1.10×0.94 → 1) |
| shake | invalid pair (both islands) | 260 | sine in-out | `offset_transform_position` x, 7 px damped |
| sweep | newly matched island / solved board | 35 ms stagger, 260 | sine / back | `offset_transform_scale` 1.08, `self_modulate` → gold glow → white |
| intro | level load or restart | 16 ms stagger (max 420), 220 | back / out, cubic | scale 0.86 → 1, y +10 → 0, alpha 0 → 1 |
| slide | next / previous harbor | 280 | cubic / out | `offset_transform_position` x ±48 px, alpha 0 → 1 |
| celebrate | solved | ≤ 1100 | cubic / out | 22 pieces, `position` + alpha fade |

**Signature moment — the tide rolls in.** Each connection is two islands rebounding toward each
other; a completed island glows gold; on solve the whole archipelago sweeps left to right in
island order, then a restrained burst of 22 teal, gold and paper tiles rises from the board
center and fades. No flashing, no looping, nothing above the medium tier except the solve.

## 8. Reduced motion

A visible **Reduce motion** toggle lives in the controls area. Its value is stored in
`user://settings.json` as `{"reduced_motion": bool}` and loaded on start.

When on: every motion call is instant (final state applied synchronously, no tweens created);
the shake, sweep glow and intro are skipped; the solve **celebration is omitted entirely**; the
slide between harbors is an instant cut. No effect flashes at any setting; the glow is a tint
held for the sweep duration only.

## 9. Haptics, accessibility, icon and screenshots

- **Haptics:** light patterns for tap, place, mistakes and solve, each switchable with Vibration; see § Sound and haptics.
- **Sound:** none shipped.
- **Accessibility checklist:** all text ≥ 16 px and ≥ 4.5:1 except disabled controls (exempt by WCAG); buttons ≥ 48 px; accessibility names on board, islands, buttons and toggle; focus rings ≥ 3:1; no timer; Reduce motion toggle; no information by color alone.
- **Icon:** the existing `icon.png` is a deep teal ground with four gold numbered islands in a square (3 and 3 on top, 2 and 2 below) joined by gold bridges, the top pair doubled. The in-game palette uses the same teal ground and gold island language. Do not change the icon files in this upgrade.
- **Screenshots:** (1) first harbor with island letters and bridges empty; (2) two bridges placed with a pop; (3) a completed harbor showing "Solved". Capture only real in-engine scenes; native-device captures are still pending.

## 10. QA checklist

1. Every text pair in §2 is at or above its listed ratio (recompute if a hex changes).
2. Every island, letter button and control is ≥ 48 px tall and reachable at 414×896 without horizontal scroll.
3. Reduce motion on: placing a bridge, a conflict, a level change and a solve produce no tween and no celebration pieces.
4. Reduce motion off: each motion in §7 ends with scale 1, position 0, alpha 1 and no running tween.
5. Selecting, placing, undoing, restarting and navigating harbors never leaves an island misaligned or half-faded.
6. The solved banner reads "Solved" and no conflict text remains visible.
7. Headless tests (`test_rules`, `test_progress`, `test_scene`, `test_motion`) exit 0 with no `SCRIPT ERROR`, `Parse Error` or `ERROR:` lines.
8. Visual check against `icon.png` in an in-engine capture: the palette reads as one family with the icon.

## Sound and haptics

- **Voice:** kalimba in F♯ major, original sounds synthesized by `tools/store_catalog/sfx.py` (no samples). Mid-range only (about 250 Hz to 4.5 kHz), soft attack, quiet peaks; the solve is the loudest moment, the tap the quietest.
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

Bridge Isles gives an adult who likes quiet logic a calm, honest harbor to connect, with one fair answer, no timer and no hidden solution, for adults 40+ (primary band to test: 50–64, unverified).

## Core loop

```
read the map: islands with their numbers; only straight, nearest neighbours can join
        |
        v
decide: which pair must take a bridge, and which pair would cross or overfill an island?
        |
        v
act: tap two islands (or the letter buttons) to cycle 0 -> 1 -> 2 bridges; Hint, Undo, Restart
        |
        v
feedback: a matched island gets a check mark and a gold sweep; a bad pair shakes and the
          line says why; a mistake hint names the pair
        |
        v
solve: every total matches and every island connects  --> "Well done", sweep, celebration
        |
        v
next: Next harbor (journey), or Today's board (one shared board a day)
```

## Level plan

Sixty authored boards, read from `scripts/level_factory.gd`. Every board is on the same 5 × 5 grid. The rules never change: one to two bridges per pair, nearest visible neighbours only, no crossings, every island total exact, all islands connected. Each board has one solution (`tests/test_levels.gd`, `tests/test_rules.gd`).

| Boards | Islands | Pairs (edges) | Total bridges | Doubles / singles / empty pairs in the answer |
| --- | --- | --- | --- | --- |
| 1–17 | 5 | 4–5 | 4–8 | 30 / 38 / 1 |
| 18–31 | 6 | 5–6 | 5–9 | 23 / 47 / 4 |
| 32–48 | 7 | 6–7 | 6–11 | 40 / 62 / 3 |
| 49–60 | 8 | 7–9 | 7–13 | 26 / 59 / 10 |

Bands are island counts in ascending order (5, 6, 7, 8 islands). The order was set in QA L6 by `breather_order()` in `tools/levelgen/bridge-isles.py`, which the generator runs before it writes `scripts/level_factory.gd`. Boards keep their content and names; only their positions changed. Board 1 is now Gull Reach (formerly board 7), and Harbor Entry moved to board 43.

- **Introduce, then test, then combine:** not met as the checklist describes. Board 1 (Gull Reach) uses only single bridges. The first board with a double bridge is board 2 (Kelp Point), and the first board whose answer is only doubles is board 13 (Fennel Shallows). The first empty pair in an answer (a visible neighbour that must stay unbridged) is board 17 (Tern Steps). Only boards 56 and 59 contain two visible pairs that cross, so the no-crossing rule can matter there.
- **Difficulty score:** `breather_score()` in the generator, mirrored in `tests/test_breathers.gd`. Score = 100 × solver search nodes on the whole board + total bridges in the reference answer (tie-break). Solver search nodes are the calls the exhaustive solver makes on each pair with 0, 1 or 2 bridges, pruned as in `Rules._search`, with no early stop. Board 1 scores 1304, the easiest on the board; board 60 scores 7307.
- **Breathers:** positions 9, 18, 27, 36, 45 and 54 (1-based). Each breather is the easiest unplaced board in its band and scores below the mean of the four boards before it and below the next board. Scores (score; mean of the four before; next board): 9 Reed Walk 1305; 1306.00; 1306. 18 Heron Passage 1605; 2130.50; 1606. 27 Anchor Lane 1606; 1832.50; 2206. 36 Rowan Inlet 1906; 1908.25; 1909. 45 Still Waters 1907; 2509.75; 3107. 54 Ivy Steps 2208; 3185.00; 3409. The dips at 9 and at 36 are small, because search effort is flat within bands (9 is one tie-break step below its neighbours); the solver measure is a proxy and is not measured play time. `tests/test_breathers.gd` asserts a breather in each window 8–10, 17–19, 26–28, 35–37, 44–46 and 53–55.
- Because the order moved, the two boards that need a plain (not forced) nudge are now 17 (Tern Steps) and 57 (Nightjar Reach); `tests/test_hints.gd` pins those indices.
- **Names:** 60 names, all distinct, 9 to 16 characters long (counted from `scripts/level_factory.gd`). The names are short place-names (Harbor Entry, Still Waters, Heath Passage).
- **Level 1 teaching:** board 1 (Gull Reach) has 5 islands, 4 pairs and single bridges only, so it teaches the connect-and-total rules without doubles. Harbor Entry, the former board 1 (7 islands, both strengths), is now board 43.

## Content runway

Estimates only; no solve time has been measured in play. The estimate uses the island count: 5 islands 2 min, 6 islands 3 min, 7 islands 4 min, 8 islands 5 min.

| Islands | Boards | Estimated minutes per board (unmeasured) | Subtotal |
| --- | --- | --- | --- |
| 5 | 17 | 2 | 34 min |
| 6 | 14 | 3 | 42 min |
| 7 | 17 | 4 | 68 min |
| 8 | 12 | 5 | 60 min |
| **Total** | **60** | | **204 min ≈ 3.4 hours** |

The checklist target (L7) is 10 hours for a player who plays 15 minutes a day, which is 600 minutes. **The runway falls short:** about 396 minutes (6.6 hours) short on these estimates. At 15 minutes a day, the 60 boards last about 14 days. At the average of 3.4 minutes per board, the target needs about 177 boards, so about 117 more. Today's board draws from the same 60, so it adds no new content.

## Hints, daily board and badges

- **Hints** (`scripts/hints.gd`, `scripts/hint_log.gd`): `_hint()` in `scripts/main.gd` calls `Hints.next_hint()` on the board's answer. A wrong pair (too many bridges) is named on the first press and not changed. Otherwise the first press on an unchanged board names the island that still needs bridges and its forced pair, and pulses it; the second press on the same board adds one bridge to that pair through `_set_bridge()`, so Undo removes it. Hints are free and unlimited, and Hint is disabled once the board is solved. Reveals are counted per board key on this device and shown as "Solved with N hints." Journey boards use their index as the key; today's board uses `Daily.level_key(date)`.
- **Today's board** (`scripts/daily.gd`, `scripts/main.gd` `_toggle_daily()`): one board per local date, `Daily.index_for(today, 60)`. Pressing it copies the journey state, plays the daily board in that copy, and disables Previous and Next. The saved journey, its position and its unlocked boards are never written while the daily board is open (`_save()` writes the copy). **Back to my boards** returns to the journey board. The label under the button shows `Daily.status_text(today)`, refreshed on every move. A solve calls `Daily.record_solve`, does not unlock boards and does not count toward badges. The streak forgives one missed day.
- **Badges and next goal** (`scripts/milestones.gd`): each journey solve calls `Milestones.record(str(index), 60)` from `_on_solved()`; a new milestone line is appended to the solve message. A line under the heading shows the badges earned and the next goal, joined by "  •  ". Badges come at 10 (First Ten), 25 (Quarter Hundred), 50 (Half Hundred) and at all 60 boards (Every Board).
- **Known gap (G4):** Undo after the move that solves a journey board restores the board, but not the unlocked count, so the next board stays unlocked. Undo restores the board in every other case. `tests/test_undo_fuzz.gd` starts each random board with at most E − 2 correct bridges, so its 1,000 moves never complete a board and do not reach this case. Not changed here.

## Events

The game collects no analytics. Measurement uses App Store Connect and Play Console reports. The events below are named by the checklist (E2); the game does not send any of them.

| Event | Where it happens in code |
| --- | --- |
| First launch | `main.gd` `_ready()`: the save file is absent, so `Progress.load_saved()` returns a fresh state. |
| Level start | `main.gd` `_load_level()`, called on launch, Previous, Next, Today's board and Back to my boards. |
| Level solve | `main.gd` `_set_bridge()` and `_undo()` call `_on_solved()` when the board becomes complete. |
| Level quit | No hook. The app has no quit or background handler, and Previous and Next change the board without a separate quit event. |
| Hint | `main.gd` `_hint()`, with the `HintLog.step()` result: nudge, reveal or mistake. |
| Daily play | `main.gd` `_toggle_daily()` (start) and the daily branch of `_on_solved()` (solve, `Daily.record_solve`). |
