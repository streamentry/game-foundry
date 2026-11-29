# Good Eye — DESIGN.md (upgrade pass)

## 1. Positioning and emotional promise
Good Eye asks one question: how close to half can you cut this shape by eye? The promise is a quiet, exact moment: you commit a line, the shape splits cleanly, and the numbers say how good your eye is. It is a judgment game for adults, not a brain-training claim and not a "senior" product.

**Adjectives:** warm, precise, quietly playful.
**Signature interaction:** the cut. The moment you press Cut, the two revealed parts slide apart from one seam to a 7 px gap over 260 ms. It is the only large visual change in the game.

## 2. Color tokens
Palette is drawn from the icon: cream field, cobalt-to-deep-teal family, one warm coral-ochre counterpoint. In-game teal (`accent`) sits in the same family as the icon's cobalt, and the ochre `shape` mirrors the icon's warm accent.

| Token | Hex | Use |
| --- | --- | --- |
| `bg` | `#F8F6EF` | Screen background (paper) |
| `surface` | `#EFECE4` | Board play surface |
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

**Contrast (WCAG 2.x, computed):**
- `ink` on `bg` 10.87:1; `ink` on `surface` 9.95:1; `ink` on `surface_alt` 9.19:1.
- `accent_ink` on `accent` 5.27:1; `accent_ink` on `accent_hover` 7.57:1.
- `error` on `surface` 5.53:1; `error` on `bg` 6.04:1.
- `ink_muted` on `bg` 5.61:1 (supporting text).
- `focus` (`ink`) on `bg` 10.87:1, above the 3:1 non-text minimum.
- `disabled` text (`ink_muted` on `disabled`) 4.57:1. Disabled controls are exempt from contrast rules; the state is also shown by the label and the greyed fill.

**State is never color-only:** correctness always appears as numbers (A %, B %, points from perfect, eye score). Invalid aim is a text sentence and a shake. The error colour only reinforces the sentence. The two revealed parts are told apart by the letters **A** and **B** drawn on each part (24 px, `ink`, 4.4:1 on `part_a`), not only by `part_a` and `part_b`. The cut guide is a dark line with end dots, so it differs from the outline by shape as well as colour. Checked in the QA pass: every state (idle, aimed, invalid, passed, not passed, locked, revealed) has a words or numbers signal.

## 3. Typography scale
System font fallback, no custom font files. Sizes in px.

| Role | Size | Weight | Used for |
| --- | --- | --- | --- |
| Eyebrow | 16 | regular | "GOOD EYE / A SMALL TEST OF JUDGMENT" |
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

## 5. Components
- **Board:** paper surface, outline 2.5 px `ink`, cut guide 3 px `ink` with end-caps 6 px radius.
- **Given / clue cell:** not applicable (no grid).
- **Controls row:** four equal 54 px buttons (Move −, Turn −, Turn +, Move +).
- **Primary button (Cut shape):** fill `accent`, label `accent_ink`, radius 14, shadow 3 px at 18% `ink`, offset y 2.
  - normal: `accent` · hover: `accent_hover` · pressed: `accent_hover`, no shadow · focus: 3 px `focus` ring · disabled: `disabled` fill with `ink_muted` label.
- **Secondary button:** fill `surface_alt`, label `ink`, same radius and shadow.
  - hover: `surface_alt_hover` · pressed: same, no shadow · focus: ring · disabled: `disabled`.
  - Levels shows Previous level, Retry shape and Share challenge is hidden; Practice and Daily show Retry shape and Share challenge.
- **Primary action in Levels:** Cut shape, then Next level (enabled only after a passing result).
- **Mode toggle:** three equal buttons (Levels, Practice, Daily five); the active mode uses the primary style.
- **Reduce motion toggle:** CheckButton, 48 px high, 16 px label, `ink`.
- **Status banner:** 16 px `ink_muted` line under the board; `error` colour when the aim is invalid or a level is not yet passed.

