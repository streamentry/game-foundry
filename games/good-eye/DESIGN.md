# Good Eye — DESIGN.md (upgrade pass)

> **Telemetry:** Configured native releases send minimal first-party usage statistics (such as app opens, sessions and active days) to count monthly active installs (a proxy for MAU). Collection is on by default with a Settings off switch; builds without telemetry configuration, Web exports and forks send nothing. No user content is sent. See [Game Foundry telemetry policy](../../docs/TELEMETRY.md).

## 1. Positioning and emotional promise
Good Eye asks one question: how close to half can you cut this shape by eye? The promise is a quiet, exact moment: you commit a line, the shape splits cleanly, and the numbers say how good your eye is. It is a judgment game for adults, not a brain-training claim and not a "senior" product.

**Adjectives:** warm, precise, quietly playful.
**Signature interaction:** the cut. The moment you press Cut, the two revealed parts slide apart from one seam to a 7 px gap over 260 ms. It is the only large visual change in the game.

## 2. Color tokens
Palette is drawn from the icon: cream field, cobalt-to-deep-teal family, one warm coral-ochre counterpoint. In-game teal (`accent`) sits in the same family as the icon's cobalt, and the ochre `shape` mirrors the icon's warm accent.

| Token | Hex | Use |
| --- | --- | --- |
| `bg` | `#F8F6EF` | Screen background (paper) |
| `surface` | `#EFECE4` | Card and panel surface (not the board) |
| `mat` | `#2B4A43` | Board mat: the deep teal ground the shape lies on |
| `mat_grain` | `#34564E` | Light speck on the mat (fixed grain, texture only) |
| `mat_grain_dark` | `#223F39` | Dark speck on the mat (fixed grain, texture only) |
| `shadow` | `#0F221D` | Soft shadow under cut paper (drawn at 16% opacity in three steps) |
| `surface_alt` | `#EAE3D3` | Secondary button fill |
| `surface_alt_hover` | `#E0D6C4` | Secondary button hover/pressed |
| `ink` | `#223D35` | Headings, cut guide, outlines |
| `ink_muted` | `#52675E` | Supporting and status text |
| `accent` | `#24786D` | Primary button, active mode, eyebrow |
| `accent_hover` | `#1B5E54` | Primary button hover/pressed |
| `accent_ink` | `#FFFFFF` | Text on `accent` |
| `success` | `#2E6B45` | Celebration pieces only |
| `error` | `#9E3E40` | Invalid-aim status text |
| `focus` | `#223D35` | 3 px focus ring on every control |
| `disabled` | `#DFE0D9` | Disabled button fill |
| `shape` / `part_a` / `part_b` | `#DFC68F` / `#6FA99C` / `#DCA36D` | Uncut shape and revealed parts |
| `outline` | `#27463D` | Shape outline on the board |
| `cut` | `#203D36` | The player's cut line: a taut thread, a 3 px dark core with a 1 px `bg` highlight beside it, and end dots with a `bg` centre |

**Contrast (WCAG 2.x, computed):**
- `ink` on `bg` 10.87:1; `ink` on `surface` 9.95:1; `ink` on `surface_alt` 9.19:1.
- `accent_ink` on `accent` 5.27:1; `accent_ink` on `accent_hover` 7.57:1.
- `error` on `surface` 5.53:1; `error` on `bg` 6.04:1.
- `ink_muted` on `bg` 5.61:1 (supporting text).
- `focus` (`ink`) on `bg` 10.87:1, above the 3:1 non-text minimum.
- `disabled` text (`ink_muted` on `disabled`) 4.57:1. Disabled controls are exempt from contrast rules; the state is also shown by the label and the greyed fill.

**State is never color-only:** the result always appears as numbers (A %, B %, points off an even split, and in Levels how far outside the target). Invalid aim is a text sentence and a shake. The error colour only reinforces the sentence. The two revealed parts are told apart by the letters **A** and **B** drawn on each part (24 px, `ink`, 4.4:1 on `part_a`), not only by `part_a` and `part_b`. The cut guide is a dark line with end dots, so it differs from the outline by shape as well as colour. Checked in the QA pass: every state (idle, aimed, invalid, passed, not passed, locked, revealed) has a words or numbers signal.

