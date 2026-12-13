# Top 20 offline games to build for 1,000 MAU each from store search · 2026-12-13

**Question (founder):** which 20 offline-first games give each title the best chance of reaching 1,000 MAU from App Store / Google Play search alone?

**Answer in one line:** build **classic card, board and dice games** that people already search for by name. Use one shared engine per family, title each game with its exact search name plus "Offline", and leave our niche logic-puzzle catalog as it is. The search data shows that niche puzzles cannot reach 1,000 MAU each.

Status: **hypothesis**. Nothing here measures installs, MAU or retention. Age fit for 40+ is not validated.

## Evidence and method

| Source | Read on | What it gives | Limits |
|---|---|---|---|
| Appfigures Keyword Inspector (trial, US iPhone), in the founder's Chrome | 2026-12-13 | Apple Search Ads popularity / competitiveness: **cribbage 56 / 59, freecell 51 / 64** | The trial allows about 10 keyword searches a day. The other 8 searches ran, but their numbers were redacted by the browser tool and lost. All other popularity values are **unknown**. |
| iTunes Search API, `country=us`, top 10 per term | 2026-12-13 | Who ranks, each app's rating count, age and last update | Approximates App Store search order. It is not a rank tracker. |
| Apple search-hints endpoint (US storefront) | 2026-12-13 | Autocomplete phrases people type | Has no volume figures |

The raw data for 115 terms is in [offline-aso-keyword-scan-2026-12-13.csv](offline-aso-keyword-scan-2026-12-13.csv).

Two numbers are derived per term:

- **Demand proxy:** the summed ratings per year of the top-10 apps whose title contains the term. A rating comes from roughly 1 in 50–100 installs, so 10,000 ratings/yr ≈ 0.5–1M installs/yr across those apps. This is an order of magnitude, not a forecast.
- **Openness:** how many of the top-10 slots are held by apps with fewer than 1,000 ratings, or by apps not updated in 18 months.