## 6. States
- **Idle:** shape uncut, guide line in `ink`. In Levels the target appears under the board ("within X points of an even split") and the first cut is blind, as in Daily five.
- **Selected / aimed:** guide line moves. Practice describes the imbalance ("A side is larger…"); Levels and Daily stay silent about direction.
- **Related / peer highlight:** none (single shape, no peers).
- **Conflict (invalid aim):** the line does not cross the shape; status line turns `error`, the text says what to do, the board shakes.
- **Level passed:** the result line shows the score and "Target X: passed"; the next level unlocks and Next level is enabled. A passed level stays passed on a later, worse try.
- **Level not yet passed:** the status line says the target and offers Retry shape; Next level stays disabled.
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

- **Voice:** glass bell in F major, original sounds synthesized by `tools/store_catalog/sfx.py` (no samples). Mid-range only (about 250 Hz to 4.5 kHz), soft attack, quiet peaks; the solve is the loudest moment, the tap the quietest.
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

Good Eye gives you one quiet test of judgment: cut a shape as close to half as your eye can, then see the exact split and how far off you were. It is for adults 40+ (primary band to test: 50–64, unverified; the 40–49 and 65+ bands have no evidence yet).

## Core loop

```
read the shape (Levels shows its target: "within X points of an even split")
  -> decide where the cut line should go
  -> act: Move or Turn (one press each), or tap the board to place the line
  -> feedback: the aim line updates; Practice names the larger side
  -> solve: Cut shape -> A % / B %, points from perfect, eye score, split animation
  -> pass: a level within target unlocks the next; Daily and Practice save the result
  -> next: Next level / Next shape, or Retry shape to try the same shape again
  -> loop (Hint can make the next press for you after a nudge)
```

## Level plan

Source: `scripts/level_data.gd` (60 levels, generated; counts below come from the data).

There is one rule: cut the shape as near to half as you can. The order does not add a new rule. The two levers are the number of corners and the target (the allowed error in points, which only tightens). They rise together from level 1, so there is no separate introduce, test and combine stage for each.

| Boards | Corners | Target (points) | Notes |
| --- | --- | --- | --- |
| 1–6 | 4 | 4.0 → 3.7 | Board 1 (First Glance) is the easiest, score 4.00 |
| 7–8 | 5 | 3.7 | |
| 9 | 4 | 4.0 | Breather |
| 10–13 | 5 | 3.6 → 3.4 | |
| 14–17 | 6 | 3.4 → 3.3 | |
| 18 | 5 | 3.6 | Breather |
| 19 | 6 | 3.2 | |
| 20–26 | 7 | 3.2 → 2.9 | |
| 27 | 6 | 3.2 | Breather |
| 28–33 | 8 | 2.8 → 2.6 | |
| 34–35 | 9 | 2.6 → 2.5 | |
| 36 | 8 | 2.9 | Breather |
| 37–39 | 9 | 2.4 → 2.3 | |
| 40–44 | 10 | 2.3 → 2.1 | |
| 45 | 9 | 2.5 | Breather |
| 46 | 10 | 2.1 | |
| 47–53 | 11 | 2.0 → 1.8 | |
| 54 | 10 | 2.1 | Breather |
| 55–60 | 12 | 1.7 → 1.5 | Tightest target is 1.5 |

