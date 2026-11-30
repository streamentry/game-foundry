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
| `error` | `#9B2F22` | Error text on a cream surface (none in the current layout) |
| `error_light` | `#FFC9BE` | Error text on `bg` (the status line sits on the green ground) |
| `tonal` | `#D9EBD6` | Undo's soft fill (the one tonal button), with `ink` text |
| `edge` | `#4F8A66` | Hairline edge on the gold keys and consonant tiles (decorative, not state) |
| `focus` | `#FFE08A` | Keyboard focus ring on `bg` |

**Contrast (WCAG 2.x):** `ink` on `surface` **10.1:1** · `accent_ink` on `accent` **5.9:1** ·
`error` on `surface` **6.7:1** · `success` on `surface` **4.7:1** · `surface` on `bg` **6.3:1** ·
`surface` on `surface_alt` **8.8:1** · `ink_muted` on `bg` **5.1:1** · `focus` on `bg` **5.4:1** ·
`error_light` on `bg` **4.8:1** · `ink` on `tonal` **8.9:1**.

**State is never color-only.** A filled vowel changes letter and tile color together; an empty slot
is a recessed well with no character; a selected slot has a 6 px border (cream on an empty well, ink on a
gold tile, against 3 px gold or 1 px edges) and "selected" in its accessible name; a completed word is a banner line of text, not only a glow.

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

