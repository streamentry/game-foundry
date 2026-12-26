# Word Ladder Lane — design system v0.4 (1.1.0)

> **Telemetry:** Configured native releases send minimal first-party usage statistics (such as app opens, sessions and active days) to count monthly active installs (a proxy for MAU). Collection is on by default with a Settings off switch; builds without telemetry configuration, Web exports and forks send nothing. No user content is sent. See [Game Foundry telemetry policy](../../docs/TELEMETRY.md).

## 0. Decision: the player makes the word (2026-12-26)

Apple rejected 1.0.0 (4) under Guideline 4.3(a) on 2026-12-16 because it was similar to other apps we had submitted. The new art of 2026-12-24 did not change the play, and the play was that of our own Word Square Studio: tap a word card to fill the next row of tiles. The owner chose on 2026-12-26: "Change the play".

**The new play.** The current word stands on a rung. Tap one of its letters, turn the cart wheel at the foot of the screen to another letter, press the hub. A real word climbs one rung; anything else stays where it is, with one line that says why. No candidate word is shown anywhere: the player *finds* the word instead of *recognising* it.

**What this changes in the rules**

| | 1.0 | 1.1 |
| --- | --- | --- |
| Next word | one of 4 to 9 word cards | any of the 2,459 words in the game |
| Routes | one | every route that fits the rungs |
| Budget | exactly the shortest route | the shortest route plus two rungs |
| Wrong turn | a dead-end card | a detour you may still climb out of |
| Progress | "n of m moves used" | where you stand on the ladder |

**Letter entry, and why a wheel.** Letter entry in our other word games: Codeword Press and Acrostic Notes use an A to Z key grid, Vowel Garden five vowel keys, Daily Fill-In and Word Square Studio word cards, Word Search Shores a drag over a letter grid. A QWERTY or A to Z grid would only move the resemblance. A round wheel fits one thumb, has large targets, belongs to a country lane, and no other game of ours has one. Because it starts at the letter that is already on the rung, a near letter is one tap away and a far one is a short spin.

**Alternatives dropped:** the phone's own keyboard (covers the ladder, differs per phone, autocorrects); a slot reel on every tile (four small targets, easy to turn the wrong one); dragging letters from a tray (shows candidates, which is what we are leaving).

**Falsification:** if first-time players do not turn the wheel within 30 seconds on ladder 1, or finish fewer ladders than with cards, the wheel is wrong. **Not checked:** no player has tried it.

## 1. Positioning & emotional promise

A warm, unhurried word puzzle for competent adults: each rung is a small change you thought of yourself, and the ladder shows how far you have come. The promise is "one letter at a time, and you can always step back." Nothing here claims to train memory or health.

**Three adjectives:** warm · wooden · legible.

**Signature interaction:** the wheel ticks from letter to letter while the letter on the rung changes with it, live. Press the hub and the word climbs.

## 2. Look and color tokens

**A country lane as a folk-art print.** The ladder leans on a green hill below a red-roofed cottage. Reaching the goal turns the picture to golden evening with the cottage lit. The art is original, made for this game with Codex's built-in image generation on 2026-12-24; sources in [assets/art/SOURCES.md](assets/art/SOURCES.md). The wheel, the ladder and its planks are drawn in code.

| Token | Hex | Use |
| --- | --- | --- |
| `sky` | `#F6E8CB` | Cream sky behind the title |
| `ground` | `#173526` | Page below the picture |
| `surface` | `#FFF8E8` | Letter plates, text on the page |
| `surface_alt` | `#DDE6CF` | Supporting text on the page |
| `ink` | `#183626` | Letters and title |
| `changed` | `#B5341F` | Poppy red plate for the letter that changed |
| `accent` | `#EDB93F` | Mustard: the hub, the chosen tile, a reached goal, focus ring |
| `rail` / `sign` | `#9A5F2C` / `#5B3413` | Rails, wheel rim / planks, goal board |
| `tool` | `#24503A` | Undo and Hint |

`tests/test_contrast.gd` checks every visible text on the play screen, the solved screen and both sheets.

**State is never color-only.** The chosen tile is raised, outlined and has a pointer under it; a changed letter is a dark plate with a light line; a free rung is a thin bare bar; a climbed rung is a plank with a word; a goal letter that already matches sits on a light plate and the others are bare; a reached goal changes its flag to a tick.

## 3. Typography scale

