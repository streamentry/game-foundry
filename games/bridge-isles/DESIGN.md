# Bridge Isles — visual and motion system (v0.3, sea-teal / sand / wood)

> **Telemetry:** Configured native releases send minimal first-party usage statistics (such as app opens, sessions and active days) to count monthly active devices (a proxy for MAU). Collection is on by default with a Settings off switch; builds without telemetry configuration, Web exports and forks send nothing. No user content is sent. See [Game Foundry telemetry policy](../../docs/TELEMETRY.md).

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

The identity is a **sea-teal / sand / wood** harbor map on warm paper, matching the app icon's
teal ground and gold islands. The board is a dark sea card with paper grain and wave strokes;
islands are sand discs; bridges are wooden planks. Ink carries all information around the board.
Board tokens live in `scripts/harbor_board.gd`, screen tokens in `scripts/main.gd`.

**Screen (paper and controls)**

| Token | Hex | Use |
| --- | --- | --- |
| `bg` | `#F3EFE2` | Screen background (warm paper with a 4 % ink grain) |
| `surface` | `#FFFCF3` | Raised panels |
| `surface_alt` | `#DCEBE8` | Undo (tonal) fill, progress chip |
| `ink` | `#173B42` | All text, title, hairline-adjacent heading |
| `ink_muted` | `#4D6A6E` | Matched count, the one meta line (chapter and badge goals), quiet links, helper text |
| `accent` | `#1E6E76` | Primary button (Next harbor), masthead hairline |
| `accent_hover` / `accent_pressed` | `#17606A` / `#114B53` | Primary hover / pressed |
| `pale_hover` / `pale_pressed` | `#CFE4E0` / `#C5DFDD` | Secondary hover / pressed |
| `success` / `error` | `#2F6B3E` / `#A3352A` | Solved sentence / invalid-move sentence |
| `focus` | `#B5770D` | Keyboard / switch focus ring on controls |
| `disabled_bg` / `disabled_ink` | `#E4E8E3` / `#56686B` | Disabled button |

**Board (sea, sand, wood)**

| Token | Hex | Use |
| --- | --- | --- |
| `sea` / `sea_deep` | `#2B7A82` / `#17525B` | Board water / 3 px frame, radius 18, soft drop shadow |
| `wave`, `guide` | pale teal at 16 % / `#EDFCFA` at 80 % | Fixed wave arcs (decorative); 3 px guide line for every legal pair |
| `sand` / `sand_rim` / `sand_hilite` | `#F2C46D` / `#B98338` / `#FFE7A8` | Open island disc, rim, top-left highlight |
| `wood` / `walnut` / `wood_light` | `#B9824C` / `#2A1808` / `#E2B983` | Bridge plank core, 3 px walnut edge, grain line |
| `done_fill` / `done_rim` | `#14343A` / `#F2C46D` | Finished island (dark disc, sand rim, white numeral) |
| `ink_edge` | `#071A1F` | Island outline, letter badge, dark ring under the selection ring |
| `brass_light` | `#FFD36E` | Selected-island ring (inner and outer) |
| `hint` | `#FFE08A` | Dashed hint line |
| `error_ring` | `#FFC4BE` | Dashed ring on an over-full island |

