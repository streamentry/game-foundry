# Vowel Garden — design system v1.0 (Godot 4.7.2)

> **Telemetry:** Configured native releases send minimal first-party usage statistics (such as app opens, sessions and active days) to count monthly active devices (a proxy for MAU). Collection is on by default with a Settings off switch; builds without telemetry configuration, Web exports and forks send nothing. No user content is sent. See [Game Foundry telemetry policy](../../docs/TELEMETRY.md).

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
| `tonal` | `#D9EBD6` | Undo's soft fill (the one tonal button), with `ink` text |
| `focus` | `#FFE08A` | Keyboard focus ring on `bg` |

**Contrast (WCAG 2.x):** `ink` on `surface` **10.1:1** · `accent_ink` on `accent` **5.9:1** ·
`error` on `surface` **6.7:1** · `success` on `surface` **4.7:1** · `surface` on `bg` **6.3:1** ·
`surface` on `surface_alt` **8.8:1** · `ink_muted` on `bg` **5.1:1** · `focus` on `bg` **5.4:1** ·
`ink` on `tonal` **8.9:1**.

**State is never color-only.** A filled vowel changes letter and tile color together; an empty slot
shows "_"; a selected slot has a 6 px ink border (against 3 px gold or 1 px edges) and "selected" in its
accessible name; a completed word is a banner line of text, not only a glow.

## 3. Typography scale (Godot fallback face)

| Role | Size px | Weight | Note |
| --- | --- | --- | --- |
| Eyebrow | 16 | regular, caps | `ink_muted` |
| Title | 27 | bold | `surface` |
| Heading (puzzle name) | 16 | bold | `surface` |
| Body / instructions | 16 | regular | `surface` |
| Status and preview | 16 | regular | banner text is `ink` |
| Caption (disclaimers) | 16 | regular | `ink_muted` |
| **Tile letter (vowel and consonant)** | **30** | bold | min tile 50×60 |
| Keypad letter | 24 | bold | min height 56 |
| Button label | 18 | bold | |

## 4. Spacing and layout

- **Layout order (top to bottom):** eyebrow, title and instruction; the heading; the chapter line and the badge
  line; the word board; the preview; the progress count and status banner; the A, E, I, O, U pad; the acceptance
  rule; the action row (Undo tonal, Erase, Restart, Hint); Reduce motion; the garden bed; the navigation row
  (Previous, Next); Today's board and its line; Copy challenge.