## 3. Typography scale
System font fallback, no custom font files. Sizes in px.

| Role | Size | Weight | Used for |
| --- | --- | --- | --- |
| Eyebrow | 16 | regular | "GOOD EYE / A MATTER OF HALVES" |
| Title | 30 | regular | "How close to half?" |
| Result | 24 | regular | A %, B % result line |
| Body / buttons | 16 | regular | Instructions, button labels |
| Caption | 16 | regular | Level or round line, target, detail, footer hint |
| Status | 16 | regular | Live aim status and pass or retry message |

Floor: no text in the game is smaller than 16 px. Pairing: one family, four distinct sizes for hierarchy. No second typeface.

## 4. Spacing and layout
- Base unit 4 px; section gap 12 px; action gap 8 px.
- Side margin 18 px; bottom 26 px. Column scrolls on compact phones (414×896 checked).
- Minimum touch target 48 px; all buttons are 54 px high, primary actions 60 px.
- Board 320 px minimum height, full width.
- **Reading order (414×896, first screen):** eyebrow, heading, one rule line, one meta line (level · chapter · badge goal), the journey strip, the board, the cut result, Move/Turn, **Cut shape** (the only filled control before a cut; fully visible without scrolling), then the utility row, the status line, the navigation row, the daily line, the mode switch, Reduce motion, Sound and Vibration.
- Above the board there are no mode tabs and no "new board" line: the header is one heading, one rule line, one meta line and the strip.

## 5. Components
- **Board:** the `mat` ground with its fixed grain. The shape is a piece of cut paper (`shape`, outline 2.5 px `outline`) with a soft `shadow`; the two revealed parts each keep their own shadow as they part. The cut is a taut thread (see `cut`) with end dots of radius 6 px.
  - Contrast on the board: `shape` on `mat` 5.83:1; the dark thread core on `shape` 7.08:1; the `bg` highlight on `mat` 8.98:1. The A and B letters stay `ink` on their parts (above).
- **Given / clue cell:** not applicable (no grid).
- **Controls row:** four equal 54 px buttons (Move −, Turn −, Turn +, Move +).
- **Primary button (Cut shape):** fill `accent`, label `accent_ink`, radius 14, shadow 3 px at 18% `ink`, offset y 2.
  - normal: `accent` · hover: `accent_hover` · pressed: `accent_hover`, no shadow · focus: 3 px `focus` ring · disabled: `disabled` fill with `ink_muted` label.
- **Utility row (outline):** Hint, Share challenge, Retry shape. Each is an outline of one size: transparent fill, 2 px `ink` border, radius 14, `ink` label. Retry (the restart) is always last. hover: `surface_alt_hover` fill · focus: ring · disabled: no outline, label `ink_muted` (5.6:1 on `bg`), so it reads as unavailable by weight, not by near-invisibility.
  - Share challenge shows in Practice and Daily only.
- **Navigation row (quiet text):** Previous level (Levels only), then Next level or Next shape. No fill and no outline; disabled keeps the muted label. Next level is enabled only after a passing result.
- **Mode switch (quiet segmented row):** three text segments (Levels, Practice, Daily five) below the actions, no fill and no track, 48 px high. The active segment has a 2 px `ink` outline; the others have none. Hover: `surface_alt_hover` fill. The outline shows the active mode without colour.
- **Daily line:** `Daily.status_text` in `ink_muted`, above the mode switch.
- **Reduce motion toggle:** CheckButton, 48 px high, 16 px label, `ink`.
- **Status banner:** 16 px `ink_muted` line under the board; `error` colour when the aim is invalid or a level is not yet passed.