IBM Plex Serif Bold for the title and all puzzle letters; Nunito (weight 600, 800 for buttons) for the rest. Both OFL, in `fonts/`.

| Role | Size |
| --- | --- |
| Letters on the current rung | 36 |
| Goal letters | 26 |
| Letters on the wheel | 24 |
| Title | 24 |
| Climbed words | 21 |
| Hub, way on | 20 |
| Everything else | 16 to 18 |

## 4. Layout

One fixed screen, nothing scrolls during play, from 360 × 592 points (measured in `tests/test_fit.gd`) up to a tablet. A tall window shows half of the wheel with Climb as its hub; a short one keeps the arc of letters and gives the ladder the rest. Where wide words on Undo and Hint would cover the outermost letters, the arc shows seven letters instead of nine. The design canvas is 375 × 640. From top to bottom:

1. **Title** "Ladder 12", with Menu and "?" on the right.
2. **The hill with the ladder.** The goal board hangs at the top. Below it one bare rung for every step still free, then the current word on four large tiles, then a plank for each word already climbed, down to START at the foot. This *is* the progress display; there is no count.
3. **One line** of status, empty when there is nothing to say.
4. **The wheel.** Nine letters stand on the arc, the chosen one at the top. Undo and Hint sit left and right of the hub, inside the wheel.

After a win the wheel gives way to the route, one line about it and the way on. Chapter, badges, the lane map, today's board, starting again, language, privacy policy, help and all switches live in the Menu. Back goes one page back; so does Android's Back, which leaves the game only from the ladder itself.

The ladder has `limit` + 1 places (4 to 9). They share the height that is left; letters never shrink.

## 5. Input

- **Touch:** tap a letter tile; tap a letter on the wheel or drag the rim; press the hub.
- **Hardware keyboard:** Left and Right choose a tile, a letter key sets the letter, Enter climbs, Backspace undoes, Escape closes a sheet.
- **Screen reader and focus:** tiles, the letters on the arc, hub, Undo and Hint are real buttons with names ("Letter 2 of 4: O"). Moving to the end of the arc turns the wheel. The status line is announced when it changes. Not tried with VoiceOver or TalkBack.

## 6. Rules

- A step changes exactly one letter of the current word and must be in the word list. A word stands on a ladder once.
- The ladder is done the moment the goal is reached, on any rung.
- **Undo** takes back exactly the last climb, or a "Start again". A letter that is only being tried is dropped first.
- **Hint** comes in two presses. First: which letter to change; the tile is chosen for you. Second: the letter; the wheel turns to it and the player presses the hub. Both come from a search from the *current* word over the words not yet used. When the goal is out of reach of the rungs left, Hint says how many steps to go back instead, so no position is a trap.
- Hints are free, unlimited and never scored; second presses are counted and named after the win.

## 7. Word list

2,459 four-letter words in `scripts/word_list.gd`, made by `tools/build_content.py` from the lists in `tools/`:

| List | Words | Use |
| --- | --- | --- |
| `words_everyday.txt` | 564 | START, GOAL and steps |
| `words_common.txt` | 664 | steps; with the everyday words they make every stored route |
| `words_more.txt` | 1,231 | accepted steps; a hint uses one only when no known word is as short |

**Source and rights:** written by hand for this game by this studio. The first two are the word pool of 1.0 (`tools/levelgen/word-ladder-lane.py`); the third was written on 2026-12-26 and got 171 more words on 2026-12-27 after a second reading of everyday and modern words (AKIN, UNTO, VIBE, WIFI). NUDE, LUST, DOPE and DRUG are left out and WINE is never a START or GOAL, so that "no" is a plain answer on the age-rating forms. No dictionary file was copied. Spellings were compared with the public-domain `web2` list that macOS carries (Webster 1934, copyright lapsed); words it lacks, such as BLOG or TACO, were read one by one. `words_blocked.txt` names offensive words that must never ship; `tests/test_word_list.gd` holds the lists apart. American and common British spellings are both accepted. A real word can still be missing; the game then says "not in this game's word list", never "not a word".

## 8. Ladders

200 ladders in `scripts/level_factory.gd`. `par` is the shortest route over **every** accepted word, so nobody can find a shorter one; `limit` = `par` + 2. Each START and GOAL is an everyday word used once in the whole journey.

