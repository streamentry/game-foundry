# Erne Spotter — design brief

Store name **Crosswordese: Erne Spotter**; bundle and package `com.streamentry.ernespotter`; version 1.0.0, build 1. Idea IR-273 (Crosswordese Speed Drill), rank 96 of the queue. **Demand not validated. Age fit not validated.**

Skills: none of the packaged game skills was loaded for this build; the repo's briefs and the shared gates were used.

## Brief
- **Player and job.** An adult of 40 or older who solves English crosswords and keeps being stopped by the same short words (ERNE, ETUI, ADIT, OLIO). They want to learn those words a few minutes at a time.
- **Search phrase.** "crosswordese" (US, en-US). Search volume: unknown.
- **Desk screen, Apple US, 2027-01-02** (Apple's public search API and review feed; nothing installed or played). "crosswordese" returns big crossword games and **no app that teaches these words**: nobody serves the phrase in the store, which may also mean few people type it there. What a solver would use instead:

| Alternative | Ratings, average (US) | What it offers |
|---|---|---|
| [NYT Games](https://apps.apple.com/us/app/id307569751) (6.53.0, 2026-12-22) | 307,785 at 4.8 | the daily crossword; you meet the words by solving |
| [Crossword Puzzle Redstone](https://apps.apple.com/us/app/id957848865) (1.7.7, 2026-11-13) | 117,179 at 4.8 | many free crosswords |
| [Crosswords With Friends](https://apps.apple.com/us/app/id1184083151) (2026-12-01) | 62,917 at 4.5 | daily themed puzzles |
| [Crossword - by puzzling.com](https://apps.apple.com/us/app/id859866568) (5.0.2, 2026-12-08) | 43,635 at 4.5 | offline crossword packs |
| Web lists of crosswordese, and flashcard apps | — | a list to read, or a deck to type in yourself |

All free to download. Grossing rank, downloads and prices inside the apps: unknown.
- **Complaint, and how weak it is.** In the newest reviews of three of these apps (puzzling.com 100 from 2021 to 2026, NYT Games 50 from December 2026, Crosswords With Friends 50 from mid 2026), the 1 to 3 star reviews are about crashes, advertisements and payments. Obscure answers are mentioned a handful of times ("Using obscure TV show actors as clues is frustrating", NYT Games, 2026-12-30). **No recurring complaint about crosswordese was found.** The need rests on the common idea among solvers that these words must be learned, which this study did not measure.
- **Our measurable advantage (hypothesis, untested).** None of the crossword apps above lets a solver practise the recurring words: to meet ETUI again one waits for a puzzle to use it. Here a word that was wrong or peeked at is offered again within a few corners (`tests/test_spotter.gd`), and every word has an original clue and stays in a field guide. Against a web list: the word is recalled and typed, not read.
- **Where we trail.** 378 words is a fraction of what crosswords use. One clue a word, so a player can learn our clue rather than the word; real puzzles clue them many ways. No real crossword, no themes, no daily puzzle. No ratings, installs or player evidence.
- **Stop condition.** Fewer than 30 first downloads 30 days after going live on a store: do not expand it.
- **Standalone or suite.** No sibling drills words or spaces repetition. The word games (Daily Fill-In, Codeword Press, Vowel Garden, Word Square Studio, Word Search Shores) have other jobs: solving, finding, ciphering. **Codeword Press is the nearest on screen:** it too has crossed squares over a seven-column alphabet, and the independent review judged that the closest risk. The vowels were therefore given a tinted row of their own with the two tools, which its keyboard does not have; that change was not reviewed again. It shares the kits (display, feedback, telemetry, review, languages), so an Apple 4.3(a) rejection remains possible.
- **Passed over in the queue.** 97 is a mode of Checkers Porch; 98 (charades) needs a phone's tilt sensor, which cannot be judged here, and is a party game; 99 (Morse) faces Morse Mania at 4.9 from 8,584 ratings and several new entrants, with no advantage in sight. Rank 96 comes first and was taken.

## Design thesis
**A field guide for words.** These words are the regular visitors of the crossword; the player spots them the way a birdwatcher does, with the sea eagle whose name every solver learns first.

**Signature moment:** the corner closes and the erne crosses the screen, then each word is entered with its mark: spotted, or back soon.

**Unconventional choice:** the spacing is counted in finished corners, not days. Nothing is lost by a week away, no clock can be missed and there is no streak.

**Layout with name and colour hidden:** a small open crossing of squares on a plain ground (no black squares, no numbers), one clue between two arrows, and a vowel row set apart above the consonants. Crossed squares and a letter keyboard are common; this is not a layout nobody else has.

## Brand art
Icon, Play feature graphic and App Store banners share one painted sea eagle (Codex built-in image generation, no personal data, prompts beside the sources in `store/assets/erne-spotter/`), engraved and risograph in the game's palette. Letter squares on them are drawn by code in Bitter. `tools/make_icons.py` rebuilds the icons; `app-store-banners/src/compose.py` the banners.

## Rules
1. A corner is about six words crossed like a small crossword, at most 7 by 7, built by `scripts/grid.gd`: every run of letters is one of its words.
2. A word is found when it is full and right. A full wrong word is marked and may be changed.
3. The eye shows one letter.
4. Judging (`scripts/corner.gd`): with a peek or a wrong fill the word was **missed**; without help and with at least half its letters typed while it was in hand it was **clean**; otherwise its crossings did the work and it counts neither way.
5. Spacing (`scripts/spotter.gd`): clean words wait 3, 10, 30 and then 90 corners; missed words are due again 2 corners later; a new word is offered in most corners, every third one while a dozen or more reviews wait. "Known" means three clean finds in a row from the start of the ladder.

## Play screen
- Top: the field guide (book), "Corner N" with one dot a word, and "?".
- The corner, as large as the room allows (squares of 44 to 68 points on a new corner).
- The clue on its own card (Bitter 22, never more than three lines) between two arrows, and one line above it: letters and habitat, or what just happened.
- The keys, seven across so that each is a full 44 points (ten across is not): the vowels A E I O U on their own tinted row with erase and the eye, because crossword fill is full of vowels, then the 21 consonants in alphabetical rows. Left to right in every language, Arabic and Hebrew included.
- Text budget: corner number, one line, one clue. No rule text after the first corner has begun.

## Look
- **Type:** Bitter for the squares, keys and headings; Source Sans 3 for everything read. No other game in the repo has this pair. Both SIL OFL.
- **Palette (day):** sea fog `#e4ecee`, chalk squares, slate ink `#12242e` (13.3:1 on fog), ochre for the word in hand `#ffe7ad` and beak yellow `#f4b93a` for the square in hand (ink on it 9.0:1), lichen `#cfe3d6` for found words, deep sea `#1f5168` for the main button (white on it 8.6:1).
- **Night:** deep water `#0d1a21`, ink `#eef4f5` (15.9:1); the same yellow for the square in hand.
- **Marks, never colour alone:** found = a line under the letter; peeked = a small eye in the corner; wrong = a stroke across the corner; in hand = a thick frame.
- **Motion:** one glide of the erne, about 1.2 s; none with Reduce motion.
- **Sound:** the shared kit's tap, place, page, chime, solve, error; can be switched off.
- **Copy voice:** a patient birdwatcher's notes. Short, exact, never pushing.

## Content
378 words in ten habitats (wild things, kitchen and table, shore and sea, old words, on the map, music and page, green things, bits and pieces, myths, small talk), in three tiers by how often they are met (the tiers are the builder's judgement, not a count of published puzzles). Every clue and field note was written for this game. Words and clues are English; the menus are in 36 languages (35 machine drafts, native review pending).

## Independent review, 2027-01-02
A separate reviewer fact-checked all 378 rows, ran 12,000 random actions and 700 damaged notebooks, and compared the code with the sibling games. No crash or script error in play. Fixed, each with a check in `tests/test_review_fixes.gd` or the word list: a word was filed as missed for a neighbour's wrong letter; a double tap on Language switched the interface to Greek; a peek showed the whole answer under "Why?"; "Next corner" was below the fold; a backup replaced the notebook in one press and an empty one was accepted; a keyboard user could be left with no way on; a damaged notebook was written over; early "filler" reviews moved words up; two broken clues (EXE, URAL) and some thirty others where another word fitted as well or a clue or note was loose.

Not changed: book, erase and eye have no words beside them (the help sheet now names each); the keys are not QWERTY; one clue a word. **The fixes were not reviewed again.**

## Return nudges
Triggered only by real state: a word that is due. The line carries that word's clue and letter count, so the notification is itself a small puzzle ("Still on your list: Small case for needles (4)."). At least 20 lines, written by hand in English; translations are machine drafts. Caps, quiet hours and consent are the kit's (`nudge_scheduler.gd`). The store builds have no native notification bridge yet, so nothing is asked or sent and Settings shows no reminder switch.

## Known limits
See the run log `docs/game-improve-runs/20270102-1447-erne-spotter.md`.