## 6. States
- **Idle:** shape uncut, guide line in `ink`. In Levels the target appears under the board ("within X points of an even split") and the first cut is blind, as in Daily five.
- **Selected / aimed:** guide line moves. Practice describes the imbalance ("A side is larger…"); Levels and Daily stay silent about direction.
- **Related / peer highlight:** none (single shape, no peers).
- **Conflict (invalid aim):** the line does not cross the shape; the headline reads "Move the line across the shape." (not "Your cut is ready"), the status line turns `error`, the text says what to do, the board shakes. The headline says "Your cut is ready" only when the game's own geometry (`Geometry.evaluate`) reports the line crosses the shape.
- **Blind first cut (Levels and Daily):** the status line under the board is empty; the rule is said once in the subtitle and the Target line.
- **Level inside the target:** the detail line reads "Inside the target of X points"; the next level opens ("is now open") and Next level is enabled. A level that is open stays open after a later try outside the target.
- **Level outside the target (not yet open):** the detail line gives the distance outside the target; the status line names the target and offers Retry shape; Next level stays disabled.
- **Locked:** levels above the first unpassed level cannot be reached. Previous level only moves back through unlocked levels.
- **Solved (revealed):** parts shown in `part_a` and `part_b` with the split animation; near-perfect cuts (error ≤ 1 point) also celebrate.

## 7. Motion system
Shared timings from `scripts/motion.gd` (unchanged template).

| Name | Trigger | Duration ms | Easing | Property |
| --- | --- | --- | --- | --- |
| Press | Any button tap | 90 | back, ease-out | `offset_transform_scale` 0.92 → 1 |
| Pop | Move or Turn changes the line | 180 | back, ease-out | board `offset_transform_scale` (1.064, 0.96) → 1 (strength 0.4) |
| Shake | Invalid cut | 260 | sine, ease-in-out | board `offset_transform_position` x ±7 px, damped |
| Intro | Level load / restart / mode switch | 220, 16 ms stagger, capped 420 | back / cubic | control `offset_transform_scale`, `offset_transform_position`, `modulate:a` |
| Slide | Next shape | 280 | cubic, ease-out | board `offset_transform_position` ±48 px, `modulate:a` |
| Split (game-specific) | Cut revealed | 260 | cubic, ease-out | `reveal_gap` 0 → 7 px on the two parts |
| Celebrate | Cut error ≤ 1 point | ≤ 1100 | cubic, ease-out | up to 22 soft pieces, freed afterwards |

**Not used:** `sweep` (there are no completed rows, regions or words to sweep), a board-tap press (a drag would pulse constantly; the line moves at once instead), and camera shake or hit-stop (no impact event; the cut is a reveal).

**Signature moment:** the split. The seam opens from zero to 7 px while the numbers appear; no flash; the solve chime plays unless Sound is off.

## 8. Reduced motion
A visible "Reduce motion" toggle sits in the controls area and persists to `user://settings.json` as `{"reduced_motion": bool}`. When on, every call applies its final state instantly: no press, pop, shake, intro, slide or split animation, and no celebration pieces. The round, cut, score and all controls work identically. No flashing at any setting; the celebration pieces fade rather than flash.

## 9. Haptics, accessibility, icon and screenshots
- **Haptics:** light patterns for tap, place, mistakes and solve, each switchable with Vibration; see § Sound and haptics.
- **Accessibility checklist:**
  - every button has text and a screen-reader name;
  - the board has an accessible name and description;
  - keyboard: arrows plus Enter, the same actions as the buttons;
  - 48 px minimum touch targets; text at least 16 px everywhere;
  - reduced-motion toggle; no timers; no colour-only state.
  - Not yet verified on physical phones with VoiceOver or TalkBack.
- **Icon:** the existing icon (cream field, cobalt blob, coral slash) is kept. The in-game palette shares its cool-to-warm pairing: teal accent beside an ochre shape.
- **Screenshots:** `01` launch state (cut ready), `02` after taps (aim status). Captured at 414×896 @ 3×.

