# Odd Bloom — visual and motion design (v0.2)

> **Telemetry:** Configured native releases send minimal first-party usage statistics (such as app opens, sessions and active days) to count monthly active installs (a proxy for MAU). Collection is on by default with a Settings off switch; builds without telemetry configuration, Web exports and forks send nothing. No user content is sent. See [Game Foundry telemetry policy](../../docs/TELEMETRY.md).

## 1. Positioning and emotional promise

A quiet garden on a late afternoon: one flower in the bed stands out, and noticing it feels
like a small, private pleasure. The game never rushes, never judges, and celebrates a found
flower with a brief petal flourish, then gets out of the way.

- **Three adjectives:** botanical · unhurried · warm.
- **Signature interaction:** tap a flower; the chosen bloom dips and settles, a wrong bloom
  gives a short head-shake while its text cue says "matches the others", and a found bloom
  lifts its tile and releases a few soft petal pieces (skipped under reduced motion).

The palette is taken from the app icon (plum field, cream tiles, gold petals, coral and brick
accents) so that the in-game world and the store icon read as one garden.

## 2. Color tokens

| Token | Hex | Use |
| --- | --- | --- |
| `bg` | `#FBF3E6` | Page background (cream, from icon tiles) |
| `surface` | `#FFFDF8` | Flower tiles and raised panels |
| `surface_alt` | `#F4E6D3` | Secondary buttons, disabled fill, progress band |
| `bed` | `#F3E7D4` | Garden bed: the soft panel behind the flower grid (10 px inset, radius 16) |
| `ink` | `#3A1B2B` | Headings, body text, bloom outlines (deep plum) |
| `ink_muted` | `#6A4D5C` | Explanations, captions, disabled text |
| `accent` | `#8A2F57` | Primary button, eyebrow label, focus ring (plum from icon field) |
| `accent_ink` | `#FFFFFF` | Text on accent |
| `success` | `#2E6B4E` | Found check mark and "found" message (always with text and check) |
| `error` | `#A3332B` | Wrong mark (cross) and error message (always with text and cross) |
| `focus` | `#8A2F57` | 3 px keyboard/gamepad focus ring |
| `petal` | `#EDC46E` | Bloom petals (from icon) — non-semantic drawing color |
| `petal_pale` | `#F7E3B3` | Alternate petal style, sweep glow |
| `center` | `#B4603B` | Bloom centre (brick, from icon) — non-semantic |
| `leaf` | `#5E7D4F` | Stem and leaves (olive) — non-semantic |
| `card_cream` | `#FFF8EE` | Flower card face |
| `disabled` | `#E9DCCB` | Disabled button surface |

**Contrast (WCAG 2.x, computed):**

- `ink` on `surface`: **15.06:1**; `ink` on `bg`: 13.90:1
- `ink_muted` on `surface`: 7.30:1; on `surface_alt`: 6.05:1
- `accent_ink` on `accent`: **8.00:1** (hover `#6E2446` with white: 10.48:1)
- `error` on `surface`: **6.74:1**
- `success` on `surface`: 6.20:1
- `focus` on `bg`: 7.26:1 (non-text ≥ 3:1 satisfied)

State is never color-only: a found bloom shows a check mark and the words "You found it";
a wrong bloom shows a cross and the words "matches the others"; the odd bloom is defined by
structure (petal count, ring, leaves, style, centre mark), never by hue alone.

## 3. Typography scale

System font (no bundled fonts; two-family limit respected).

| Role | Size px | Weight | Use |
| --- | --- | --- | --- |
| Title | 29 | bold | "One flower is different." |
| Heading | 18 | semibold | Pattern name line |
| Body / action | 16 | regular / semibold on buttons | Instructions, status, buttons |
| Caption / progress | 15 | regular | Attempt count, progress line |
| Eyebrow | 12 | semibold, letter-spaced caps | "ODD BLOOM / A GAME OF NOTICING" |
| Cell digit | 14 | semibold | Index on each tile |

## 4. Spacing and layout