**Reaching 1,000 MAU** needs about 2–3K installs a month (assumes 35–50% of a month's installs are active that month; to be replaced with our own data). Capturing a few percent of a family's search flow at top-10 rank gets there only if the family's demand proxy is about **10K ratings/yr or higher**.

### What the data says

1. **The "X offline" lever is real.** For exact-match "offline" searches, Apple ranks a title match very high even with almost no ratings:
   - `euchre offline`: #2 "Euchre Offline" has 1 rating.
   - `cribbage offline`: #2 "Cribbage Offline" has 5 ratings.
   - `spades offline`: #1 "Spades - Offline" has 1,344 ratings and #2 has 34.
   - `backgammon offline`: #1 "Backgammon - Offline" has 423 ratings, and #5 and #6 have 14 and 0.

   Autocomplete offers "X offline" for spades, euchre, cribbage, gin rummy, backgammon, mahjong and minesweeper.
2. **Our niche logic catalog cannot reach 1,000 MAU per title from search.** The demand proxy for every top 10 combined is:
   - star battle: 381 ratings/yr
   - futoshiki: 142
   - hashi: 91
   - slitherlink: 48
   - nurikabe: 45
   - akari: 21
   - kakuro: 546

   That is 20–200× below the line. Every slot is "open" because nobody searches these names. This matches the fewer than 20 monthly active devices we observed across the Play catalog on 2026-12-12.
3. **Head terms are closed.** Solitaire, mahjong solitaire, jigsaw, word search, block puzzle and match 3 each have 0 weak apps in the top 10, with leaders at 1–3M ratings. Ranking there would need ratings velocity we don't have.
4. **The sweet spot is classic, named card, board and dice games.** These have a demand proxy of 10K–200K ratings/yr, stale or tiny apps in the top 10, and autocomplete for "offline" or "no ads". The 1–3★ reviews we read on 2026-12-12/13 mostly complain about ads (for example, 41 of 128 low-star reviews for the checkers two-player top 10).

## The 20 picks

"Engine" means the shared rules core, so each next title in a family costs much less. Status **New** = not in `games/`. **Retarget** = an existing game whose listing and title should move to the keyword shown.

| # | Game | Status | Engine | Demand proxy (ratings/yr) | Opening in the top 10 (2026-12-13) | Lead keyword(s) |
|---|---|---|---|---|---|---|
| 1 | **Spades** vs computer | New | trick-taking | 210K | `spades offline`: #1 has 1,344 ratings, #2 34, #4 344, #9 25; 4 apps stale | spades offline, spades no ads |
| 2 | **Hearts** | New | trick-taking | 53K | Hearts: No Ads #8 (228); Hearts Card Classic stale 3 yrs | hearts card game, hearts no ads |
| 3 | **Gin Rummy** | New | rummy | 100K | #2 "Gin Rummy" (155K) not updated in 4.8 yrs; 5 of 10 stale >1 yr | gin rummy offline, gin rummy no ads |
| 4 | **Euchre** | New | trick-taking | 37K | `euchre offline`: #2 has 1 rating, #6 0, #8 1 | euchre offline, euchre no ads |
| 5 | **Backgammon** | New | board + dice | 54K | `backgammon offline`: #1 423, #5 14, #6 0, #8 1 | backgammon offline |
| 6 | **FreeCell** | New | solitaire | 55K (Appfigures popularity 51, competitiveness 64) | "FreeCell Ad-Free" #6 with 48 ratings; 3 stale | freecell, freecell no ads |
| 7 | **Dominoes** vs computer | New | board | 78K (excluding Domino's Pizza) | "DR Dominoes" #7 with 155 ratings; #9 stale 3 yrs | dominoes offline, dominoes game |
| 8 | **Cribbage Table** | Retarget | card | 20K (Appfigures popularity **56**, competitiveness 59) | `cribbage offline`: #2 has 5 ratings, #3 486, #10 2; #1 stale 3.1 yrs | cribbage offline, cribbage no ads |
| 9 | **Killer Sudoku** | New | number | 39K | #6 "Killer Sudoku - No Ads" has 5 ratings; #8 has 192 | killer sudoku, killer sudoku no ads |
| 10 | **Ten Pair / Number Match** | New | number | 133K (number match) | `ten pair`: 6 of 10 under 1,000 ratings; #1 not updated in 5 yrs | ten pair, number match no ads |
| 11 | **TriPeaks** | New | solitaire | 59K | #6 has 405 ratings, #8 1; two stale | tripeaks solitaire |
| 12 | **Yatzy Veranda** | Retarget | dice | 52K | no weak slot on `yatzy`; aim for `yatzy offline` and `dice game offline` | yatzy offline |
| 13 | **Minesweeper** | New | grid | 12K | #4 has 20 ratings, #6 111, #7 32; #2 and #5 stale 3–5 yrs | minesweeper no guessing, minesweeper offline |
| 14 | **Canasta (with Hand and Foot)** | New | rummy | 13K | "Real Canasta" stale 4.5 yrs; "canasta hand and foot" in autocomplete | canasta offline, hand and foot |
| 15 | **Farkle Table** | Retarget | dice | 30K | 4 of 10 stale (#2 not updated in 11 yrs); #8 219, #9 133 | farkle offline, farkle dice game |
| 16 | **Checkers Porch** | Retarget (in progress) | board | 17K | see the 2026-12-13 daily review (`checkers 2 players`) | checkers 2 players, checkers offline |
| 17 | **Chess Puzzles** | New | chess | 62K | 5 of 10 under 1,000 ratings (#3 516, #5 40, #7 451) | chess puzzles offline |
| 18 | **Pyramid Solitaire** | New | solitaire | 28K | #6 has 60 ratings, #10 71 (stale 5.5 yrs) | pyramid solitaire |
| 19 | **Crazy Eights** | New | shedding cards | 9.6K | 6 of 10 under 1,000 ratings (#5 11, #6 22, #7 3, #9 0) | crazy eights offline |
| 20 | **Four in a Row** | New | board | 11K | 4 stale leaders (#4 and #5 not updated in 8–9 yrs); #6 has 2 ratings | four in a row, four in a row no ads |

Build order, by engine reuse:

1. **Trick-taking:** Spades → Hearts → Euchre. The existing Pinochle Parlor shares this engine.
2. **Solitaire:** FreeCell → TriPeaks → Pyramid.
3. **Rummy:** Gin Rummy → Canasta.
4. **Two-player board games:** Backgammon, Dominoes, Four in a Row. These reuse the two-players-on-one-phone pattern from Mancala and Checkers.
5. Do the four retargets at any point; they are listing and title work plus small upgrades.

### Watch list, not in the 20

- **Mahjong solitaire / "mahjong offline":** the largest demand by far (1.4M ratings/yr), but Vita Mahjong (1.87M ratings) and others hold every slot. This is a possible later bet after our card games earn ratings velocity.
- **Easy crossword:** 42K ratings/yr and #1 for "crossword easy" has only 218 ratings, but making original clues at quality is the hard part.
- **Cryptogram:** 81K ratings/yr but only 2 weak slots; Codeword Press is the closest existing game.
- **Pinochle Parlor and Mancala Shore:** both existing. They score 5K and 3.5K ratings/yr, below the line but cheap to keep.

### Excluded

- **Trademarked names:** Skip-Bo, Phase 10, Rummikub, Yahtzee as a title, Connect 4, Scrabble and UNO. Generic rules are fine, but never these names.
- **Real-money or gambling-adjacent games:** bingo and slots.
- **Kids-skewed games:** tic tac toe and hangman.
- **Large-print clones:** `sudoku large print` and `crossword easy` already hold several 0–2-rating "Large Print" apps launched in the last few months. This is the same AI-clone pattern seen in the FODMAP scanner results. "Large text" should be a real feature in every title, not a separate game.

## Required per title to use the lever honestly

- **Title:** "<Game> Offline" or "<Game>: Classic Card Game" style, with the exact search name first. Subtitle: "No Ads · Play vs Computer" only if the build really has no ads.
- **Features the listing promises:** offline play against the computer with 3 difficulty levels, undo, large text, no timer, and two players on one phone where the game allows it. Each claim needs build evidence (see AGENTS.md).
- **Play-first rules:** the "?" help sheet, the text budget and the quality gates from AGENTS.md apply.

## What would change this ranking

- **Popularity scores.** Re-run Appfigures on the top 20 lead keywords, 10 a day over two days, and record popularity and competitiveness. Drop any whose lead keyword is under 20.
- **Our own rank tracking.** If a retargeted title (Cribbage, Yatzy, Farkle, Checkers) does not reach the top 10 for its "offline" term within 30 days of going live, the title-match lever is weaker than assumed.
- **Pre-declared stop rule (proposed):** if a new card or board title has fewer than 300 installs in its first 60 days live, stop adding titles to that engine.

## Next action

The cheapest test of the "X offline" lever uses games we already have:

1. Retarget Cribbage Table to "Cribbage Offline" and track its rank for `cribbage offline` daily for 30 days.
2. Build Spades first, on a trick-taking engine that Hearts and Euchre can reuse.