| Ladders | Shortest route | Rungs |
| --- | --- | --- |
| 1 to 4 | 2 | 4 |
| 5 to 45 | 3 | 5 |
| 46 to 105 | 4 | 6 |
| 106 to 160 | 5 | 7 |
| 161 to 200 | 6 | 8 |

Every ninth ladder is a breather, one step shorter. Inside a band the order follows the number of shortest routes (more is easier) and the letters that must change twice (harder). This order is computed, not measured with players. `tests/test_solver.gd` proves with a second, independently written search that every ladder has exactly this shortest route and that following hints from the start solves it.

**Content runway:** at an unmeasured 2.5 minutes a ladder, about 8 hours.

Chapters: `scripts/chapters.gd`, 20 chapters of ten, "Cart Track" to "Dawn Ridge", shown in the Menu.

## 8a. The lane map

"All ladders" in the Menu: 200 stepping stones on one winding path, a signpost for each chapter, opened at the ladder being played. A stone is dark (not open yet), green (open), cream with a tick (climbed) or cream with a star (climbed in the fewest steps). The star is only ever a find: nothing says it is missing, and it counts for nothing else. `best_climbs.gd` keeps the fewest steps in `user://best_climbs.json`; a ladder climbed in 1.0 has its tick and no star, because its words were different.

## 8b. Languages

Everything but the puzzle words comes in 37 languages: 36 machine drafts, **native review pending**. The device's language is used until the player picks one. The ladder and the wheel read left to right in every language; the pages, the title and the buttons in the header mirror. Letters missing from Nunito and IBM Plex Serif come from Manrope (Greek), bundled Noto Sans SC/TC subsets (Chinese) or the device. When a new string is added: `tools/i18n_extract.py --write`, translate `i18n/ui/*.json`, `tools/i18n_build.py`, `tools/make_cjk_fonts.py`.

## 9. Saves

`user://word_ladder_lane_v1.json` keeps its name; its content is version 2: ladder number, unlocked ladders, the words climbed, and one parked climb: a ladder left half way is still half way when the player comes back. A version 1 save (word cards) keeps its ladder number, unlocked ladders and badges; its half-finished board cannot be read as a ladder of words and starts fresh. A damaged climb is dropped without losing the journey. `tests/test_progress.gd` covers both.

## 10. Motion, sound, reduced motion

| Name | Trigger | Duration ms |
| --- | --- | --- |
| tick | each letter the wheel passes | sound only |
| settle | wheel released or letter tapped | up to 260, cubic out |
| climb | a word is accepted: the rung rises one place, its tiles pop | 220, back out |
| shake | a word is refused | 260 |
| sweep, celebrate | the goal is reached: planks glow from START up, then 22 soft pieces | up to 1100 |
| slide | next or earlier ladder | 280 |

Game state changes before any tween. With "Reduce motion" on every effect jumps to its end. Sounds are CC0 clips from Kenney, exact files in `assets/sfx/sources.json`; Sound and Vibration have their own switches. Nothing plays before the first touch.

## 11. First ladder

Three lines, each cleared by the act it teaches: "Tap the letter you want to change." → "Turn the wheel to a new letter." → "Press Climb." After the first climb: "One letter a step, up to GLUE." Gone for good after the first win. Players who come from 1.0 see it once too, because the play is new.

## 12. Help

"?" opens the rules in three drawn steps, a key to every mark on the ladder, and "Why?" for the last hint.

## 13. Today's board and badges

Today's board is the ladder `Daily.index_for(date)` for everyone; it changes neither the journey nor the badges and survives closing the app. Badges at 10, 25, 50 and 200 first wins are never lost. A streak forgives one missed day.

## 14. Return nudges and rating request

- **Rating:** the store's own request, through the shared kit: after three finished ladders on three different days, four quiet seconds after a win, at most once per release and 120 days.
- **Return nudges: not built.** The shared kit has the scheduling rules but no native part that can send a notification, and no game of ours has one yet.

## 15. Distinct from our other word games

| Game | Play | Input |
| --- | --- | --- |
| **Word Ladder Lane** | change one letter of the word you stand on, climb | wheel and hub |
| Word Square Studio | fill the rows of a square that reads both ways | word cards |
| Vowel Garden | put the missing vowels back into phrases | five vowel keys |
| Codeword Press, Acrostic Notes | work out which letter a number or clue stands for | A to Z key grid |
| Daily Fill-In | fit given words into a crossword frame | word cards |
| Word Search Shores | find words in a letter grid | drag |