- Base unit 6 px; outer margin 18 px sides, 22 px top and bottom; vertical rhythm 12 px.
- Order: eyebrow, title, one rules paragraph, heading, the chapter line (journey only) and the badge goal line, the herbarium line and strip (journey only), the first-board coach row (journey board 1 only), the grid on its garden bed, the compare panel (after a find), the count and status lines, the Hint and Try row, the navigation row (Previous, Next blooms, Today's board), the second quiet row (Practice, Copy this challenge), the daily line, Reduce motion. There is no footer: the rules are said once, in the paragraph under the title.
- Grid gutter 7 px. Tiles fill the content width (the screen less 18 px margins), capped at 120 pt: about 114 pt for 3 columns, 84 pt for 4 and 66 pt for 5 on a 414 pt screen (`_card_side`, after the 10 pt bed inset).
- Corner radius: tiles 13 px, buttons 14 px.
- Minimum touch target **48 px**; buttons 54 px tall; tiles at least 60 px.
- The column scrolls vertically on compact screens; horizontal scroll is disabled.
- Safe reading width: full width minus margins, no text wider than the column.

## 5. Components

- **Flower tile (`BloomCard`):** a herbarium specimen plate: `surface` card with one 1 px `#DDC8C6` hairline border and 13 px radius (a single frame; there is no inner frame). A ground line at 86 % height holds the stem. The flower is thin-line: petals and leaves are washed fills (gold petals in `petal` at 38 %, brick petals in `center` at 22 % for the pointed style, olive leaves in `leaf` at 22 %) with 1 px `ink` or `leaf` outlines; the centre is a `center` wash with a hairline edge. Petal count, inner ring, leaf count, petal shape (round or pointed with a midrib) and centre mark carry the difference.
  Normal: as above. Hover: no change (touch-first). Pressed: uses the press motion. Focus:
  3 px `focus` ring, transparent fill. Disabled (tried or solved): fill stays `surface`, the
  tile is not tappable; a wrong tile keeps its cross.
- **Garden bed:** the tiles sit on a `bed` panel (`BED_PAD` 10 px inside, radius 16), so the grid reads as one planting rather than six loose cards. The bed has no border.
- **Primary group:** the flower grid is the primary group before a find. "Next blooms" is the one
  filled button, and only once it is enabled (after a find): `accent` fill, `accent_ink` text,
  14 px radius, soft shadow (`shadow_size` 4, `shadow_color` 20 % plum). Normal `accent`, hover
  `#6E2446`, pressed `#6E2446` with no shadow, focus 3 px `focus` ring.
- **Secondary (outline) buttons (Hint, Try this pattern again):** `surface` fill, 1 px `ink`
  outline, `ink` text, 14 px radius; hover `#F4E6D3`, pressed `#EBD6BE`; disabled `bg` fill with a
  1 px `ink_muted` outline and `ink_muted` text. The two sit side by side (equal halves) and wrap at Larger text.
- **Quiet link rows (centred, shrink to their labels):** the one navigation row is Previous, Next blooms (before a find), Today's board. Practice and Copy this challenge do not fit that row at 16 px on a 414 pt screen, so they form a second quiet extras row beneath it. Hover and focus use ink; nothing in the rows is filled or bordered. The Hint and Try row above them is the only outline group.
- **Undo:** not in this game. A tapped flower locks, so there is nothing to step back to; Restart ("Try this pattern again") is the only reset and it is last in the outline row.
- **Quiet buttons (Previous, Next blooms before a find, Today's board, Practice, Copy this challenge):**
  no fill, no border, `ink_muted` text (6.8:1 on `bg`), ink on hover and press, 54 px tall, focus ring.
- **Reduce motion control:** a `CheckButton` labelled "Reduce motion", 54 px tall, `ink` text,
  placed with the other controls.
- **Panels:** the progress band and status line sit on `bg` with no border; the status line
  is `ink_muted` at 16 px, and result text is `success` or `error` plus a glyph.
- **Status banner:** single line under the progress count; text carries the meaning.

## 6. States

- **Idle:** tiles `surface`, border `#DDC8C6`, index digit `ink`.
- **Selected (pressed):** tile dips to 92 % scale and returns (press).
- **Related / peer:** not used (no peer highlighting; it would reveal the answer).
- **Conflict (wrong pick):** tile gets a cross in `error`, index digit turns `error`, the
  tile stays disabled, and the status says "Flower n matches the others. Look again."
- **Completed group:** not applicable (no row or region rule).
- **Solved:** the odd tile gets a `success` ring and check mark; the other tiles sweep once
  with `petal_pale`; status says "Found. Choose Next blooms, or replay this pattern." followed by
  the difference in words (`scripts/describe.gd`), e.g. "Flower 4 has two rings; the others have
  one ring." A compare panel (`scripts/compare_panel.gd`) under the grid shows the odd flower at
  96 px beside one of the others, captioned "The odd one" / "The others". It fades in over 0.22 s
  (`modulate` only, instant under Reduce motion) and hides on Next, Previous and Retry. Before a find,
  with no message to show, the status line is empty: the progress line above it carries the count.

## 7. Motion system

Shared timings from `scripts/motion.gd` (the template is not changed).

| Name | Trigger | Duration ms | Easing | Property |
| --- | --- | --- | --- | --- |
| press | tap any tile | 90 | back out | `offset_transform_scale` 0.92 → 1 |
| pop | correct tile placed | 180 | back out | `offset_transform_scale` overshoot → 1 |
| shake | wrong tile | 260 | sine in-out | `offset_transform_position` x, ±7 px damped |
| sweep | solved, all tiles | 35 stagger / 260 | sine out / back out | `offset_transform_scale` 1.08 → 1, `self_modulate` to `petal_pale` → white |
| intro | new pattern or replay | 16 stagger / 220 | back out, cubic | scale 0.86 → 1, y +10 → 0, alpha 0 → 1 |
| slide | next / previous pattern | 280 | cubic out | board `offset_transform_position` ±48 px, alpha 0 → 1 |
| celebrate | solved | ≤ 1100 | cubic out | up to 22 soft petal pieces from the grid centre, freed after |

**Signature moment:** the found flower lifts (pop) and the grid's petals drift out in a single
soft burst (`celebrate`, palette `[accent, success, surface]`), while the other tiles sweep
once in reading order. Total under 1.1 s; no flashing, no looping.

The motion layer is visual only: `Progress.choose()` updates state before any animation
starts, and input is never blocked by a tween.

## 8. Reduced motion

- A visible **"Reduce motion"** switch in the controls area, saved to `user://settings.json`
  as `{"reduced_motion": bool}` and applied on load.
- With it on, every call in `motion.gd` applies its final state at once: no tweens, no
  shake, no intro, no slide, and **no celebrate pieces** (the solved state still shows the
  check mark and text).
- No flashing at any setting; all motion stays below 3 Hz.

## 9. Haptics and accessibility

- **Haptics:** light patterns for tap, place, mistakes and solve, each switchable with Vibration; see § Sound and haptics.
- **Sound:** none shipped.
- **Accessibility checklist:**
  - every tile is a `Button` ≥ 60 px with an `accessibility_name` ("Flower card n of N") and an
    `accessibility_description` that reads its structure in words, e.g. "6 round petals, two
    rings, 1 leaf, a dot centre" (`Describe.card_words`), so a screen-reader player can compare
    flowers by listening (untested on a physical device);
  - focus ring visible on every control; keyboard and gamepad can reach all controls;
  - no timer, no fast gestures, no color-only signals;
  - text remains readable at 414 × 896 with the system text size; the column scrolls;
  - a visible reduce-motion switch (default off, respecting the player's choice).
- **Physical VoiceOver/TalkBack, real-device contrast and adult 40+ testing are still
  required and have not been performed.**

## 10. Icon and screenshot guidance

- **Icon:** keep the plum field, cream tiles, gold petals and one coral-free, structurally
  different bloom. Do not add text to the icon.
- **Screenshots:** (1) first six-tile screen with the title; (2) a marked wrong tile with the
  cross and text; (3) the found tile with the check and status text; (4) the 16-tile screen.
  Capture with `tools/store_catalog/capture.gd` at store sizes; motion is settled before the
  shot is taken.

## 11. QA checklist

1. Each round has exactly one structural outlier (`tests/test_patterns.gd`).
2. Progress saves, resumes and rejects tampered data (`tests/test_progress.gd`).
3. Tap a wrong tile: cross, text cue and shake; tap again is blocked.
4. Found tile: check, text, celebrate, and the sweep; Next unlocks only after finding.
5. Reduce motion on: no tweens or celebrate pieces; the state still updates (`tests/test_motion.gd`).
6. Reduce motion persists across launch via `user://settings.json`.
7. Focus ring visible when tabbing or using a gamepad; no control is smaller than 48 px.
8. Layout checked at 414 × 896 (portrait); the column scrolls and no text is clipped.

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

Odd Bloom gives you a calm, untimed test of noticing: one flower in a bed differs from the rest, and you find it. It is for adults 40+ (primary band to test: 50–64, unverified; the 40–49 and 65+ bands have no evidence yet).

## Core loop

```
read the board (the heading names the pattern; flowers are numbered 1 to n)
  -> decide which flower differs in petals, rings, leaves, petal shape or centre mark
  -> act: tap one flower (a tapped flower locks), or press Hint
  -> feedback: a wrong flower gets a cross and "matches the others"; the count of taps updates
  -> solve: the odd flower gets a check and "You found it in N taps!", the others sweep once
  -> next: Next blooms (unlocks by solving), Previous, or Try this pattern again
  -> loop; Today's board runs the same loop as a side trip and returns to the journey
```

## Level plan

Source: `scripts/pattern_factory.gd` (200 boards, data in `LEVELS`, written by `tools/levelgen/odd-bloom.py --write`). The generator checks every board with an exhaustive solver, the no-duplicate rule, the idea schedule and the breather windows before it writes anything. `tests/test_level_plan.gd` and `tests/test_breathers.gd` check the same rules on the game data.

Each board has one odd flower that differs from the others in exactly one feature: petal count, rings, leaves, petal shape or centre mark. The other flowers are identical, except that they may carry features away from the default (surround). Board sizes: 6, 9, 12, 16, 20 and 25 flowers, in 3, 3, 4, 4, 5 and 5 columns (tiles about 114, 114, 84, 84, 66 pt on a 414 pt screen, sized by `_card_side`; the five-column grid fits inside a 375 pt screen).

- **Ideas (20).** An idea is a tag read from the board data by `scripts/level_plan.gd` `ideas_in()`: the odd feature (`odd:`), a board size above 6 (`size:`), a one-step petal or leaf difference (`near:`), 1 to 4 features away from the default among the other flowers (`surround:`), and a flower with 3 or 8 petals or with 0 or 3 leaves (`value:`). Names are in `IDEA_NAMES`.
- **One at a time, spread out.** Board 1 uses one idea: the odd flower differs in rings, a 6-flower board with the default motif. Board 2 adds the first distractor twist (`surround:1`). That is the one place two ideas arrive close together: a single feature alone yields only two distinct boards at 6 flowers, so the first ten boards cannot all be different without a second idea. Every later board adds at most one new idea. Introductions then arrive every 9 to 12 boards, the last at board 188 (N − 12).
- **Leaves arrive after a petal board.** Every leaf pair is one step apart or uses 0 or 3, so the leaves feature needs an earlier leaf value. The 3-leaf value appears first on a petal board (board 33), and the odd leaf count (3 vs 1) follows on board 43.
- **Introduce, test, combine.** After each introduction the next two boards use the new idea (a size idea keeps its size on at least one of them), then it mixes with earlier ideas.

Idea schedule (board: idea introduced):

| Board | Idea | Board | Idea |
| --- | --- | --- | --- |
| 1 | odd: rings | 105 | odd: centre mark |
| 2 | surround: 1 (one distractor feature) | 116 | size: 16 |
| 12 | odd: petal count | 127 | near: leaves (one leaf apart) |
| 23 | size: 9 | 136 | surround: 3 |
| 33 | value: 3 leaves | 147 | value: 3 petals |
| 43 | odd: leaf count | 157 | size: 20 (five columns) |
| 55 | near: petals (one petal apart) | 167 | value: no leaves |
| 64 | surround: 2 | 178 | surround: 4 |
| 74 | odd: petal shape | 188 | size: 25 (five columns) |
| 85 | size: 12 | | |
| 95 | value: 8 petals | | |

Largest gap between introductions: 12 (boards 43 to 55). Last introduction: board 188.

- **Sizes rise in bands.** 6 flowers to board 22, 9 from board 23, 12 from 85, 16 from 116, 20 from 157 and 25 from 188. Inside a band, every fourth board uses the previous size, so the sizes mix. Counts: 38 boards of 6, 53 of 9, 34 of 12, 38 of 16, 27 of 20, 10 of 25.
- **Breathers.** Boards 9, 18, 27, …, 198 (one window of three boards around each ninth board) are easier than the mean of up to four earlier boards of their size and than the next board of the same size. Board 1 is among the 3 easiest. The windows around 45 hold boards 44 and 46 (no breather on board 45). Introductions never fall on a breather board.
  - **Score** (higher is harder): `count × 1000 + subtle × 10 + variety`. `subtle = 100 − gap × 100 ÷ span`, where `gap` is the odd flower's change and `span` is the range the field can draw (petals 5, leaves 3, rings, petal shape and centre mark 1). So a one-step petal count (80) is harder than a ring (0). `variety` counts fields where the typical flowers differ from the default motif.
  - **Caveat:** the score is a proxy. Scores are 6000 to 6803 at 6 flowers, 9000 to 9803 at 9, and so on up to 25000 to 25803. No solver-effort or player measure exists yet.
- **Likely hardest reads** (by the proxy): a one-step petal count on 20 or 25 flowers. Difficulty per board is a proxy (flower count and gap), not a measurement.
- **Names:** 200 titles built from 20 adjectives and 10 nouns, all distinct and 16 characters at most (`test_levels.gd`).
- **Duplicates:** none. A round's key is its multiset of flower patterns plus the odd flower's pattern (`test_level_symmetry.gd`, 200 of 200 distinct). The generator also rejects duplicates before writing.

## First board coach

Journey board 1 only, for players who have not unlocked board 3. A row above the grid shows
three tips that advance on real actions (`scripts/coach.gd`): "Tip 1 of 3" on open, "Tip 2 of 3"
after any tap, "Tip 3 of 3" after the find, gone after Next blooms. "Got it" (44 pt) hides it for
good. The step is saved in `user://odd_bloom_coach.json`; a missing or invalid file starts at tip 1.
Today's board and Practice never show or advance it.

## Herbarium

Under the badge line: "Herbarium: k of 20 pages pressed." and a drawn strip of 20 pages, two rows
of ten (`scripts/herbarium_strip.gd`, 292 × 52 px, not interactive). A page is pressed when all
ten journey boards of its chapter are solved (read-only from the badges file,
`scripts/herbarium.gd`). A pressed page is a small bloom in the chapter's own motif (petal count
and shape from its first board); an empty page is a dotted ring, so the two differ by shape, not
colour. Finishing a chapter adds "A page is pressed in your herbarium." to the solve message.
Hidden on Today's board and in Practice.

## Practice (endless)

- **Button:** "Practice" (54 pt tall, quiet, in the second row beside "Copy this challenge"). It opens endless rounds built at runtime by `scripts/practice.gd` from the same rules: a random size from the six sizes, a random one of the five features as the odd flower, and the other flowers at the default or a random value for each feature. Round *n* is fixed by its seed, so the same round is the same board on every device.
- **Never twice in a row:** a round whose board equals the previous round's is regenerated with the next salt.
- **Progress:** practice has its own round and attempts. It never changes the journey position, the unlocks, the badges or the streak. "Back to my boards" returns to the journey as it was.
- **Hints:** the same two-press Hint, keyed `practice-<seed>`, so each practice round counts its own reveals.
- **Next:** available once the odd flower is found. Previous is off in practice.
- **Runway:** unlimited (endless). Not measured; not counted in the journey estimate.
- **Tests:** `tests/test_practice.gd` checks 500 seeds (one odd flower each, all five features and all six sizes), the no-repeat rule, the stable seed, the hint key, the journey left untouched, the 44 pt button and the return to the journey.

## Content runway

- Journey: 200 boards. Estimate (unmeasured): about 1 minute per board, including the look, the tap and any hint, so about 200 minutes (3.3 hours) in total.
- Practice: endless (see above), not measured.
- Today's board: one of the same 200 boards, chosen by date (`scripts/daily.gd`, stride 37, so the 200 boards come round in 200 days). It adds no new content.
- Checklist target: 10 hours at 15 minutes a day. The journey (3.3 hours at the estimate) falls short of that. Practice adds unlimited play that is not yet measured. Estimates are not measured on players.

## Content pipeline (L8)

`python3 tools/levelgen/odd-bloom.py --fresh 20261201 --count 20 --out <path outside games/>` makes 20 new boards from another seed with the same builder and the same `verify()` check (unique answer, drawn values only). It rejects any board equal to a shipped board and never writes into `games/`. Result on the current generator: `FRESH odd-bloom seed=20261201 made=20 verified=20 shipped_duplicates=0 seconds=0.3`. Fresh boards are not part of the shipped journey and the shipped plan is unchanged (`--write` output is byte-identical). The schedule's idea-by-idea and breather checks are plan-level and are not re-run for fresh boards; they draw only on the existing pools and add no new content.

## Hints, daily board and badges

- **Hints:** one Hint button. The feature word reads "number of rings" (never "rings in the center"), so the sentences stay grammatical ("a different number of rings"). The first press on a board is a nudge, and changes nothing on the board. If a wrong flower is marked, it is pointed out first (once per board). Otherwise the nudge names the feature that differs and the half of the board that holds the odd flower. A second press on the unchanged board reveals the odd flower through the normal tap handler (`_choose`). Hints are free and unlimited; each reveal is counted per board key on this device and noted in the solve message ("Solved with 1 hint."). Logic: `scripts/hints.gd`; counts and nudge pairing: `scripts/hint_log.gd`.
- **Today's board:** the quiet button "Today's board" (54 pt tall, in the navigation row after Next blooms) plays the board `Daily.index_for(Daily.today(), 200)` in a separate session. Entering it starts a fresh session copy and never changes the journey state, the saved round or the unlocks. While it is on screen the same button reads "Back to my boards" and returns to the journey level; Previous and Next are off. Its hints use the key `Daily.level_key(Daily.today())`. A solve calls `Daily.record_solve(Daily.today())`, refreshes the label and plays the normal solve celebration. The label under the button shows `Daily.status_text`: "A new board is ready today." until it is solved, then "Today's board is solved." (with the streak once it is 2 days or more). Today's board does not count as a journey board.
- **Journey badges:** a journey board solved calls `Milestones.record(str(round), 200)`. The first solve of each board counts once. A new badge (First Ten at 10, Quarter Hundred at 25, Half Hundred at 50, Full Hundred at 100, Hundred and Fifty at 150, Two Hundred and Every Board at 200) is appended to the solve message. The line under the pattern heading shows the badges earned and the next goal, joined by "  •  ", and refreshes on every solve and board change.

## Events

Odd Bloom sends no game-specific event funnel. Configured native releases send minimal first-party usage statistics to count monthly active installs (a proxy for MAU), using a random install ID. They send no game content, typed text, hardware or advertising IDs. Level and daily event candidates below are not sent; store reports provide those totals.

| Event | Where in code |
| --- | --- |
| First launch | `main.gd` `_ready()` when no save file exists (`progress.gd` `load_saved()` returns `fresh()`). |
| Level start | `main.gd` `_load_round()`, for the journey and for today's board (also after Next, Previous and Retry). |
| Level solve | `main.gd` `_choose()` when the answer is accepted, then `_record_solve()`: `Milestones.record` for a journey board, `Daily.record_solve` for today's board. |
| Level quit | No hook. The game saves on each accepted tap, Next, Previous and Retry (`_save()`), so an unfinished board is kept, but leaving the app is not recorded. |
| Hint | `main.gd` `_hint()` through `HintLog.step()`; a reveal adds to the per-board count in `HintLog.add()`. |
| Daily play | `main.gd` `_toggle_daily()` (entry and exit) and `_record_solve()` on a daily solve. |
| Practice play | `main.gd` `_toggle_practice()` (entry and exit). A practice solve records nothing: no milestone, no streak, no journey change. |