**Contrast (WCAG 2.2, computed 2026-12-01):**
- Text: `ink` on `bg` 10.49; `ink` on `surface_alt` 9.82; `ink_muted` on `bg` 5.07; white on `accent` 5.92.
- Board text: `ink` numeral on `sand` **7.41**; white numeral on `done_fill` **13.27**; cream letter on its `ink` badge **11.76**.
- Board non-text marks (WCAG 1.4.11, need 3 : 1 against the water; tested in `tests/test_board_contrast.gd` on plain `sea` and on `sea` with the darkest grain the texture adds):
  - `ink_edge` island outline **3.58** (was `ink` 2.42); letter badge fill **3.58** (was 2.42); dark ring under the selection **3.58**.
  - `brass_light` selection ring **3.52** (was `brass` #E0A93B 2.35); `error_ring` over-full dashes **3.30** (was 2.46).
  - `walnut` plank edge **3.41** (was `wood_dark` 1.94); the `wood` fill (1.51) sits inside that edge and is not counted on its own.
  - Guide line (80 % `#EDFCFA`) **3.66** (was 30 % pale teal 1.72); `hint` on `sea` 3.87; `sand` island disc **3.06** and finished rim 3.06 (the island shape cue; the ink outline is the edge that is tested).
  - Darkest-grain figures are 0.1–0.2 lower; the test reports both.
  - Wave arcs are decorative and not counted.
- Selection, over-full and bridges are always also stated in text ("Island B selected…", "too many bridges", "N of M island totals matched").

**State is never color-only:** finished island = dark disc with white numeral and a check mark (survives grayscale) and "finished" in its accessibility description; over-full = dashed ring plus the status sentence; selected = double ring plus "Island B selected" text; solved = "All islands match…" sentence; disabled = greyed fill plus the native disabled state.

## 3. Typography scale

Literata (variable, bundled in `fonts/`, pinned to weight 700) for the title, island numerals and
letters; the engine default sans for everything else. All sizes in px at 414 pt width; nothing
renders below 16 px (`test_text_size`). Larger text scales every size by 1.25.

| Role | Size | Weight | Notes |
| --- | --- | --- | --- |
| Title (`Bridge Isles`) | 27 (fits down to 18) | Literata 700 | `ink`; shrinks to stay on one line beside the chip (22 px at 375 pt) |
| Progress chip (`Harbors charted: n of 180`) | 16 | regular | `ink` on `surface_alt`, never wraps |
| Heading (`HARBOR n OF 180 • name`) | 16 | regular | `ink` |
| Body / status / buttons | 16 | regular | wrap on; buttons 54 px tall |
| Island numeral | 23 | Literata 700 | `ink` on sand; white on finished |
| Island letter | 16 | Literata 700 | cream on an `ink` badge, upper left of the island |

## 4. Spacing and layout

- **Base unit:** 4 px. Side margin **17 px**, top 14, bottom 24; 10 px between column items.
- **Order (top to bottom):** masthead (title + chip) · accent hairline · harbor heading · board (min 352 px) · **Undo · Hint · Restart** · **Previous · Next harbor** · caption (matched count + status sentence, 2 px apart) · island letter chips (one row) · one meta line (chapter, then badges and next goal) · How to play (rules, plus the letter-chip explanation) · Today's board · settings · Copy this challenge · footer note.
- The board and every play control fit above the fold at 414×896 and at 375×667.
- **Touch target:** minimum **48 px** (buttons and island letter buttons 54 px; board hit radius 33 px).
- **Safe areas:** content is inset by `SafeArea`; the paper background stays full-bleed.

## 5. Components

- **Board island:** drop shadow, `sand_rim` disc (r 23) with a `sand` fill and highlight, 2.5 px `ink_edge` outline, Literata numeral. Finished: `done_rim` disc, `done_fill` centre, white numeral, cream check badge at the upper right. Selected: `ink_edge` 6 px ring with a `brass_light` 3 px ring at r 29 and an outer `brass_light` ring at r 35; the accessibility description ends ", selected".
- **Bridge:** a dashed 3 px `guide` line (8 px dashes) marks each legal pair that has no bridge yet, so a possible bridge never reads as built; built planks cover the guide. One bridge = one wooden plank (10 px core, 2 px dark edge, light grain line, 3 px drop shadow); two bridges = two 6 px planks offset 8 px.
- **Island letter chips (nonprecision alternative):** the letter only, in a 54 px circle-pill outline (1 px `ink` border, ink text, pale hover and pressed fills), accessible name "Choose island A", one row after the caption, shown for the board's islands only.
- **Primary button (Next harbor):** `accent` with hover/pressed tokens, 3 px `focus` border, radius 12, subtle shadow.
- **Tonal button (Undo):** `surface_alt` fill with a 1 px `ink` border, the one tonal control.
- **Outline buttons (Hint, Restart, Previous):** transparent fill, 2 px `ink` border, pale hover and pressed fills, 3 px `focus` border. Hint is never filled: a help button must not look like the main action.
- **Quiet links (How to play, Today's board, Copy this challenge):** no fill or border; `ink_muted` text that turns full `ink` on hover, pressed and focus.
- **Caption:** matched count in `ink_muted`, then the status sentence in `ink` (`success` when solved, `error` for an invalid move), set 2 px apart under the controls.

## 6. States

| State | Visual | Text / non-color cue |
| --- | --- | --- |
| Idle | sand island, ink outline, no ring | counts line |
| Selected | `ink_edge` + `brass_light` ring r 29 and outer `brass_light` ring r 35 | "Island B selected. Now choose its neighbor." |
| Related / peer | none shipped; the board does not highlight neighbors | the helper line names the rule |
| Conflict | the two islands shake 7 px (medium tier) | "Those islands cannot connect directly; choose a visible neighbor." |
| Completed island | dark `done_fill` disc with a sand rim, a white numeral and a check mark at the upper right on the board; gold glow sweep on that island (medium tier) | "N of M island totals matched"; button description ends ", finished" |
| Over-full island | dashed `error_ring`, 3 px, r 28 around the island | "Island X has too many bridges." |
| Hint shown | dashed `hint` line along the named pair, no motion | the hint sentence; cleared by the next tap, Undo, Restart, a reveal or a harbor change |
| Solved | every island sweeps, then 22-piece burst (large tier) | "All islands match and every bridge connects. Well done." from `Rules.status`, in `success` |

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
2a. `tests/test_board_contrast.gd` passes: every board mark is at or above 3 : 1 on the sea and on the darkest grain.
3. Reduce motion on: placing a bridge, a conflict, a level change and a solve produce no tween and no celebration pieces.
4. Reduce motion off: each motion in §7 ends with scale 1, position 0, alpha 1 and no running tween.
5. Selecting, placing, undoing, restarting and navigating harbors never leaves an island misaligned or half-faded.
6. The solved banner reads "Solved" and no conflict text remains visible.
7. Headless tests (`test_rules`, `test_progress`, `test_scene`, `test_motion`) exit 0 with no `SCRIPT ERROR`, `Parse Error` or `ERROR:` lines.
8. Visual check against `icon.png` in an in-engine capture: the palette reads as one family with the icon.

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
act: tap two islands (or the letter chips) to cycle 0 -> 1 -> 2 bridges; Undo, Hint, Restart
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

Bands are island counts in ascending order (5, 6, 7, 8 islands). The 180 boards are chosen and ordered by `schedule()` in the generator from a pool of the 60 previously shipped boards and about 2,500 generated candidates per band. Only 6 of the previously shipped boards are in the 180; the rest are generated. Board 1 is Mallow Mere. Journey progress is saved by board index, so a player's saved position now points at a different board for most indices.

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

Breathers sit at boards 9, 18, 27, …, 171 (every 9th board; 19 breathers). Board 180 has no next board, so it is not a breather. Each breather is the easiest board allowed at its position and scores below the mean of the four boards before it and below the board after it. Board 1 is among the 3 easiest. Scores (score; mean of the four before; next board): 9 1304; 1679.0; 1904. 36 1304; 1904.0; 1904. 54 1605; 1608.0; 1906. 99 1906; 2506.75; 1911. 153 2207; 2736.5; 3108. 171 2207; 3884.75; 4710. `tests/test_breathers.gd` checks a breather in each window 9k − 1 to 9k + 1 (k = 1..19). Difficulty is `breather_score()`: 100 × solver search nodes on the whole board + total bridges in the reference answer (tie-break). Solver nodes are a proxy, not measured play time.

Because the order was rebuilt, the boards that need a plain (not forced) hint nudge are now 14–17, 84, 92, 94, 96, 137, 142, 143, 166, 167, 179 and 180 (15 boards, up from 2). `tests/test_hints.gd` pins those indices. Boards 14–17 are early, so the first journey boards need a connectivity argument for their hints. Not fixed in this round.

- **Names:** 180 names, all distinct, 9 to 16 characters long (checked by the generator). Generated names are two-word place-names (for example Mallow Mere, Dove Rest).
- **Level 1 teaching:** board 1 (Mallow Mere) has 5 islands, 4 pairs and single bridges only, with no doubles, so it teaches the connect-and-total rules.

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

- **Hints** (`scripts/hints.gd`, `scripts/hint_log.gd`): `_hint()` in `scripts/main.gd` calls `Hints.next_hint()` on the board's answer. A wrong pair (too many bridges) is named on the first press and not changed. The named pair is drawn as a dotted line. Otherwise the first press on an unchanged board names the island that still needs bridges and its forced pair, and pulses it; the second press on the same board adds one bridge to that pair through `_set_bridge()`, so Undo removes it. Hints are free and unlimited, and Hint is disabled once the board is solved. Reveals are counted per board key on this device and shown as "Solved with N hints." Journey boards use their index as the key; today's board uses `Daily.level_key(date)`.
- **Today's board** (`scripts/daily.gd`, `scripts/main.gd` `_toggle_daily()`): one board per local date, `Daily.index_for(today, Factory.COUNT)` (180). Pressing it copies the journey state, plays the daily board in that copy, and disables Previous and Next. The saved journey, its position and its unlocked boards are never written while the daily board is open (`_save()` writes the copy). **Back to my boards** returns to the journey board. The label under the button shows `Daily.status_text(today)`, refreshed on every move. A solve calls `Daily.record_solve`, does not unlock boards and does not count toward badges. The streak forgives one missed day.
- **Badges and next goal** (`scripts/milestones.gd`): each journey solve calls `Milestones.record(str(index), Factory.COUNT)` from `_on_solved()`; a new milestone line is appended to the solve message. The one meta line under the island chips shows the chapter, the badges earned and the next goal, joined by "  •  ". Badges come at 10 (First Ten), 25 (Quarter Hundred), 50 (Half Hundred) and at all 180 boards (Every Board).
- **Known gap (G4):** Undo after the move that solves a journey board restores the board, but not the unlocked count, so the next board stays unlocked. Undo restores the board in every other case. `tests/test_undo_fuzz.gd` starts each random board with at most E − 2 correct bridges, so its 1,000 moves never complete a board and do not reach this case. Not changed here.

## Events

The game collects no game-specific event-funnel analytics. Store reports provide installs and crashes; shared first-party telemetry provides monthly active device counts. The events below are named by the checklist (E2); the game does not send any of them.

| Event | Where it happens in code |
| --- | --- |
| First launch | `main.gd` `_ready()`: the save file is absent, so `Progress.load_saved()` returns a fresh state. |
| Level start | `main.gd` `_load_level()`, called on launch, Previous, Next, Today's board and Back to my boards. |
| Level solve | `main.gd` `_set_bridge()` and `_undo()` call `_on_solved()` when the board becomes complete. |
| Level quit | No hook. The app has no quit or background handler, and Previous and Next change the board without a separate quit event. |
| Hint | `main.gd` `_hint()`, with the `HintLog.step()` result: nudge, reveal or mistake. |
| Daily play | `main.gd` `_toggle_daily()` (start) and the daily branch of `_on_solved()` (solve, `Daily.record_solve`). |

## Journey, restart and board marks

- **Board marks** (`island_states()` in `scripts/rules.gd`, drawn by `scripts/harbor_board.gd`): each island is `done` (its total matches), `over` (too many bridges) or `open`. A done island has a teal fill, a white numeral and a check mark; an over-full island has a dashed red ring; the selected island keeps its outer ring. Every state has a shape or text cue as well as colour. Island letters are 16 px. Island buttons add "finished" or "too many bridges" to their accessible description.
- **Hint line:** a nudge or a mistake draws a dotted line along the pair it names. The line clears on the next island tap, Undo, Restart, a reveal or a harbor change.
- **Restart is undoable:** a board with bridges goes onto the Undo history, so Undo brings them back. Restart on a blank board adds nothing.
- **Harbors charted:** the line under the heading reads "Harbors charted: N of 180". The save keeps an optional sorted `solved` list (version stays 1). Old saves infer harbors `0 … unlocked − 2` as solved, because unlocking requires a verified solve. Today's board never charts a harbor. Milestone messages come only from the shared badges (10, 25, 50, 100, 150 boards and every board), so a solve never shows two milestone lines.
- **Tests:** `tests/test_scene.gd` (hint line, Restart undo, 1,000 seeded moves that each undo exactly), `tests/test_progress.gd` (save format, milestones), `tests/test_rules.gd` (island states).
