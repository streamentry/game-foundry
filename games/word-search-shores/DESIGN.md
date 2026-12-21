# Word Search Shores: design system v0.2

> **Telemetry:** Configured native releases send minimal first-party usage statistics (such as app opens, sessions and active days) to count monthly active devices (a proxy for MAU). Collection is on by default with a Settings off switch; builds without telemetry configuration, Web exports and forks send nothing. No user content is sent. See [Game Foundry telemetry policy](../../docs/TELEMETRY.md).

## 1. Positioning and emotional promise

A calm, legible offline word search for competent adults: find three words on a shore of letters, with nothing hurrying you. The promise is clarity, not cleverness. Every letter is large, every found word is unmistakable, and nothing claims to train memory or health.

**Three adjectives:** maritime · legible · unhurried.

**Signature interaction:** tap a word's first and last letter and a sand-gold capsule grows across the line from the first letter to the last (260 ms), locking the word in place. Found words also strike through in the word list with a check mark, so the state never depends on colour alone.

## 2. Colour tokens

Palette taken from the app icon: a sea-teal ground, a sand-gold highlight capsule, cream letters and an aqua wave line.

| Token | Hex | Use |
| --- | --- | --- |
| `bg` | `#17525F` | Screen ground (icon's sea teal) |
| `surface` | `#0F3F4C` | Board panel, deeper than the ground |
| `surface_alt` | `#226474` | Secondary buttons |
| `ink` | `#FBF6EA` | Letters, headings, body text (icon's cream) |
| `ink_muted` | `#B7DCE4` | Instructions and secondary copy |
| `accent` | `#F2C97D` | Found-word capsule, kicker, primary button (icon's sand gold) |
| `accent_ink` | `#0C3440` | Letters on the capsule, text on primary button |
| `success` | `#A7E8C4` | Completion accent (paired with the word "Well done" text) |
| `error` | `#FFB8A8` | Reserved for invalid-input text (paired with text, never colour alone) |
| `focus` | `#A6E3EC` | Selection ring and keyboard focus (icon's wave aqua) |
| `tonal` | `#1D6573` | Found word chips and Undo: the soft-filled tone (ink text 6.16 : 1; the gold check on it 4.25 : 1) |
| `text_disabled` | `#9DB8B9` | Disabled text and outline on the teal ground (4.1:1 on `bg`, legible but clearly quieter than active text) |

**WCAG 2.x contrast (computed):**

| Pair | Ratio | Requirement |
| --- | --- | --- |
| `ink` on `bg` | 8.08:1 | ≥ 4.5 |
| `ink` on `surface` | 10.61:1 | ≥ 4.5 |
| `ink` on `surface_alt` | 6.20:1 | ≥ 4.5 |
| `ink_muted` on `bg` | 5.97:1 | ≥ 4.5 |
| `accent_ink` on `accent` | 8.49:1 | ≥ 4.5 |
| `success` on `bg` | 6.22:1 | ≥ 4.5 |
| `error` on `bg` | 5.26:1 | ≥ 4.5 |
| `focus` on `bg` | 6.15:1 | ≥ 3:1 (non-text) |

**State is never colour-only:** found = sand capsule + strike-through + check mark + "part of a found word" in the accessible name; selected = aqua ring + tinted fill + the note "First letter at row …, column …" + the accessible name "first letter chosen"; invalid = text message explaining the rule; completed = text "All three original words discovered."

## 3. Typography scale

Default Godot face (no extra font files). Weights are the engine default.

| Role | Size px | Notes |
| --- | --- | --- |
| Title | 27 | The game name, "Word Search Shores", beside the "?" button |
| Heading (board label) | 16 | "Shore 12 · Tide Pool"; "Today · name" on the daily board |
| Body / instructions | 15 | Wraps at 386 px |
| Word chips | 18 | Strike-through for found words |
| Buttons | 17 | Minimum 54 px tall |
| Caption / kicker | 12–13 | Uppercase kicker and footer only |
| Cell letter | 28 | Large, high contrast, one glyph per cell |

## 4. Spacing and layout

- Base unit 4 px. Column gap 12 px, screen margins 14 px sides, 20 px top, 23 px bottom.
- Board: 6 × 6 cells of 58 × 58 px, 4 px gaps, a 368 × 368 px area inside a 9 px inset panel (386 px wide, which fills a 414 px phone).
- Word chips wrap in a flow row with 14 px horizontal and 6 px vertical gaps.
- Minimum touch target 48 px. Every cell is 58 px; every action button is 54 px; the Reduce-motion toggle is 48 px.
- Layout holds at 414 × 896; the column scrolls on shorter screens.

## 5. Components

- **Board cell (letter):** transparent fill so the capsule behind shows through. Normal: cream 28 px letter. Hover: 10% white fill. Pressed: 16% white fill. Focus: 3 px aqua ring. Selected: 16% white fill with 3 px aqua ring. Found (inside a capsule): `accent_ink` letter.
- **Found-word capsule:** drawn behind the letters from the two cell centres; radius 0.44 of a cell; grows over 260 ms (cubic ease-out) from the first letter to the last. Reduced motion draws it at once.
- **Word chip:** a pill (18 px radius) holding a drawn 16 px mark and the word in `ink`, in a wrapping row directly under the count and above the action row. Open: a 2 px `ink_muted` outline with an open ring. Found: a filled `tonal` pill with a drawn `accent` check mark and the word struck through. The shape, the check and the strike-through carry the state, never the fill alone.
- **Primary button ("Next puzzle", only after a solve):** the one filled action. `accent` fill, `accent_ink` text. Normal: flat with a 4 px shadow. Hover: 8% lighter. Pressed: 12% darker, no shadow. Focus: 3 px aqua outline. It is quiet text until the puzzle is solved.
- **Undo (tonal):** the one soft-filled action: `tonal` fill, a 1 px `ink_muted` edge, `ink` text, the same size as the others. It sits right under the chips.
- **Outline buttons (Hint, Restart):** transparent, 2 px `ink` outline, `ink` text, in the same compact row as Undo. Hover: `ink_muted` outline and text. Disabled: `text_disabled` outline and text. Focus: 3 px aqua outline.
- **Quiet navigation (Previous, Next puzzle until solved, Today's board):** one quiet text row, no fill, no border, `ink` text. Hover: `accent` text. Disabled: `text_disabled`. At least 54 px tall. Copy challenge sits in its own quiet text row under it.
- **"?" help button and sheet:** a round 48 px outline button (accessible name "Help") at the right of the header row. It opens a calm sheet (`scripts/help_sheet.gd`) over a dimmed backdrop: three drawn steps (a ring on a first letter, a ring on the last, a sand capsule), a key for every mark on the board (open ring chip, check and strike-through chip, aqua first-letter ring, sand capsule), "Why?" for the last hint (`Hints.why()`, one plain sentence, or "No hint used on this board yet.") and the promise line ("Every word has one place on the board. No timer, no account."). Close or a tap on the backdrop closes it and returns focus to the control that had it. 180 ms fade; instant with Reduce motion.
- **First-board coach (board 1 only, once):** `scripts/coach.gd`. The status line reads "Tap a word's first letter." and the first letter of the shortest word pulses; after a first-letter tap, "Now tap its last letter."; after the first found word, "Found! Keep going.", cleared by the next action. `coach_done` is saved in `user://settings.json` beside `reduced_motion` (older files without the key still load). Never on the daily board or later boards.
- **"Shore cleared" stamp:** `scripts/shore_stamp.gd`, a sand-gold ring seal with a drawn aqua wave and "SHORE / CLEARED" (16 px), in the board's lower-right corner at 0.36 of the board side, on an opaque `surface` disc. It shows on any solved board, hides on Undo, Restart and a board change, and lets taps through. Accessible name "Shore cleared".
- **Header:** one row with the game name and the "?" button; then the board label ("Shore n · name") and one muted meta line: chapter, badges and next goal, joined with "•".
- **Text budget (founder play-first rule, 2026-12-13):** no rule paragraph, kicker, tagline or footer on the play screen. Instruction text with the help sheet closed is at most 16 words (`tests/test_text_budget.gd`; board 1 = 5 words with the coach line, board 5 = 0). The chapter/badge meta line identifies the board and is counted separately (14 words). Before this change board 1 carried 49 instruction words.
- **Board panel:** `surface`, 18 px corner radius, 10 px soft shadow (30% black, 5 px down).
- **Reduce-motion toggle:** a CheckButton labelled "Reduce motion", 48 px tall, saved to `user://settings.json`.
- **Layout order:** the header row (name and "?"); the board label and meta line; the board (the main action, no filled button before a solve); the status line (hidden while it has no text, so no gap is left); the progress count; the word chips; the action row in this order (Undo tonal, Hint and Restart outlined, Restart last); the navigation row; today's status; the quiet Copy challenge row; the settings switches (Larger text, High contrast, Reduce motion, Sound, Vibration) last.
- **Progress count:** "N of 3 words found." in `ink` 16 px, directly above the word chips. **Status banner:** the result line under the help line, empty until the puzzle is solved, then "All three original words discovered. Well done."

## 6. States

- **Idle:** all cells transparent, every chip an outline pill with an open ring.
- **Selected:** first tapped cell gets the aqua ring and tinted fill. The note line says to tap the end letter.
- **Related / peer highlight:** none. Only the selected cell is marked, to keep the board calm.
- **Conflict:** the endpoints do not identify an unfound word. The cell shakes and the note line explains why.
- **Completed group:** a found word becomes a sand capsule, and its chip becomes a filled tonal pill with a check mark and a strike-through. The group sweeps in accent colour.
- **Solved:** all three words are found. The note line clears, the result line reads "All three original words discovered. Well done.", the "Shore cleared" stamp sits on the board and the board celebrates.

## 7. Motion system

Shared timings come from `scripts/motion.gd`, copied unchanged from the store template.

| Name | Trigger | Duration ms | Easing | Property |
| --- | --- | --- | --- | --- |
| press | tap any cell | 90 | back, ease-out | `offset_transform_scale` |
| pop | a word is found (both endpoints) | 180 | back, ease-out | `offset_transform_scale` |
| shake | invalid endpoints | 260 | sine, ease-in-out | `offset_transform_position` |
| sweep | a word's cells, and all cells on solve | 35 stagger / 260 | sine / back | scale and `self_modulate` |
| intro | level load or restart | 16 stagger / 220 | back / cubic | scale, position, `modulate:a` |
| slide | next or previous puzzle | 280 | cubic, ease-out | position and `modulate:a` on the board |
| celebrate | solved | ≤ 1100 | cubic, ease-out | pieces of `#F2C97D`, `#A7E8C4`, `#0F3F4C` (≤ 22 pieces) |
| capsule grow | a word is found | 260 | cubic, ease-out | capsule tip position |
| stamp | the board is solved | 320 | back, ease-out | rotation -14° → -6°, scale 1.25 → 1, `modulate:a` 0 → 1 |
| help sheet | "?" opens the sheet | 180 | linear | `modulate:a` |

**Signature moment:** the capsule grows from the first letter to the last, then the word's cells sweep in sand. Solve adds a short burst of tiles from the board centre.

## 8. Reduced motion

Every motion becomes instant: cells rest at once, the capsule appears complete, the stamp sits at rest, the help sheet appears at once, and no shake, slide, sweep or celebration runs. The celebration is omitted entirely. Nothing flashes. The setting is read on launch from `user://settings.json` and saved when toggled.

## 9. Haptics, accessibility and icon

- **Haptics:** light patterns for tap, place, mistakes and solve, each switchable with Vibration; see § Sound and haptics.
- **Sound:** none.
- **Accessibility checklist:** every cell has an accessible name with row, column, letter and found state; targets are at least 48 px; text is at least 16 px; contrast ratios are listed above; state uses text and shape as well as colour; reduce motion is a visible toggle; no timers.
- **Icon:** v2 (2026-12-13), sea-smoothed blank tiles on a teal shore with a sand-gold capsule along the diagonal and an aqua tide line, generated with Codex image_gen and applied by `tools/brand/brand_kit.py` (log: `store/assets/word-search-shores/concepts/LOG.md`). It replaces v1, whose capsule spelled "SEAW".
- **Screenshots:** five store captures from the real build (`qa_mode`: mid, hint, help, solved, daily) in `store/assets/word-search-shores/v1/screenshots/`, framed by `tools/brand/store_shots.py`. Real-phone captures are still to be taken.

## 10. QA checklist

1. Every grid cell is visible and on the board after the intro settles (`tests/test_motion.gd`).
2. Reduced motion leaves no tween running; normal motion returns every cell to rest within 0.9 s.
3. The capsule grows from first letter to last in 260 ms and stays drawn after a restart clears it.
4. Found words show a strike-through and a check mark in the word list.
5. Letters remain readable at 414 × 896 and the column scrolls without clipping.
6. Undo removes the last capsule and its word state; Restart clears every capsule.
7. Each rules, progress and scene test still passes headless with no `SCRIPT ERROR`, `Parse Error` or `ERROR:` lines.
8. On a real iPhone and Android device: confirm the capsule reads clearly outdoors and at 200% system text.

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

Word Search Shores gives an adult who likes calm word puzzles three words to find on a shore of letters, with no timer and a clear rule that never changes, for adults 40+ (primary band to test: 50–64, unverified).

## Core loop

```
read the board: a 6 x 6 grid and three listed words
        |
        v
decide: which first letter starts a straight line (across, down or diagonal) that spells a word still to find?
        |
        v
act: tap a first letter, then its last letter; or Hint, Undo, Restart
        |
        v
feedback: a wrong pair shakes and the note names the problem; a first letter shows a ring
          and its row and column; a found word becomes a sand capsule, a struck-through chip
        |
        v
solve: all three words found  -->  sweep, celebration, "Solved with N hints" if hints were used
        |
        v
next: Next puzzle (journey), or Today's board (one shared board a day)
```

## Level plan

180 authored 6 × 6 boards, read from `scripts/level_factory.gd`, generated and verified by `tools/levelgen/word-search-shores.py`. The rule (a straight line, read either way) never changes, and each board has exactly one placement of each word (checked by `tests/test_levels.gd`). Lengths and directions are read from the level data.

**Ideas.** An idea is one thing a board can add to the core rule. Board 1 uses only `across` (3-letter words in straight rows, no crossings). Every later idea first appears on its intro board, and no board introduces more than one. `scripts/level_plan.gd` reads each board's idea tags from its data, and `tests/test_level_plan.gd` checks the schedule (one new idea per board, gaps of at most 12, the last new idea at board 168 or later, every idea named). The generator uses the same rules. Seventeen ideas are in use.

**Not used:** four target words (the rule and the UI fix three words per board) and a 7 × 7 grid (at 375 pt wide the cells would be 43 pt, under the 44 pt minimum).

| Board | Idea introduced | Board | Idea introduced |
| --- | --- | --- | --- |
| 1 | across (core rule) | 90 | a word through the centre |
| 2 | down | 101 | diagonal up-right |
| 13 | four-letter words | 112 | a word in a corner |
| 24 | words read right to left | 123 | six-letter words |
| 35 | two words cross | 134 | diagonal down-left |
| 46 | words read bottom to top | 145 | a crossing at a word's end |
| 57 | diagonal down-right | 156 | diagonal up-left |
| 68 | five-letter words | 168 | two crossings on one board |
| 79 | a word on the outer edge | | |

Intro boards are 1 apart at the start (boards 1 and 2), then 11 or 12 apart, so the gap never exceeds 12. Each idea then appears again on the next boards and is mixed with earlier ideas. Board 90 is both a breather and the centre intro (its breather rule still holds).

**Difficulty score** (`board_score()` in the generator, `_score()` in `tests/test_breathers.gd`). For each of the three words: direction (across 1, down 2, diagonal 3), plus 2 if the word reads backwards (leftwards or upwards), plus 6 minus its length. Then one point for each cell that two words share. The score is read from the reference paths, so it needs no search. It is a counting score, not a measure taken in play.

**Order and breathers.** Boards are drawn in order with a fixed seed. Non-breather boards 2 to 90 score at least 13 (each needs a direction word beyond across), and non-breather boards 91 to 180 score at least 6. Breathers sit at 9, 18, …, 180 (20 boards). They use the longest allowed words, or three-letter words when the longer ones would break an earlier idea rule. Each breather scores below the mean of the four boards before it and below the board after it (the last breather has no board after). Breather scores: 12 for boards 9 to 99, 6 for 108 and 117, and 3 for 126 to 180. `tests/test_breathers.gd` checks this and that board 1 is among the three easiest of boards 1–20 (score 12).

- **Scores are not monotonic.** Short words add more to the score (the 6 minus length term), so the proxy rates short words as harder. Across-only boards score 12 at the start and the longer words lower the score later on. This is the score the breather rule was written against, so it is kept.
- **Names:** 180 names (20 per theme, nine themes), all distinct (checked by `tests/test_levels.gd`), drawn from kitchen, garden, weather, travel, music, sea, home, animals and stars (Pantry Shelf, Tide Pool, Night Sky).
- **Vocabulary:** every target word is everyday English, 3 to 6 letters, used on at most three boards, and no straight reading on any board is on the blocklist (`tests/test_word_content.gd`).

## Content runway

Estimates only; no solve time has been measured in play. Estimates are set by the longest word on a board: 3–4 letters about 2.5 minutes a board, 5 letters about 3.5 minutes, 6 letters about 4.5 minutes.

| Boards by longest word | Boards | Subtotal |
| --- | --- | --- |
| 3–4 letters (2.5 min) | 84 | 210 min |
| 5 letters (3.5 min) | 61 | 213.5 min |
| 6 letters (4.5 min) | 35 | 157.5 min |
| **Total** | **180** | **581 min = 9.7 hours** |

The checklist target (L7) is about 600 minutes (10 hours) for a player who plays 15 minutes a day. **The runway is about 19 minutes short** on these estimates (3%). At 15 minutes a day, the 180 boards last about 39 days. Today's board draws from the same 180, so it adds no new content.

**Content pipeline (L8).** `python3 tools/levelgen/word-search-shores.py --fresh SEED [--count 20] [--out PATH]` makes new boards with the same builder and checks as the shipped set: one straight match per word, the offensive-reading blocklist, the three-uses cap counted across shipped and fresh boards, and no board or word set repeated. Fresh boards are written only to `--out` (never to `games/`), and the shipped file is not changed. The run ends with a line such as `FRESH word-search-shores seed=424242 made=20 verified=20 shipped_duplicates=0 seconds=0.1`; the exit code is 0 only when made equals verified equals the count. Fresh boards use boards 181 to 189 of the difficulty rules (no breather, no idea schedule). Their names are recombined from existing title words, so a naming pass is needed before any are shipped. The default generator run is unchanged.

## Hints, daily board and badges

- **Hint:** two presses on the same board (`scripts/hints.gd`, `scripts/hint_log.gd`). The first press shows where to look: the straight line through the shortest word still to find, or a pointer at a first letter that starts no remaining word. The second press, with the board unchanged, marks that one word found through the normal undoable move. The help sheet's "Why?" explains the last hint in one sentence (`Hints.why()`). Hints are unlimited and not scored. Reveals are counted per board on the device and shown in the solve message ("Solved with N hints."). Known gap: Undo after the completing move leaves the next board unlocked.
- **Today's board:** `Daily.index_for(Daily.today(), 180)` picks one of the 180 boards for the local date (`scripts/daily.gd`). Pressing the button copies the journey state, plays the daily board in that copy, and saves only the journey. The button then reads "Back to my boards". A daily solve calls `Daily.record_solve`, which counts a streak that forgives one missed day; `Daily.status_text` shows the solved state and any streak of two or more days. A daily board never unlocks journey boards, and its hints use the key `Daily.level_key(today)`.
- **Badges:** a journey solve calls `Milestones.record(level index, 180)` (`scripts/milestones.gd`). Badges are First Ten (10 boards), Quarter Hundred (25), Half Hundred (50) and Every Board (all 180). A daily solve is never counted toward badges. The badge line and next-goal line sit under the shore heading (for example "9 more boards to the First Ten badge.").

## Events

The game collects no game-specific event-funnel analytics. No user content is sent from the device. Store reports provide installs, crashes and any retention totals they expose; shared first-party telemetry provides monthly active device counts.

| Event | Where it happens in code |
| --- | --- |
| First launch | `_ready()` loads progress; no saved file means `Progress.fresh()`. Not recorded. |
| Level start | `_load_level()`, which also runs for Next, Previous, Today's board and Back to my boards. |
| Level solve | `_mark_found()` detects the completing word and calls `_on_solved()`. Journey solve: `Milestones.record`. Daily solve: `Daily.record_solve`. |
| Level quit | No hook. The game saves after every move in `_save()`, but has no quit handler, so quitting is not an event. |
| Hint | `_hint()`: nudge and reveal are returned by `HintLog.step()`. |
| Daily play | `_enter_daily()` starts today's board; `_on_solved()` in the daily branch records the solve. |