## 10. QA checklist
1. `test_geometry`, `test_state`, `test_scene`, `test_levels` pass with 0 failures. `test_levels` proves every level's best button-reachable cut is within its target, names and shapes are unique, and unlock and save work.
2. `test_motion` passes: reduced motion leaves no tween running and rest scale ONE; normal motion settles to rest within 0.6 s.
3. Headless import and test runs print no `SCRIPT ERROR`, `Parse Error` or `ERROR:` lines.
4. Screenshots at 414×896 show no clipped labels and no overlap; the toggle sits below the fold and scrolls.
5. Invalid cut keeps its text cue and shakes; the status text returns to `ink_muted` after the next valid aim.
6. Toggling "Reduce motion" writes `user://settings.json` and takes effect without restarting.
7. Keyboard arrows and Enter still drive the same actions, and the shake and pop fire on them.
8. Real-device check (not yet done): VoiceOver/TalkBack reading order, large system text, and the split on a phone at 60 fps.

## Sound and haptics

- **Voice:** glass family, CC0 clips from Kenney's sound library (kenney.nl), filtered and levelled by `tools/store_catalog/sfx.py`; exact clips in `assets/sfx/sources.json`. Mid-range only (high-pass 150 Hz, low-pass 6 kHz), soft attack, quiet peaks; the solve is the loudest moment, the tap the quietest.
- **Events** (fired from `scripts/motion.gd`, so they play even with Reduce motion on):

| Event | Sound | Vibration |
|---|---|---|
| tap | light glass tick | 8 ms, light |
| place | small glass ting | 14 ms |
| error | soft low cue, never a buzzer | two 22 ms pulses |
| row / region / word complete | glass ting | two short pulses |
| solved | confirmation with a glass shimmer | three pulses, the last strongest |
| next / previous level | quiet sweep | none |

- **Control:** separate **Sound** and **Vibration** switches sit under Reduce motion and are saved on the device (`user://feedback.json`). Both default on. The game is fully playable muted; on iOS the ring/silent switch is respected.

## Promise

Good Eye gives you one quiet test of judgment: cut a shape as close to half as your eye can, then see the exact split and how far off you were. It is for adults 40+ (primary band to test: 50–64, unverified; the 40–49 and 65+ bands have no evidence yet).

## Core loop

```
read the shape (Levels shows its target: "within X points of an even split")
  -> decide where the cut line should go
  -> act: Move or Turn (one press each), or tap the board to place the line
  -> feedback: the aim line updates; Practice names the larger side
  -> solve: Cut shape -> A % / B %, points off an even split, split animation
  -> pass: a level within target unlocks the next; Daily and Practice save the result
  -> next: Next level / Next shape, or Retry shape to try the same shape again
  -> loop (Hint can make the next press for you after a nudge)
```

## Level plan

Source: `scripts/level_data.gd` (200 levels, generated by `tools/levelgen/good-eye.py --write`; the script without `--write` verifies the plan and prints the report). The ideas are read from each board's data by `scripts/level_plan.gd` (`ideas_in`), mirrored in the generator (`tags_of`), and checked by `tests/test_level_plan.gd`.

The game's rule does not change: cut the shape as near to half as you can. What a board adds is an **idea**, a feature the player has not met before.

**Ideas (18).** Board 1 uses the smallest set: a triangle at target 4.0.

| Idea tag | Plain description |
| --- | --- |
| `corners_3` … `corners_12` | Vertex count: a triangle, then four, five, … twelve corners (one idea per count) |
| `rect` | A rectangle: four right angles |
| `long` | A long, thin shape: widest over narrowest width at least 2.0 |
| `tol_3_5`, `tol_3_0`, `tol_2_5`, `tol_2_0`, `tol_1_75`, `tol_1_5` | Target at or below 3.5, 3.0, 2.5, 2.0, 1.75, 1.5 points. Each is one tighter step. A tighter board keeps the earlier tolerance ideas. |

Not used: holes (the game has no hole cut), concave notches (the outline is convex and the split assumes it), and board sizes (the game has one size).

