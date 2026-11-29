# Vowel Garden — design system v1.0 (Godot 4.7.2)

## 1. Positioning and emotional promise

A quiet garden of word tiles. Consonant tiles are planted in place; the player brings the vowels up
from the soil and watches each one bloom into gold. The promise: a calm, verbal puzzle that
respects competent adults, with no timer, no penalty and no health or cognition claim.

**Three adjectives:** verdant · tactile · warm.

**Signature interaction:** a tapped vowel slot lifts, the A/E/I/O/U keypad takes the letter, and the
tile blooms gold with a pop. A completed word sweeps its tiles left to right.

## 2. Color tokens

Derived from the icon: forest green ground, cream letter tiles, warm gold vowel tiles.

| Token | Hex | Use |
| --- | --- | --- |
| `bg` | `#2A6446` | Page ground (matches the icon's mid green) |
| `surface` | `#FBF3DF` | Cream consonant tiles, status banner, body text on `bg` |
| `surface_alt` | `#1E4D35` | Empty vowel slots, secondary buttons |
| `ink` | `#1A4329` | Letters on cream and gold tiles, banner text |
| `ink_muted` | `#CBE2CC` | Eyebrow and secondary captions on `bg` |
| `accent` | `#E9B449` | Gold vowel tiles, primary button, selected ring |
| `accent_ink` | `#1A4329` | Letters on gold |
| `success` | `#2F7A4E` | Completed banner text and rule |
| `error` | `#9B2F22` | Error text on the cream banner (never on green) |
| `focus` | `#FFE08A` | Keyboard focus ring on `bg` |

**Contrast (WCAG 2.x):** `ink` on `surface` **10.1:1** · `accent_ink` on `accent` **5.9:1** ·
`error` on `surface` **6.7:1** · `success` on `surface` **4.7:1** · `surface` on `bg` **6.3:1** ·
`surface` on `surface_alt` **8.8:1** · `ink_muted` on `bg` **5.1:1** · `focus` on `bg` **5.4:1**.

**State is never color-only.** A filled vowel changes letter and tile color together; an empty slot
shows "_"; a selected slot has a 6 px ink border (against 3 px gold or 1 px edges) and "selected" in its
accessible name; a completed word is a banner line of text, not only a glow.

## 3. Typography scale (Godot fallback face)

| Role | Size px | Weight | Note |
| --- | --- | --- | --- |
| Eyebrow | 12 | regular, caps | `ink_muted` |
| Title | 27 | bold | `surface` |
| Heading (puzzle name) | 16 | bold | `surface` |
| Body / instructions | 15 | regular | `surface` |
| Status and preview | 16 | regular | banner text is `ink` |
| Caption (disclaimers) | 13 | regular | `ink_muted` |
| **Tile letter (vowel and consonant)** | **30** | bold | min tile 50×60 |
| Keypad letter | 24 | bold | min height 56 |
| Button label | 18 | bold | |

## 4. Spacing and layout

- Base unit 4 px. Side margin 16 px; section gap 12 px; tile gutter 3 px horizontal, 4 px vertical.
- Levels 1–60: 4–16 vowel slots; the longest word is 8 letters, which keeps every word on one row at the 40 px minimum tile.
- Vowel grid: 7 columns, tiles 50×60 px (7 × 50 + 6 × 3 = 368 px, fits 414 px minus margins).
- Keypad: 5 columns, 7 px gaps. Buttons min 56 px high. Min touch target **48 px**.
- Content scrolls on short screens; no horizontal scroll at 320–430 px width.

## 5. Components

- **Consonant tile (given):** cream `surface`, `ink` 30 px letter, 11 px corner radius, 2 px shadow
  (`shadow_size` 3, `shadow_color` black at 25 %). Disabled keeps the cream colour; never focusable.
- **Vowel slot, empty:** cream `surface` tile with a 3 px solid gold `accent` outline and a small
  `ink` "_" (24 px). Tappable. Hover lightens 6 %; pressed darkens 8 %.
- **Vowel slot, filled:** solid `accent` gold tile, `ink` 30 px letter, 11 px radius, shadow.
- **Selected slot:** a 6 px `ink` border on whichever tile it is.
- **Word layout:** each word is its own row (never split); words flow in an `HFlowContainer` with a
  16 px word gap and 10 px row gap; spaces are gaps, not tiles. Tile size is the largest that lets
  the longest word fit the 382 px column, clamped to 40–50 px wide (height 1.2 × width).
- **Space:** no tile.
- **Keypad (A E I O U):** primary buttons, gold `accent` fill, `accent_ink` 24 px letters, 16 px
  radius. Hover/pressed/focus/disabled as above.
- **Primary button (Next):** gold fill. **Secondary buttons (Undo, Erase, Restart, Previous, Copy
  challenge):** `surface_alt` fill with `surface` text, 12 px radius, 1 px `#4F8A66` border.
- **Reduce motion toggle:** `CheckButton`, `surface` text, 48 px high row, in the controls area.
- **Status banner:** `surface` panel, 12 px radius, `ink` text 16 px; a completed phrase switches the
  rule to `success`.

## 6. States

- **Idle:** all empty slots at `surface_alt`.
- **Selected:** 6 px `ink` border (section 5), tile lifts with a 90 ms press dip.
- **Related / peer:** not used (one phrase is on screen at a time).
- **Conflict:** a rule-violating entry does not change state; the selected tile shakes 260 ms and the
  banner keeps its text cue.
- **Word complete:** every tile of that word sweeps left to right, gold glow.
- **Solved:** all tiles sweep, a short celebration of soft tiles plays, and the banner reads
  "The phrase is complete. Well done!"

## 7. Motion system

| Name | Trigger | Duration ms | Easing | Property |
| --- | --- | --- | --- | --- |
| Press | tap a vowel slot | 90 | back, ease-out | `offset_transform_scale` 0.92 → 1 |
| Pop / bloom | vowel placed (bloom: pop 1.3 strength) | 180 | back, ease-out | `offset_transform_scale` |
| Bloom glow | vowel placed | 260 | sine | `self_modulate` gold-bright → white |
| Shake | rule rejects the entry | 260 | sine, ease-in-out | `offset_transform_position` x |
| Intro | level load, restart | 16 ms stagger (cap 420), 220 | back / cubic | scale, position, alpha |
| Sweep | word completes; all tiles when solved | 35 ms stagger, 260 | sine / back | scale 1.08, `self_modulate` |
| Slide | next / previous level | 280 | cubic, ease-out | position x ±48, alpha |
| Celebrate | solved | ≤ 1100 (22 pieces) | cubic, ease-out | position, rotation, alpha |

**Signature moment:** the bloom. The placed vowel pops to 1.3 strength and its gold tile briefly
brightens, so a single letter reads as a sprout.

Game state updates immediately; every animation only follows it.

## 8. Reduced motion

A "Reduce motion" toggle is saved in `user://settings.json` as `{"reduced_motion": bool}`. When on,
every `motion.*` call applies its final state instantly, the bloom glow is skipped, the word sweep and
celebration are omitted, and no effect flashes. The sweep is replaced by the static filled tile plus
the banner text.

## 9. Haptics and accessibility

- **Haptics and sound:** both ship, each with its own switch; see § Sound and haptics.
- **Accessibility checklist:** tiles ≥ 50×60 px; letters 30 px; keypad 56 px; focus ring visible on
  every focusable control; labels on every button (`accessibility_name`); no color-only state; no
  timer; Reduce motion toggle visible; text wraps at 200 % text size (needs device audit).
- **Icon:** keep the forest green ground with cream and gold tiles. **Screenshots:** initial board,
  a legal mid-phrase entry, the rejected-entry shake, and the solved banner.

## 10. QA checklist

1. Tiles and keypad are readable at 414×896 and at 320 px width without clipping.
2. Every placed vowel blooms; a rejected entry shakes and leaves the state unchanged.
3. A completed word sweeps its tiles left to right, in reading order.
4. Solved state sweeps all tiles and shows the completion banner.
5. Reduce motion on: no tweens run after a tap or placement (`Motion.running` = 0).
6. Undo, Erase and Restart still update state instantly.
7. Contrast spot-checked against the table in section 2.

## Sound and haptics

- **Voice:** wooden marimba in C major, original sounds synthesized by `tools/store_catalog/sfx.py` (no samples). Mid-range only (about 250 Hz to 4.5 kHz), soft attack, quiet peaks; the solve is the loudest moment, the tap the quietest.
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

Vowel Garden gives an adult who likes word puzzles a calm phrase to restore, one vowel at a time, with a topic clue and no timer, for adults 40+ (primary band to test: 50–64, unverified).

## Core loop

```
read the phrase: consonants in place, underscores for vowels, the topic as a clue
        |
        v
decide: which vowel fits this word? (A E I O U)
        |
        v
act: tap an underscore, tap a vowel key; or Erase, Undo, Restart, Hint
        |
        v
feedback: the filled vowel blooms gold; a finished word sweeps; the status line counts vowels
        |
        v
solve: every word is an accepted English word  -->  banner, celebration, badge line
        |
        v
next: Next puzzle (journey), or Today's board (the same board for everyone today)
```

## Level plan

Sixty authored phrases, read from `scripts/level_factory.gd` (counts checked by `tests/test_levels.gd`). The only rule is that every completed word is in `scripts/accept_words.gd` (2,082 words). That rule never changes.

Boards are listed in the breather order (see Difficulty and breathers below). Each row is one block of nine boards, or a single breather.

| Boards | Vowel blanks | Words per phrase | Longest word | Boards with 2+ accepted fills |
| --- | --- | --- | --- | --- |
| 1–8 | 4–6 | 3–6 | 4–6 letters | 5 |
| 9 (breather) | 4 | 4 | 4 letters | none |
| 10–17 | 5–7 | 3–5 | 5–7 letters | 12, 14, 15 |
| 18 (breather) | 4 | 4 | 5 letters | 18 |
| 19–26 | 5–7 | 2–6 | 5–6 letters | 26 |
| 27 (breather) | 4 | 4 | 7 letters | none |
| 28–35 | 6–7 | 3–5 | 6–8 letters | 28, 30, 31, 33 |
| 36 (breather) | 4 | 3 | 7 letters | none |
| 37–44 | 6–8 | 3–5 | 5–8 letters | 44 |
| 45 (breather) | 4 | 4 | 5 letters | 45 |
| 46–53 | 7–8 | 4–6 | 6–8 letters | 46, 48, 50, 52 |
| 54 (breather) | 5 | 4 | 6 letters | none |
| 55–60 | 7–12 | 4–6 | 6–8 letters | 55, 57 |

- **Introduce → test → combine:** the rule does not change, so there is no new rule to teach. Boards with 2+ accepted fills first appear at board 5 (A Short Note). The 12-blank board is board 59 (Evening Breeze), the hardest by score.
- **Difficulty and breathers:** score = blanks + words with more than one accepted fill + words of 6 or more letters; ties break by name. Board 1 is the easiest board (Sleepy Cat, score 4). Breathers sit at boards 9, 18, 27, 36, 45 and 54 with scores 4, 5, 5, 5, 5 and 6. Each breather is easier than the four boards before it and the board after it. The order is a fixed permutation from `breather_order()` in `tools/levelgen/vowel-garden.py` (run with `--reorder`), and `tests/test_breathers.gd` checks it in GDScript. The score is a count, not solver effort, and has not been measured with players.
- **Names:** 60 names, all distinct (checked by `tests/test_level_symmetry.gd`), 7 to 15 characters, drawn from everyday phrase titles (Gentle Weather, Simple Joys, Snow Shed).
- **Duplicates (L3):** none. All 60 phrases are distinct, and all 60 consonant skeletons with their accepted fills are distinct. Symmetries do not apply to a word game. Near-repeats share a frame: boards 6 and 24 both read "C_C__ BY TH_", and boards 23 and 39 both begin "T_L_PS BL__M"; they are different phrases.
- **Word reuse (L10):** reported, not changed. "the" appears in 29 phrases, "by" in 15, and "and" in 6. This is above the cap of 3 in `tests/test_level_symmetry.gd`; the function words are the main cause and the content words need a rewrite pass before the cap can pass.

## Content runway

Estimates only; no solve time has been measured in play.

| Boards | Vowel blanks | Estimated minutes per board (unmeasured) | Subtotal |
| --- | --- | --- | --- |
| 1–20 | 4–6 | 4 | 80 min |
| 21–40 | 6–7 | 5 | 100 min |
| 41–50 | 7–8 | 6 | 60 min |
| 51–60 | 8–12 | 7 | 70 min |
| **Total** | | | **310 min ≈ 5.2 hours** |

The checklist target (L7) is 10 hours for a player who plays 15 minutes a day, which is 600 minutes. **The runway falls short:** about 290 minutes (4.8 hours) short on these estimates. At 15 minutes a day, the 60 boards last about 21 days. Matching the target at this average would need about 116 boards, so about 56 more. Today's board draws from the same 60, so it adds no new content.

## Hints, daily board and badges

- **Hints** (`scripts/hints.gd`, `scripts/hint_log.gd`): a two-press hint. The first press names the next step without changing the board: a wrong vowel is pointed out first, otherwise the word with the fewest open underscores is highlighted and named. The second press on the same board fills one vowel through `_set_entry`, so Undo removes it. Hint is disabled once the board is solved. Reveals are counted per board on this device and shown as "Solved with N hints." Journey hints use the board number as their key; daily hints use `Daily.level_key(today)`.
- **Today's board** (`scripts/daily.gd`, `scripts/main.gd` `_toggle_daily`): one board per local date, `Daily.index_for(today, 60)`. Pressing it sets the journey state aside in memory and plays the daily board in its own state. Previous and Next are off there. The saved journey file is never written while the daily board is open, so the journey position and unlocked boards are unchanged. **Back to my boards** returns to the journey board. Partial daily work is kept only for this app session, not across restarts. The label under the button shows `Daily.status_text`, refreshed after each solve; a solve calls `Daily.record_solve`, and the streak forgives one missed day.
- **Badges and next goal** (`scripts/milestones.gd`): each journey solve calls `Milestones.record(board number, 60)`; a new milestone adds a line to the solve message. A line under the heading shows the badges earned and the next goal, joined by "  •  ". Badges come at 10 (First Ten), 25 (Quarter Hundred), 50 (Half Hundred) and at all 60 boards (Every Board). Daily solves do not count toward badges.
- **Undo (G4):** Undo restores the board and the unlocked count that the move changed. Badges and the daily streak are recorded on the device and are not taken back, because badges are never lost. `tests/test_undo_fuzz.gd` makes 1,000 random moves on the real scene, undoes each one that changed the state, and checks the full saved state (board, level and unlocked count) against the snapshot. It includes 112 moves that solved a board.

## Events

The game collects no analytics. Measurement uses App Store Connect and Play Console reports. The events below are named by the checklist (E2); the game does not send any of them.

| Event | Where it happens in code |
| --- | --- |
| First launch | `main.gd` `_ready()`: with no save file, `Progress.load_saved()` returns a fresh state. |
| Level start | `main.gd` `_load_level()`, called on launch, Previous, Next, Today's board and Back to my boards. |
| Level solve | `main.gd` `_set_entry()` finds `Rules.complete` and calls `_record_solve()`; the solved branch of `_refresh()` shows the banner. |
| Level quit | No hook. The app has no quit handler, and Previous, Next and Today's board change the board without a separate quit event. |
| Hint | `main.gd` `_hint()`, with the `HintLog.step()` result: nudge, reveal or mistake. |
| Daily play | `main.gd` `_enter_daily()` (start) and `_record_solve()` in its daily branch (solve, `Daily.record_solve`). |