- Base unit 4 px. Side margin 16 px; section gap 12 px; tile gutter 3 px horizontal, 4 px vertical.
- Levels 1–120: 4–16 vowel slots; the longest word is 8 letters, which keeps every word on one row at the 40 px minimum tile.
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
- **Primary button (Next):** gold fill, always.
- **Undo (the one tonal button):** `tonal` fill, `ink` text, 1 px `surface` edge, no shadow.
- **Secondary buttons (Erase, Hint, Restart):** `surface_alt` fill with `surface` text, 12 px radius, 1 px `#4F8A66` border.
- **Quiet buttons (Previous, Today's board, Copy challenge):** text only, no fill or edge, 48 px tall, `surface` text;
  hover and pressed add a 12 % and 22 % `surface` wash; disabled text is `ink_muted` (5.1:1 on `bg`).
- **Focus and pressed text:** every button keeps its label colour in the focus, hover-pressed and disabled states
  (`font_focus_color`, `font_hover_pressed_color`), so keyboard focus never changes the text colour.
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
| Garden grow | a solve adds a flower to the chapter's bed | 450 | back, ease-out | drawn flower scale 0 → 1 (capped 1.1 overshoot, ends at exactly 1) |
| Dip | finger lands on any button (silent, visual only) | 90 | back, ease-out | `offset_transform_scale` 0.95 → 1 |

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
- **First touch:** nothing plays at launch, even when a saved board reopens; feedback arms on the first finger-down (`Feedback.arm`, QA S2).
- **Saves:** the journey, today's board, milestones, hint counts, display and feedback settings are written through `scripts/safe_file.gd`: a temporary file is read back and only then renamed over the old save, so a short write leaves the previous save in place.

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

- **Difficulty and breathers (L6).** Score = blanks + words with more than one accepted fill + words of 6 or more letters; ties break by name. Board 1 (Milk Cream, score 4) is among the 3 easiest. Breathers sit at boards 9, 18, 27, 36, 45, 54, 63, 72, 81, 90, 99, 108 and 117 with scores 5, 5, 5, 5, 7, 5, 4, 5, 5, 5, 5, 11 and 10. Each breather is easier than the mean of the four boards before it and than the board after it; `tests/test_breathers.gd` checks the 13 windows up to board 118. Caveat: the breathers at 108 and 117 satisfy the rule only because the boards before them are harder still. Those two are not easy in absolute terms.
- **Shape of the order.** The order is a seeded search (`schedule()` tries seeds in a fixed order), so the same inputs always give the same board list. Each run of boards rises from the easy floor towards a ceiling and drops at a breather.
- **Names:** 120 names, all distinct (checked by `tests/test_level_symmetry.gd`).
- **Word reuse (L10):** no content word appears on more than 3 boards. Function words (THE, BY, AND, OF, A, IN, ON, AT, TO, WITH, FOR) are exempt. `tests/test_level_symmetry.gd` fails on a content word over the cap, and the generator checks the same rule.
- **Duplicates (L3):** none. All 120 phrases and all 120 consonant skeletons with their accepted fills are distinct.
- **Fills:** most phrases have one or two accepted fills (the design cap is two). Two boards exceed it: board 16 (0-based 15) accepts 4 fills and board 33 (0-based 32) accepts 6. `tests/test_rules.gd` counted with a cap of 2 and never saw this; the independent oracle in `tests/test_grader.gd` (added 2026-12-12) found it and now pins exactly these two exceptions, so any new one fails. Extra fills only make a board more forgiving; trimming them is a content change for a later run. The first board with a word that has two accepted fills is board 15 (Market Pears), which is where the ambiguous idea is introduced.

## Content runway

Estimates only; no solve time has been measured in play. Minutes per board follow the blank count: 4 for 4–6 blanks, 5 for 7, 6 for 8–9, 7 for 10–12, 8 for 13.

| Blanks | Boards | Minutes each | Subtotal |
| --- | --- | --- | --- |
| 4–6 | 55 | 4 | 220 min |
| 7 | 23 | 5 | 115 min |
| 8–9 | 35 | 6 | 210 min |
| 10–12 | 5 | 7 | 35 min |
| 13 | 1 | 8 | 8 min |
| **Total** | **120** | | **595 min ≈ 9.9 hours** |

The checklist target (L7) is about 600 minutes (10 hours) for a player who plays 15 minutes a day, which is about 40 days. The runway is on target at 595 minutes. Today's board draws from the same 120, so it adds no new content.

**Chapters (L9).** `scripts/chapters.gd` groups the 120 puzzles into 12 chapters of ten, named for a walk through a garden from "Seed Row" to "Winter Bed". The chapter line shows under the heading on journey puzzles only; the last puzzle of each chapter adds "Chapter complete: <name>." to its solve message. Tests: `tests/test_chapters.gd`.

**Content pipeline (L8).** `python3 tools/levelgen/vowel-garden.py --fresh SEED [--count N] [--out PATH]` makes N new puzzles (default 20). Its source is `RESERVE_PHRASES`, a hand-written list of 45 authored phrases with 2-word Title Case names, each 3 to 7 words of calm, everyday adult English (home, garden, kitchen, seasons, friends, small trips, hobbies). Every word is on the accept list, and no phrase repeats a shipped phrase, pattern or name. `--fresh` shuffles the list with the seed and takes the first N phrases that pass the same `check_level()` rules as shipped phrases, keeping each content word on at most three boards across shipped plus fresh; a rejected phrase is printed with its reason. Each board uses the reserve phrase's own name. Phrase text is never recombined from shipped phrases. Because every reserve phrase passes together, any seed can draw up to 45 boards. Reserve phrases are checked by the generator, not for sense, so a human reads each batch before it ships. The run with seed 7 and `--count 24` prints `FRESH vowel-garden seed=7 made=24 verified=24 shipped_duplicates=0`. Running without `--fresh` writes the same `level_factory.gd` as before.

## Entry, word check and the garden bed (added 2026-12-12)

- **Flowing entry** (`scripts/entry.gd`): after a vowel is placed from the keypad or keyboard, the selection moves to the next empty underscore in reading order, wrapping to the start; Erase, a hint reveal and a rejected entry do not move it. A hardware keyboard types A/E/I/O/U, Backspace or Delete erases, Left and Right move the selection, Ctrl/Cmd+Z undoes. Tests: `tests/test_entry.gd`.
- **Not a word yet** (`Rules.unaccepted_words`): judged only when every underscore holds a vowel. The banner names the first word not on the word list ("Every vowel is in, but BANCH is not on the word list. Change one of its vowels."), each such word gets a dashed `focus`-gold line under its tiles (shape, not colour only) and its vowel tiles add "not a word yet" to their accessible names. Nothing is marked while blanks remain. Tests: `tests/test_rules.gd`, `tests/test_word_check.gd`.
- **Another accepted phrase:** when a solve uses a fill other than the authored one, the solve message adds "You found another accepted phrase. The garden's own reads: …". The player's fill stays correct.
- **Garden bed** (`scripts/garden_bed.gd`): just above Previous and Next on journey boards (hidden on Today's board; kept below the keypad so the board and A–E–I–O–U keys stay on one 414×896 screen), ten drawn plots for the current chapter. Solved boards (every board below `unlocked - 1`, plus the open board once solved) are gold flowers with five petal shapes chosen by board number and a small per-plot lean; the open board is a sprout; later boards are seed rings. Leaves and rings use `ink_muted` (5.1:1 on `bg`), petals `accent` with `ink` outlines. A new solve grows its flower (motion table); Reduce motion draws it at once; first build and chapter changes never animate. Accessible name: "Seed Row: 3 of 10 in bloom." Undoing a solve keeps the flower, like badges. Tests: `tests/test_garden_bed.gd`, `tests/test_garden_scene.gd`.
- **Grader evidence (G5):** `tests/test_grader.gd` re-implements the word check from the raw list and agrees with `Rules` on every authored answer, every alternative fill, all 3,344 single-vowel changes and every part-filled state.

## Hints, daily board and badges

- **Hints** (`scripts/hints.gd`, `scripts/hint_log.gd`): a two-press hint. The first press names the next step without changing the board: a wrong vowel is pointed out first, otherwise the word with the fewest open underscores is highlighted and named. The second press on the same board fills one vowel through `_set_entry`, so Undo removes it. Hint is disabled once the board is solved. Reveals are counted per board on this device and shown as "Solved with N hints." Journey hints use the board number as their key; daily hints use `Daily.level_key(today)`.
- **Today's board** (`scripts/daily.gd`, `scripts/main.gd` `_toggle_daily`): one board per local date, `Daily.index_for(today, 120)`. Pressing it sets the journey state aside in memory and plays the daily board in its own state. Previous and Next are off there. The saved journey file is never written while the daily board is open, so the journey position and unlocked boards are unchanged. **Back to my boards** returns to the journey board. Partial daily work is saved on the device with its date (`scripts/daily_board.gd`, G7), so it survives closing the app; the app reopens today's board if it was open, and a board saved on another date is ignored. The label under the button shows `Daily.status_text`, refreshed after each solve; a solve calls `Daily.record_solve`, and the streak forgives one missed day.
- **Badges and next goal** (`scripts/milestones.gd`): each journey solve calls `Milestones.record(board number, 120)`; a new milestone adds a line to the solve message. A line under the heading shows the badges earned and the next goal, joined by "  •  ". Badges come at 10 (First Ten), 25 (Quarter Hundred), 50 (Half Hundred) and at all 120 boards (Every Board). Daily solves do not count toward badges.
- **Undo (G4):** Undo restores the board and the unlocked count that the move changed. Badges and the daily streak are recorded on the device and are not taken back, because badges are never lost. `tests/test_undo_fuzz.gd` makes 1,000 random moves on the real scene, undoes each one that changed the state, and checks the full saved state (board, level and unlocked count) against the snapshot. It includes 112 moves that solved a board.

## Events

The game collects no game-specific event-funnel analytics. Store reports provide installs and crashes; shared first-party telemetry provides monthly active device counts. The events below are named by the checklist (E2); the game does not send any of them.

| Event | Where it happens in code |
| --- | --- |
| First launch | `main.gd` `_ready()`: with no save file, `Progress.load_saved()` returns a fresh state. |
| Level start | `main.gd` `_load_level()`, called on launch, Previous, Next, Today's board and Back to my boards. |
| Level solve | `main.gd` `_set_entry()` finds `Rules.complete` and calls `_record_solve()`; the solved branch of `_refresh()` shows the banner. |
| Level quit | No hook. The app has no quit handler, and Previous, Next and Today's board change the board without a separate quit event. |
| Hint | `main.gd` `_hint()`, with the `HintLog.step()` result: nudge, reveal or mistake. |
| Daily play | `main.gd` `_enter_daily()` (start) and `_record_solve()` in its daily branch (solve, `Daily.record_solve`). |
