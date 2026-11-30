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

The palette is taken from the app icon: a deep teal ground and dark teal numerals. The board is
deep teal water; the islands are sand; the bridges are planked wood. Teal carries structure and
action; sand marks land; wood marks what the player has built; ink carries all information.

| Token | Hex | Use |
| --- | --- | --- |
| `bg` | `#F3EFE2` | Screen background (warm paper, the icon's gold family, lightened) |
| `surface` | `#FFFCF3` | Board card, raised panels |
| `surface_alt` | `#DCEBE8` | Undo's tonal fill (the one tonal button; 1 px ink border) |
| `water` | `#1A4F58` | Deep water filling the whole board (the board's ground) |
| `ripple` | `#2F6C74` | Faint wave lines across the water (texture, not a state) |
| `channel` | `#8FB9B6` | Thin line for an open channel between two islands with no bridge |
| `sand` | `#EBD7A2` | Island discs (the land), with a drop shadow |
| `shadow` | `#082229` | Drop shadow under the island discs, at 55 % alpha |
| `wood` | `#D8A866` | Bridge planks (4.2:1 on `water`) |
| `wood_dark` | `#6E4826` | Cross-ties on each plank band |
| `ink` | `#173B42` | All text, island numerals, island outlines (icon numerals) |
| `ink_muted` | `#4D6A6E` | Helper and caption text |
| `accent` | `#1E6E76` | Primary button fill, bridges, kicker label (icon ground) |
| `accent_hover` | `#17606A` | Primary hover |
| `accent_pressed` | `#114B53` | Primary pressed |
| `accent_ink` | `#FFFFFF` | Text on `accent` |
| `pale_hover` | `#CFE4E0` | Secondary hover |
| `pale_pressed` | `#C5DFDD` | Secondary pressed |
| `gold` | `#F2C46D` | Selected-island outer ring, completed-island glow |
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
- Non-text on the board: `sand` disc with `ink` numeral 8.49:1; white island letter on the `ink` badge 12.06:1; `gold` selected ring on `water` 5.60:1; `wood` planks on `water` 4.22:1; `wood_dark` cross-ties on `wood` 2.71:1 (texture only, not the state cue); `channel` line on `water` 4.25:1; `focus` on `bg` 3.25 and on `surface` 3.65 (meets the 3:1 focus-indicator minimum).
- The island shape is the sand disc with its ink outline and drop shadow; the number is the ink numeral. The planks carry the bridge count by shape (one band or two bands), so no state depends on colour alone.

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
| Heading (`HARBOR n OF 180 • name`) | 16 | semibold | `ink` |
| Meta line (chapter · next badge goal, one line) | 16 | regular | `ink_muted`, may wrap |
| Body / instructions / status | 15 | regular | `ink`, line wrap on |
| Button label | 16 | semibold | min 48 px tall |
| Island numeral (cell digit) | 23 | bold | `ink` on island fill |
| Island letter | 13 | regular | `light` on an `ink` badge at the island's lower-right edge, clamped inside the board |
| Helper text | 13 | regular | `ink_muted` |

## 4. Spacing and layout

- **Layout order (round 3):** kicker, title, rule paragraph, heading, one meta line, board, progress count,
  status line, [how-to line, first board only], island letter chips (one row), Undo · Hint · Restart (Undo tonal, the others outline; nothing filled),
  Previous · Next harbor · Today's board (one quiet row), Reduce motion, Copy this challenge (quiet), [map note, first board only].
  No control on the board screen is filled.
- **Base unit:** 4 px. Side margin **17 px**, top 22, bottom 24.
- **Vertical rhythm:** 11 px between column items; 8 px gap between grid and row buttons.
- **Board:** minimum 340 px tall, expands horizontally, island ring at least 23 px radius.
- **Touch target:** minimum **48 px** (buttons 54 px, island buttons 54 px tall, 4 per row).
- **Safe margins:** the scroll container handles short screens; no essential control is shrunk below 48 px.
- Layout is the same in portrait at 414×896 and at smaller phone sizes; nothing sits under the bottom safe area.

## 5. Components

- **Board (map):** the `water` fills the full width of the board, with faint `ripple` lines across it.
  Island positions sit on a 4 × 4 grid inset 10 % from each edge.
- **Board island (cell):** `shadow` drop disc (55 % alpha, offset 2, 5 px) under a `sand` disc
  (r 23) with a 2 px ink outline and an ink numeral (23 px). Selected: an outer `gold` ring (r 31,
  3 px), and
  the island's accessibility description ends with ", selected". Completed (total matched): a small
  `surface` disc with an ink check mark at the island's upper right, plus the gold glow sweep; the
  accessibility description reads "Required n, currently n bridges".
- **Bridge:** a possible bridge (no planks yet) is a 2 px `channel` dashed guide between the islands (6 px dash, 5 px gap), so it never reads as a built bridge; built bridges stay solid planks. One bridge = one
  9 px `wood` plank band; two bridges = two 6 px `wood` bands, 13 px apart, with water between.
  Each band has short `wood_dark` cross-ties every 10 px, so the planks read as planks.
- **Island letter chips (nonprecision alternative, one row):** the letter only (A to H), 54 px circle-pill outline,
  1 px `ink` border, ink text; hover `pale_hover`, pressed `pale_pressed`, focus 3 px `focus` border; accessibility name "Choose island A".
- **Tonal button (Undo, the one tonal control):** `surface_alt` fill, 1 px `ink` border, ink text; hover `pale_hover`;
  pressed `pale_pressed`; disabled keeps the `surface_alt` fill with a 1 px `disabled_ink` border and `disabled_ink` text, so the tonal shape stays visible.
- **Secondary button (Hint, Restart):** outline; transparent fill, 2 px `ink` border, ink text;
  hover `pale_hover`; pressed `pale_pressed`; focus 3 px `focus` border; disabled 1 px `disabled_ink` border with `disabled_ink` text.
  Hint is never filled: a help button must not look like the main action.
- **Navigation (quiet text row, Previous, Next harbor, Today's board, Copy this challenge):** no fill, no border,
  `ink_muted` text (full `ink` on hover, pressed and focus, because muted fails 4.5:1 on the pale hover fill); 54 px tall;
  the three navigation links share one centred row; Copy stays a text-style line of its own; disabled as above.
- **Reduce motion toggle:** `CheckButton` labelled "Reduce motion", 48 px tall, `ink` text,
  placed under the navigation row.
- **Status banner (feedback label):** 16 px `ink` text with a leading word that states the state
  ("Solved", "Cannot connect", "Island B selected"). Never a color-only indicator. When nothing is wrong
  the line is empty: the rules are already on screen and the count is on the progress line.
- **Help lines:** the letter-button explanation and the map note show on the first journey board only (state level 0, not Today's board).

## 6. States

| State | Visual | Text / non-color cue |
| --- | --- | --- |
| Idle | sand island, ink outline, no ring | counts line |
| Selected | outer `gold` ring r 31, 3 px | "Island B selected. Now choose its neighbor." |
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
act: tap two islands (or the letter buttons) to cycle 0 -> 1 -> 2 bridges; Undo, Hint, Restart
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

180 authored boards (round N = 180, generated by `tools/levelgen/bridge-isles.py`), read from `scripts/level_factory.gd`. Every board is on the same 5 × 5 grid (the grid stays 5 × 5: `rules.gd` accepts positions 0..4). The rules never change: one to two bridges per pair, nearest visible neighbours only, no crossings, every island total exact, all islands connected. Each board has one solution (`tests/test_levels.gd`, `tests/test_rules.gd`).

| Boards | Islands | Pairs (edges) | Total bridges | Doubles / singles / empty pairs in the answers |
| --- | --- | --- | --- | --- |
| 1–48 | 5 | 4–5 | 4–6 | 6 / 186 / 8 |
| 49–96 | 6 | 5–6 | 5–11 | 82 / 163 / 16 |
| 97–144 | 7 | 6–8 | 6–15 | 148 / 159 / 20 |
| 145–180 | 8 | 7–10 | 7–18 | 123 / 148 / 20 |

Bands are island counts in ascending order (5, 6, 7, 8 islands). The 180 boards are chosen and ordered by `schedule()` in the generator from a pool of the 60 previously shipped boards and about 2,500 generated candidates per band. 176 of the 180 boards are the same as in the previous round; the ramp repair (below) swapped four boards for unused boards from the same pool. Board 1 is Gull Reach. Journey progress is saved by board index, so a player's saved position now points at a different board for most indices.

### Ideas and the introduction schedule (L5, G6)

An **idea** is a tag a board uses, computed from its data: its island count, a double bridge, a clue value, a visible junction (an island that can join three or four neighbours), an unbridged visible pair, two visible bridges that cross, or an answer made only of doubles. `scripts/level_plan.gd` `ideas_in()` computes the tags from the board, and `IDEA_NAMES` names each one. The generator's `tags()` computes the same tags; `tests/test_level_plan.gd` walks all 180 boards and asserts the rules below.

- Board 1 has the fewest ideas (islands_5 only: single bridges, clues 1 and 2, five islands). Other boards may tie with it.
- Each board adds at most one idea not seen on an earlier board.
- A new idea comes at least every 12 boards: the largest gap between introductions is 12, and the first new idea after board 1 is at board 2.
- The last new idea (board 169, crossing) is at or after board 168 = N − 12.

| Board | Idea introduced |
| --- | --- |
| 1 | five islands (the smallest map; the core rule) |
| 2 | an unbridged visible pair (`empty_pair`) |
| 14 | an island that can join three neighbours (`junction_3`) |
| 26 | an island numbered 3 (`clue_3`) |
| 38 | a double bridge in the answer (`double`) |
| 49 | six islands (`islands_6`) |
| 61 | an island numbered 4 (`clue_4`) |
| 73 | an island that can join four neighbours (`junction_4`) |
| 85 | an island numbered 5 (`clue_5`) |
| 97 | seven islands (`islands_7`) |
| 109 | an island numbered 6 (`clue_6`) |
| 121 | an island numbered 7 (`clue_7`) |
| 133 | an island numbered 8 (`clue_8`) |
| 145 | eight islands (`islands_8`) |
| 157 | an answer made only of double bridges (`all_double`) |
| 169 | two visible bridges that cross (`crossing`) |

Ideas are introduced on the easiest allowed board: the scheduler takes the lowest-difficulty board whose only unseen idea is the new one. Introduction and test are not both enforced: boards in the three slots after an introduction prefer boards that use the new idea, but no check requires it. **Not met as the checklist describes:** the first double bridge is at board 38, not at board 2. Boards 1 to 37 have no double bridges. The scheduler found no 5-island candidate whose only unseen idea was a double bridge at board 2, so the double could not come earlier without weakening the one-idea rule. Fixing this needs more 5-island candidates with clues 1 and 2 only.

### Breathers (L6)

Breathers sit at boards 9, 18, 26, 36, 45, 54, 63, 72, 81, 89, 99, 108, 116, 126, 135, 144, 153, 162 and 171 (19 breathers; each window 9k − 1 to 9k + 1 holds one). Board 180 has no next board, so it is not a breather. Each breather is the easiest board allowed at its position and scores below the mean of the four boards before it and below the board after it. Board 1 is among the 3 easiest. Scores (score; mean of the four before; next board): 9 1304; 1979.00; 2804. 18 1304; 1754.00; 2504. 26 1304; 2129.00; 1904. 36 1304; 1904.00; 2804. 45 1904; 2129.50; 2504. 54 1608; 2057.25; 1908. 63 1605; 2356.25; 2809. 72 1605; 2055.75; 1606. 81 1906; 2281.25; 2207. 89 1608; 2132.75; 1906. 99 1906; 2358.00; 1911. 108 1906; 3033.00; 1908. 116 1906; 3183.00; 2207. 126 2515; 3034.75; 3411. 135 2213; 2737.00; 2511. 144 1906; 2737.75; 2207. 153 2207; 3635.25; 2515. 162 2207; 3484.75; 2818. 171 2207; 3784.75; 4007. `tests/test_breathers.gd` checks a breather in each window 9k − 1 to 9k + 1 (k = 1..19). Difficulty is `breather_score()`: 100 × solver search nodes on the whole board + total bridges in the reference answer (tie-break). Solver nodes are a proxy, not measured play time.

**Ramp (QA L4).** No board is a spike: no board scores more than max(1.25 × next, next + 1), where next is the hardest of the five boards after it (`tests/test_breathers.gd` prints `ramp spikes=0 worst_ratio=1.24`). The generator first reorders each island band by annealing; any spike left is covered by a harder unused board placed in one of the five slots after it (`hard_board_after()`, four times this round).

The boards that need a plain (not forced) hint nudge are now levels 14, 23, 37, 42, 46, 51, 56, 59, 75, 104, 114, 118, 148, 156, 158 and 168 (16 levels, up from 2). `tests/test_hints.gd` pins those indices. Levels 14 and 23 are early, so the first journey boards need a connectivity argument for their hints. Not fixed in this round.

- **Names:** 180 names, all distinct, 9 to 16 characters long (checked by the generator). Generated names are two-word place-names (for example Mallow Mere, Dove Rest).
- **Level 1 teaching:** board 1 (Gull Reach) has 5 islands, 4 pairs and single bridges only, with no doubles, so it teaches the connect-and-total rules.

## Content runway

Estimates only; no solve time has been measured in play. The estimate uses the island count: 5 islands 2 min, 6 islands 3 min, 7 islands 4 min, 8 islands 5 min.

| Islands | Boards | Estimated minutes per board (unmeasured) | Subtotal |
| --- | --- | --- | --- |
| 5 | 48 | 2 | 96 min |
| 6 | 48 | 3 | 144 min |
| 7 | 48 | 4 | 192 min |
| 8 | 36 | 5 | 180 min |
| **Total** | **180** | | **612 min ≈ 10.2 hours** |

The checklist target (L7) is 10 hours for a player who plays 15 minutes a day, which is 600 minutes. **The runway meets the target:** 612 minutes on these estimates, about 41 days at 15 minutes a day. Today's board draws from the same 180, so it adds no new content.

### Content pipeline (L8)

`python3 tools/levelgen/bridge-isles.py --fresh SEED [--count N] [--out PATH]` (default N = 20) makes N new boards from SEED with the same builder and checks as the shipped set (unique solution, rules, no symmetric duplicates, no board equal to a shipped one). It never writes into `games/`; `--out` writes JSON only to the path given. Its last line is `FRESH bridge-isles seed=<SEED> made=<N> verified=<N> shipped_duplicates=0 seconds=<T>`, and it exits 0 only when made == verified == N. Example: `--fresh 424242` gave `made=20 verified=20 shipped_duplicates=0`. Fresh boards skip the idea schedule. Their names come from the 192 existing prefix and suffix combinations: 14 are unused by shipped boards, so the rest reuse shipped names, and an adopted board must be renamed if it clashes. No new hand-written content is needed. Running without `--fresh` still writes the same `level_factory.gd`, byte for byte.

## Hints, daily board and badges

- **Hints** (`scripts/hints.gd`, `scripts/hint_log.gd`): `_hint()` in `scripts/main.gd` calls `Hints.next_hint()` on the board's answer. A wrong pair (too many bridges) is named on the first press and not changed. Otherwise the first press on an unchanged board names the island that still needs bridges and its forced pair, and pulses it; the second press on the same board adds one bridge to that pair through `_set_bridge()`, so Undo removes it. Hints are free and unlimited, and Hint is disabled once the board is solved. Reveals are counted per board key on this device and shown as "Solved with N hints." Journey boards use their index as the key; today's board uses `Daily.level_key(date)`.
- **Today's board** (`scripts/daily.gd`, `scripts/main.gd` `_toggle_daily()`): one board per local date, `Daily.index_for(today, Factory.COUNT)` (180). Pressing it copies the journey state, plays the daily board in that copy, and disables Previous and Next. The saved journey, its position and its unlocked boards are never written while the daily board is open (`_save()` writes the copy). **Back to my boards** returns to the journey board. The label under the button shows `Daily.status_text(today)`, refreshed on every move. A solve calls `Daily.record_solve`, does not unlock boards and does not count toward badges. The streak forgives one missed day.
- **Badges and next goal** (`scripts/milestones.gd`): each journey solve calls `Milestones.record(str(index), Factory.COUNT)` from `_on_solved()`; a new milestone line is appended to the solve message. A line under the heading shows the badges earned and the next goal, joined by "  •  ". Badges come at 10 (First Ten), 25 (Quarter Hundred), 50 (Half Hundred) and at all 60 boards (Every Board).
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