- **Difficulty score:** `corners + 2 × (4.0 − target)`, from `difficulty()` in `tools/levelgen/good-eye.py`. Corners are the outline's vertex count; each point the target is tighter than 4.0 adds 2. A proxy, not a measured difficulty.
- **Breathers:** six, at boards 9, 18, 27, 36, 45 and 54 (checked by `tests/test_breathers.gd`). `breather_order()` ranks the levels by score, cuts them into groups of nine, plays each group's other eight in ascending order and ends it with its easiest board. Board 1 stays the easiest. Each breather scores below the mean of the four boards before it and below the board after it (score, mean of the four before, next board): 9 Warm Stone 4.00, 5.05, 5.80; 18 River Pebble 5.80, 7.30, 7.60; 27 Fern Frond 7.60, 9.10, 10.40; 36 Trail Map 10.20, 11.35, 12.20; 45 Oak Shield 12.00, 13.60, 13.80; 54 Salt Flat 13.80, 15.35, 16.60.
- **Targets at breathers:** a breather may have a looser target than the board before it. `tests/test_levels.gd` checks that no other board loosens its target.
- **Names:** 60 level names, all distinct (checked by `test_levels.gd`), 13 characters at most.
- **Duplicates:** none. Under the eight square symmetries (four quarter turns, each with or without a mirror), every outline gives its own key (`test_level_symmetry.gd`, 60 of 60 distinct). Good Eye has no symbols to relabel.
- **Gap to watch:** the corner count is a proxy for difficulty, not a measured one. Real difficulty per level is unmeasured until players reach it.

## Content runway

- Journey: 60 boards. Estimate (unmeasured): about 2 minutes per board, including aim, cut and any retry, so about 2 hours.
- Daily five: five boards a day, drawn from the same seed rule every day. Not extra journey content.
- Practice: an endless seeded supply of new shapes. Variety and quality are unmeasured.
- Checklist target: 10 hours at 15 minutes a day. The 60 journey boards fall short (about 2 hours at the estimate, or roughly 1 hour at 1 minute a board), so the game depends on Practice and Daily for the rest. Those are not yet verified as enjoyable for many days.

## Hints, daily board and badges

- **Hints:** one Hint button. The first press nudges: it names the Move or Turn group to look at, and changes nothing on the board. A second press on the same unchanged line makes that one press (the reveal) through the normal Move or Turn handler; the opposite press reverses it. The per-shape hint count is kept on this device and shown in the solve message as "Solved with N hints" (never scored). Hints are free and unlimited. Logic is in `scripts/hints.gd`; counts and the nudge pairing are in `scripts/hint_log.gd`, keyed by level, round or Practice seed.
- **Daily five:** the existing Daily mode (button "Daily five"). It uses five fixed shapes per UTC day, scores only the first cut of each round, and is blind (no retry). The day counts as solved once all five first attempts are scored; the shared forgiving streak (`scripts/daily.gd`, `Daily.record_solve`) then records it once per day, and a one-day gap does not break it. The label under the mode buttons shows `Daily.status_text`: "A new board is ready today." until the set is complete, then "Today's board is solved." with the streak when it is two days or more. Playing Daily never unlocks or changes the Levels position.
- **Journey badges:** a passed Levels board calls `Milestones.record(str(level_index), 60)`. The first pass of a board counts once. A new badge (First Ten at 10, Quarter Hundred at 25, Half Hundred at 50, Every Board at 60) adds its line to the solve message. The label under the level heading shows the badges earned and the next goal, joined by "  •  ", and refreshes on every solve and level change.

## Events

Good Eye collects no analytics: no network calls, no identifiers, no tracking. Launch, level and daily counts come from App Store Connect and Play Console reports, not from in-game events. The points where each event happens in code are:

| Event | Where in code |
| --- | --- |
| First launch | `main.gd` `_ready()` when no save file exists (`local_store.gd` returns the fallback state). |
| Level start | `main.gd` `_load_round()` in Levels mode (also after Next, Previous and Retry). |
| Level solve (pass) | `main.gd` `_cut_shape()` then `_record_solve_rewards()`, when `Model.level_passed` is true. |
| Level quit | No hook. The game saves on each cut and each change (`_persist()` in `_cut_shape`, `_switch_mode`, `_next_shape`, `_previous_level`, `_retry_shape`), so an unfinished round is kept, but leaving the app is not recorded. |
| Hint | `main.gd` `_hint()` through `HintLog.step()`; a reveal adds to the per-shape count in `HintLog.add()`. |
| Daily play | `main.gd` `_switch_mode("daily")` (entry) and `_cut_shape()` with `_record_solve_rewards()` (a complete set calls `Daily.record_solve`). |