**Idea schedule.** Each idea is first shown on its board, then used again on the next two boards, then mixed with earlier ideas. A board adds at most one idea. `tol_3_5` is the gentlest new idea (the same triangle, with a target of 3.5 instead of 4.0), so it arrives on board 2. The other ideas were re-timed to keep every gap at most 12 boards and to keep corner and rect ideas off the board before a breather (a breather is a triangle, so it cannot carry a corner idea into its reuse window).

| Board | New idea | Board | New idea |
| --- | --- | --- | --- |
| 1 | `corners_3` (triangle at 4.0) | 104 | `long` (104–106, eight corners) |
| 2 | `tol_3_5` (target 3.5) | 116 | `tol_2_0` (target 2.0) |
| 12 | `corners_4` (four corners) | 128 | `corners_9` |
| 24 | `corners_5` | 140 | `corners_10` |
| 35 | `tol_3_0` (target 3.0) | 152 | `tol_1_75` (target 1.75) |
| 47 | `corners_6` | 164 | `corners_11` |
| 59 | `rect` (59–61, four corners) | 176 | `corners_12` |
| 69 | `corners_7` | 188 | `tol_1_5` (target 1.5, the tightest) |
| 80 | `tol_2_5` (target 2.5) | | |
| 92 | `corners_8` | | |

The gap between new ideas is at most 12 boards (the largest gaps are 12 boards, and there are several). The last new idea falls at board 188, inside the last 12 boards. The ideas come about every 10 to 12 boards: 18 ideas over 200 boards.

**Breathers.** Twenty-two, at boards 9, 18, 27, …, 198 (every ninth board). Each breather is a **triangle at the current target**, so it uses only ideas already seen. Board 9 is the one exception: it is at target 4.0 (one step looser than boards 5–8, which are at 3.5 since `tol_3_5` arrives on board 2), so it scores below the mean of those four boards. `tests/test_breathers.gd` checks one breather in each window 8–10, 17–19, …, 197–199.

- **Difficulty score:** `corners + 2 × (4.0 − target)`, from `difficulty()` in `tools/levelgen/good-eye.py`. A proxy, not a measured difficulty; a breather is set one step looser than the boards around it, so its score is below their mean.
- **Breather rule:** a breather scores below the mean of the four boards before it and below the board after it. Checked for all 22.

| Breather | Target | Score | Mean of 4 before | Board after |
| --- | --- | --- | --- | --- |
| 9 | 4.0 | 3.00 | 4.00 | 4.00 |
| 18 | 3.5 | 4.00 | 5.00 | 5.00 |
| 27 | 3.5 | 4.00 | 5.75 | 6.00 |
| 36 | 3.0 | 5.00 | 6.25 | 7.00 |
| 45 | 3.0 | 5.00 | 7.00 | 7.00 |
| 54 | 3.0 | 5.00 | 8.00 | 8.00 |
| 63 | 3.0 | 5.00 | 6.50 | 8.00 |
| 72 | 3.0 | 5.00 | 8.75 | 9.00 |
| 81 | 2.5 | 6.00 | 9.25 | 10.00 |
| 90 | 2.5 | 6.00 | 10.00 | 10.00 |
| 99 | 2.5 | 6.00 | 11.00 | 11.00 |
| 108 | 2.5 | 6.00 | 11.00 | 11.00 |
| 117 | 2.0 | 7.00 | 11.25 | 12.00 |
| 126 | 2.0 | 7.00 | 12.00 | 12.00 |
| 135 | 2.0 | 7.00 | 13.00 | 13.00 |
| 144 | 2.0 | 7.00 | 14.00 | 14.00 |
| 153 | 1.75 | 7.50 | 14.12 | 14.50 |
| 162 | 1.75 | 7.50 | 14.50 | 14.50 |
| 171 | 1.75 | 7.50 | 15.50 | 15.50 |
| 180 | 1.75 | 7.50 | 16.50 | 16.50 |
| 189 | 1.5 | 8.00 | 16.62 | 17.00 |
| 198 | 1.5 | 8.00 | 17.00 | 17.00 |

Board 1 (score 3.00) ties with breather 9 (score 3.00) as the easiest boards, as `test_breathers.gd` requires (among the three easiest).