- **Layout order (top to bottom):** kicker, title and phrase line; the heading and the chapter line; the word board; the preview line; the status line; the A, E, I, O, U pad; the board-1 rule note; the action row (Undo tonal, Erase, Hint, Restart); the navigation row (Previous, Next, Today's board); Copy challenge; the daily line; the Reduce motion switch, then Sound, Vibration, Larger text and High contrast. Switches sit after the daily line, so Previous, Next and Today's board are never pushed below them. 

- Base unit 4 px. Side margin 16 px; section gap 12 px; tile gutter 3 px horizontal, 4 px vertical.
- Levels 1–120: 4–16 vowel slots; the longest word is 8 letters, which keeps every word on one row at the 40 px minimum tile.
- Vowel grid: 7 columns, tiles 50×60 px (7 × 50 + 6 × 3 = 368 px, fits 414 px minus margins).
- Keypad: 5 columns, 7 px gaps. Buttons min 56 px high. Min touch target **48 px**.
- Content scrolls on short screens; no horizontal scroll at 320–430 px width.

## 5. Components

- **Consonant tile (given):** cream `surface`, `ink` 30 px letter, 11 px corner radius, 2 px shadow
  (`shadow_size` 3, `shadow_color` black at 25 %). Disabled keeps the cream colour; never focusable.
- **Vowel slot (blank), empty:** a recessed well: `surface_alt` fill, no shadow, a 3 px solid gold `accent`
  frame, and no character. It is the empty shape, so it cannot be read as a letter. Tappable. Accessible name "Blank n, empty".
  Selected: the frame becomes 6 px `surface` cream.
- **Vowel slot, filled:** solid `accent` gold tile, `ink` 30 px letter, 11 px radius, shadow.
- **Selected slot:** a 6 px `ink` border on whichever tile it is.
- **Word layout:** each word is its own row (never split); words flow in an `HFlowContainer` with a
  16 px word gap and 10 px row gap; spaces are gaps, not tiles. Tile size is the largest that lets
  the longest word fit the 382 px column, clamped to 40–50 px wide (height 1.2 × width).
- **Space:** no tile.
- **Keypad (A E I O U):** primary buttons, gold `accent` fill, `accent_ink` 24 px letters, 16 px
  radius. Hover/pressed/focus/disabled as above.
- **Keypad is the one filled group.** Gold `accent` keys (above).
- **Utility row, in this order: Undo, Erase, Hint, Restart.** Undo is the one tonal button: `tonal`
  fill, `ink` text, 1 px `surface` edge, no shadow. Erase, Hint and Restart are outlines: no fill, a 2 px
  `surface` edge, `surface` text, 11 px radius; hover and pressed add a 12 % and 22 % `surface` wash.
  Hint, once solved, is disabled with `ink_muted` text. All four are 56 px tall.
- **Navigation: one quiet text row** (Previous, Next, Today's board), centred, 48 px tall. No fill, no
  edge, `surface` text; disabled text is `ink_muted` (5.1:1). **Next turns gold (`accent`, `ink` text)
  only after a solve**, when a next board exists. Copy challenge is a quiet text button in its own row.
- **Reduce motion toggle:** `CheckButton`, `surface` text, 48 px high row, in the controls area.
- **Header:** the heading "PUZZLE n OF 120" (the board name is in the status line's topic, not repeated),
  then one muted meta line: chapter, badges and next goal, joined with "  •  " (it wraps as a paragraph).
- **Board 1 help line:** the acceptance rule under the keypad shows on board 1 only.
- **Status line:** plain text under the board, no card: the progress count, then the message when there is
  one ("The topic is ...", a hint, the error, "The phrase is complete."). Errors use `error_light`.
- **Reduce motion toggle:** `CheckButton`, `surface` text, 48 px high row, in the controls area.
- **Status line:** plain text, 16 px, `surface` on `bg` (`error_light` for a rejected entry); no panel.

## 6. States

- **Idle:** all blanks are recessed wells in `surface_alt` with a gold frame.
- **Selected:** 6 px `ink` border (section 5), tile lifts with a 90 ms press dip.
- **Related / peer:** not used (one phrase is on screen at a time).
- **Conflict:** a rule-violating entry does not change state; the selected tile shakes 260 ms and the
  banner keeps its text cue.
- **Word complete:** every tile of that word sweeps left to right, gold glow.
- **Solved:** all tiles sweep, a short celebration of soft tiles plays, and the banner reads
  "The phrase is complete."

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
read the phrase: consonants in place, recessed blanks for vowels, the topic as a clue
        |
        v
decide: which vowel fits this word? (A E I O U)
        |
        v
act: tap a blank, tap a vowel key; or Erase, Undo, Restart, Hint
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

One hundred twenty phrases, read from `scripts/level_factory.gd` (counts checked by `tests/test_levels.gd`). Six are authored originals; 114 are new original phrases written for this round. The only rule is that every completed word is in `scripts/accept_words.gd` (2,153 words). That rule never changes. The accept list gained common everyday words (plurals and simple nouns) so the phrases could be written without repeating words.

Boards are listed in the order `tools/levelgen/vowel-garden.py --write` produces (`schedule()`). The generator writes both `scripts/level_factory.gd` and `scripts/accept_words.gd`.

- **Core (not counted as ideas).** Three features sit on most boards: two missing vowels in one word (on 109 of 120), a double vowel (78) and a six-letter word (97). They are the base game. An idea that is on nearly every board cannot be introduced one at a time, so they are not tags.
- **Ideas (12, one new at a time).** `scripts/level_plan.gd` computes each board's idea tags from its pattern and the accept list. `tests/test_level_plan.gd` walks the 120 boards and checks that each board adds at most one new tag, that every gap between introductions is at most 12, that the last idea lands at board 108 or later, and that every tag has a name.

| Board | Idea introduced | Plain description |
| --- | --- | --- |
| 3 | starts_vowel | a word that starts with a missing vowel |
| 5 | ends_vowel | a word that ends with a missing vowel |
| 15 | ambiguous | a word with two accepted fills |
| 25 | dense_7 | seven or more missing vowels |
| 35 | word_7 | a word of seven or more letters |
| 45 | three_in_word | three missing vowels in one word |
| 55 | given_word | a word with no missing vowel |
| 65 | word_8 | a word of eight letters |
| 75 | dense_9 | nine or more missing vowels |
| 85 | phrase_6_words | a phrase of six or more words |
| 96 | dense_12 | twelve or more missing vowels |
| 108 | phrase_9_words | a phrase of nine or more words |

The gaps between introductions are 2, 2, 10, 10, 10, 10, 10, 10, 10, 10, 11 and 12 boards. Board 3 and board 5 come early so the opening varies; this is the only place two ideas arrive within a few boards. Each new idea is then used again on the boards after it and combined with earlier ideas. These are introduction boards, not a teaching sequence, so the "used again" step is a preference that the tests do not check.

- **Difficulty and breathers (L6).** Score = blanks + words with more than one accepted fill + words of 6 or more letters; ties break by name. Board 1 (Fish Supper, score 4) is among the 3 easiest. Breathers sit at boards 9, 18, 27, 36, 45, 54, 63, 72, 81, 90, 99, 108 and 117 with scores 4, 5, 6, 5, 7, 5, 5, 5, 5, 5, 5, 11 and 6. Each breather is easier than the mean of the four boards before it and than the board after it; `tests/test_breathers.gd` checks the 13 windows up to board 118. Caveat: the breather at 108 satisfies the rule only because the boards before it are harder still, so it is not easy in absolute terms. Those two are not easy in absolute terms.
- **Shape of the order.** The order is a seeded search (`schedule()` tries seeds in a fixed order), so the same inputs always give the same board list. Each run of boards rises from the easy floor towards a ceiling and drops at a breather. A ramp spike (QA L4: a board harder than max(1.25 x the next five boards, next five + 1)) is removed by swapping boards that keeps the idea schedule, breathers and board 1 rules; `tests/test_breathers.gd` checks for zero spikes (worst ratio 1.18).
- **Names:** 120 names, all distinct (checked by `tests/test_level_symmetry.gd`).
- **Word reuse (L10):** no content word appears on more than 3 boards. Function words (THE, BY, AND, OF, A, IN, ON, AT, TO, WITH, FOR) are exempt. `tests/test_level_symmetry.gd` fails on a content word over the cap, and the generator checks the same rule.
- **Duplicates (L3):** none. All 120 phrases and all 120 consonant skeletons with their accepted fills are distinct.
- **Fills:** 67 new phrases have one accepted fill and 47 have two (the cap is two). The first board with a word that has two accepted fills is board 15 (Market Pears), which is where the ambiguous idea is introduced.

## Content runway

Estimates only; no solve time has been measured in play. Minutes per board follow the blank count: 4 for 4–6 blanks, 5 for 7, 6 for 8–9, 7 for 10–12, 8 for 13.

| Blanks | Boards | Minutes each | Subtotal |
| --- | --- | --- | --- |
| 4–6 | 56 | 4 | 224 min |
| 7 | 21 | 5 | 105 min |
| 8–9 | 36 | 6 | 216 min |
| 10–12 | 7 | 7 | 49 min |
| 13 | 0 | 8 | 0 min |
| **Total** | **120** | | **593 min ≈ 9.9 hours** |

The checklist target (L7) is about 600 minutes (10 hours) for a player who plays 15 minutes a day, which is about 40 days. The runway is on target at 593 minutes. Today's board draws from the same 120, so it adds no new content.

**Chapters (L9).** `scripts/chapters.gd` groups the 120 puzzles into 12 chapters of ten, named for a walk through a garden from "Seed Row" to "Winter Bed". The chapter line shows under the heading on journey puzzles only; the last puzzle of each chapter adds "Chapter complete: <name>." to its solve message. Tests: `tests/test_chapters.gd`.

**Content pipeline (L8).** `python3 tools/levelgen/vowel-garden.py --fresh SEED [--count N] [--out PATH]` makes N new puzzles (default 20). Its source is `RESERVE_PHRASES`, a hand-written list of 45 authored phrases with 2-word Title Case names, each 3 to 7 words of calm, everyday adult English (home, garden, kitchen, seasons, friends, small trips, hobbies). Every word is on the accept list, and no phrase repeats a shipped phrase, pattern or name. `--fresh` shuffles the list with the seed and takes the first N phrases that pass the same `check_level()` rules as shipped phrases, keeping each content word on at most three boards across shipped plus fresh; a rejected phrase is printed with its reason. Each board uses the reserve phrase's own name. Phrase text is never recombined from shipped phrases. Because every reserve phrase passes together, any seed can draw up to 45 boards. Reserve phrases are checked by the generator, not for sense, so a human reads each batch before it ships. The run with seed 7 and `--count 24` prints `FRESH vowel-garden seed=7 made=24 verified=24 shipped_duplicates=0`. Running without `--fresh` writes the same `level_factory.gd` as before.

## Hints, daily board and badges

- **Hints** (`scripts/hints.gd`, `scripts/hint_log.gd`): a two-press hint. The first press names the next step without changing the board: a wrong vowel is pointed out first, otherwise the word with the fewest open blanks is highlighted and named. The second press on the same board fills one vowel through `_set_entry`, so Undo removes it. Hint is disabled once the board is solved. Reveals are counted per board on this device and shown as "Solved with N hints." Journey hints use the board number as their key; daily hints use `Daily.level_key(today)`.
- **Today's board** (`scripts/daily.gd`, `scripts/main.gd` `_toggle_daily`): one board per local date, `Daily.index_for(today, 120)`. Pressing it sets the journey state aside in memory and plays the daily board in its own state. Previous and Next are off there. The saved journey file is never written while the daily board is open, so the journey position and unlocked boards are unchanged. **Back to my boards** returns to the journey board. Partial daily work is saved on the device with its date (`scripts/daily_board.gd`, G7), so it survives closing the app; the app reopens today's board if it was open, and a board saved on another date is ignored. The label under the button shows `Daily.status_text`, refreshed after each solve; a solve calls `Daily.record_solve`, and the streak forgives one missed day.
- **Badges and next goal** (`scripts/milestones.gd`): each journey solve calls `Milestones.record(board number, 120)`; a new milestone adds a line to the solve message. A line under the heading shows the badges earned and the next goal, joined by "  •  ". Badges come at 10 (First Ten), 25 (Quarter Hundred), 50 (Half Hundred) and at all 120 boards (Every Board). Daily solves do not count toward badges.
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