**Shape ramp (non-breather boards).** Corners and target rise together with the ideas:

| Boards | Corners | Target | Notes |
| --- | --- | --- | --- |
| 1–11 | 3 | 4.0 on board 1, 3.5 from board 2 | Triangles; `tol_3_5` on board 2; breather 9 at 4.0 |
| 12–23 | 4 | 3.5 | `corners_4` on board 12; breather 18 is a triangle at 3.5 |
| 24–34 | 5 | 3.5 | `corners_5` on board 24 |
| 35–46 | 5 | 3.0 | `tol_3_0` on board 35 |
| 47–58 | 6 | 3.0 | `corners_6` on board 47; rectangles at 59–61 (dip in corners, not a breather) |
| 59–68 | 4 or 6 | 3.0 | Rectangles 59–61 |
| 69–79 | 7 | 3.0 | `corners_7` on board 69 |
| 80–91 | 7 | 2.5 | `tol_2_5` on board 80 |
| 92–103 | 8 | 2.5 | `corners_8` on board 92; long, thin shapes at 104–106 |
| 116–127 | 8 | 2.0 | `tol_2_0` on board 116 |
| 128–139 | 9 | 2.0 | `corners_9` on board 128 |
| 140–151 | 10 | 2.0 | `corners_10` on board 140 |
| 152–175 | 10–11 | 1.75 | `tol_1_75` on board 152, `corners_11` on board 164 |
| 176–187 | 12 | 1.75 | `corners_12` on board 176 |
| 188–200 | 12 | 1.5 | `tol_1_5` on board 188 (tightest target) |

- **Ramp check:** no board scores more than max(1.25 × next, next + 1), where next is the hardest of the following five boards (0 spikes on the shipped plan).
- **Targets never loosen** outside breathers; `tests/test_levels.gd` checks it.
- **Names:** 200 level names, all distinct and at most 24 characters (`test_levels.gd`).
- **Duplicates:** none. Under the eight square symmetries (four quarter turns, each with or without a mirror), every outline gives its own key (`test_level_symmetry.gd`, 200 of 200 distinct).
- **Passability:** every board's best button-reachable cut is within its target by at least 0.05. The worst best-reachable error is 0.23 points; the tightest target is 1.5.
- **Gap to watch:** the difficulty score is a proxy. Real difficulty per board is unmeasured until players reach it.

## Content runway

- **Journey:** 200 boards. Estimate (unmeasured): about 2 minutes per board, including aim, cut and any retry. That is 200 × 2 = 400 minutes, about 6.7 hours.
- **Daily five:** five boards a day, drawn from the same seed rule every day. Not extra journey content.
- **Practice:** an endless seeded supply of new shapes. Practice adds unlimited play. Variety and quality are unmeasured.
- **Checklist target:** 10 hours at 15 minutes a day. The 200 journey boards reach about 6.7 hours at the estimate, which is about 3.3 hours short of the checklist target. Practice and Daily cover the rest; they are not yet verified as enjoyable for many days.

## Content pipeline (L8)

`tools/levelgen/good-eye.py --fresh SEED [--count N] [--out PATH]` makes N new outlines (default 20) from a seed other than the shipped one, using the same shape builder and the same checks as the shipped set: convex outline with the stated corner count, area in range, a reachable cut (the game's 18 angles by 53 offsets) that passes the target with margin, re-measured from that cut, and no outline equal to a shipped one under rotation, reflection and translation. It writes nothing under `games/`; `--out` is only written to a path given on the command line. Its final line is `FRESH good-eye seed=20261201 made=20 verified=20 shipped_duplicates=0 seconds=0.2`, and it exits 0 only when made = verified = N. Fresh outlines are not in the idea schedule and are not shipped without a separate review. Running the generator without `--fresh` writes the same file as before.

## Hints, daily board and badges

- **Hints:** one Hint button. The first press nudges: it names the Move or Turn group to look at, and changes nothing on the board. A second press on the same unchanged line makes that one press (the reveal) through the normal Move or Turn handler; the opposite press reverses it. The per-shape hint count is kept on this device and shown in the solve message as "Solved with N hints" (never scored). Hints are free and unlimited. Logic is in `scripts/hints.gd`; counts and the nudge pairing are in `scripts/hint_log.gd`, keyed by level, round or Practice seed.
- **Daily five:** the existing Daily mode (button "Daily five"). It uses five fixed shapes per UTC day, scores only the first cut of each round, and is blind (no retry). The day counts as solved once all five first attempts are scored; the shared forgiving streak (`scripts/daily.gd`, `Daily.record_solve`) then records it once per day, and a one-day gap does not break it. The daily line above the mode switch shows `Daily.status_text`: "A new board is ready today." until the set is complete, then "Today's board is solved." with the streak when it is two days or more. Playing Daily never unlocks or changes the Levels position.
- **Journey badges:** a passed Levels board calls `Milestones.record(str(level_index), Factory.COUNT)`, so the total is 200. The first pass of a board counts once. A new badge (First Ten at 10, Quarter Hundred at 25, Half Hundred at 50, Full Hundred at 100, Hundred and Fifty at 150, Two Hundred at 200, and Every Board at 200) adds its line to the solve message. The meta line above the board shows the level, the chapter and the badges earned with the next goal, joined by "  •  ", and refreshes on every solve and level change.

## Events

Good Eye sends no game-specific event funnel. Configured native releases send minimal first-party usage statistics to count monthly active installs (a proxy for MAU), using a random install ID. They send no game content, typed text, hardware or advertising IDs. Level and daily event candidates below are not sent; store reports provide those totals.

| Event | Where in code |
| --- | --- |
| First launch | `main.gd` `_ready()` when no save file exists (`local_store.gd` returns the fallback state). |
| Level start | `main.gd` `_load_round()` in Levels mode (also after Next, Previous and Retry). |
| Level solve (pass) | `main.gd` `_cut_shape()` then `_record_solve_rewards()`, when `Model.level_passed` is true. |
| Level quit | No hook. The game saves on each cut and each change (`_persist()` in `_cut_shape`, `_switch_mode`, `_next_shape`, `_previous_level`, `_retry_shape`), so an unfinished round is kept, but leaving the app is not recorded. |
| Hint | `main.gd` `_hint()` through `HintLog.step()`; a reveal adds to the per-shape count in `HintLog.add()`. |
| Daily play | `main.gd` `_switch_mode("daily")` (entry) and `_cut_shape()` with `_record_solve_rewards()` (a complete set calls `Daily.record_solve`). |

## Journey, first-pass feedback and best so far

- **First-pass celebration:** the first pass of each Level celebrates once through `motion.celebrate` (reduced motion skips it), in addition to a near-perfect cut (within 1 point of an even split). Replays do not celebrate a pass. The Next button reads "Next: <level name>" and the status names the unlocked level (`Model.level_name`).
- **Journey strip (Levels only):** the current chapter's 10 numbered cells from `Model.journey_marks`, below the meta line. The cells share one row at 375 pt (each cell takes an equal share of the width, 36 pt high; the cells are not tappable, so they are not held to the 48 px touch target). Each cell is drawn by `scripts/journey_cell.gd`, not a text glyph: current = solid `accent` pill with `accent_ink` number; passed = outlined box with a drawn check badge (`ink` disc, white check); open = outlined box with the number; locked = bare number in `ink_muted`. Each cell's screen-reader name says its state ("Level N, done", "current", "open" or "locked"). Built and restyled in `main.gd` (`_build_view()`, `_refresh_journey()`).
- **Best so far:** after a cut on a Level, the detail line adds "Best so far: X points" from the player's own past cuts. It is not shown before the first cut on that Level.
- **Daily five:** on completion, the status lists "Round N: A / B" entries (the two percentages of each round).
- **Text size:** the only text-size setting is the shared "Larger text" switch in `scripts/display.gd` (x1.25, saved in `user://display.json`). The game has no separate larger-text toggle.
