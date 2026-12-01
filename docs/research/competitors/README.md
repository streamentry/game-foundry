# Competitor catalogs — what they mean for Game Foundry

**Recorded:** 2026-12-01. **Evidence level:** observed listings only (label 1 in the [research guide](../README.md)). A competitor's catalog shows what exists in the store. It does not measure demand, installs, ranking, revenue or fit for adults 40+, and a mechanic missing from these catalogs is not evidence of an open market.

## Files

| File | What it holds |
| --- | --- |
| [studio-catalogs-2026-12-01.md](studio-catalogs-2026-12-01.md) | Publisher catalogs for Bluetile/BestPlay, Mattel163, Vita Studio, Razzle Puzzles, Egghead Games, FunCraft, KARMAN Games, Conceptis and Games By Post (imported report, checked below) |
| [apple-lookup-2026-12-01.json](apple-lookup-2026-12-01.json) | Apple public-lookup results for every Apple ID that report cites |
| [playsimple.md](playsimple.md) | PlaySimple's verified mobile catalog (Vietnamese) |

Business-model case studies stay one level up: [PlaySimple](../playsimple-case-study.md), [Bluetile/BestPlay](../bluetile-bestplay-case-study.md), [Mattel163](../mattel163-case-study.md), and the [studio benchmarks](../evergreen-studio-benchmarks-2026-12-01.md) that asked for these catalog audits (§1a).

## 1. How far the catalog report can be trusted

On 2026-12-01 we looked up all 72 unique Apple IDs the report cites. 67 match the claimed title and seller. One is mislabeled: the link given for Vita Crossword is Wordsect. Four are gone from the US, UK, Australian and Canadian stores: Vita Sudoku, which the report already calls delisted, and three FunCraft titles. Corrected counts: **FunCraft ≥ 51 current named games** (report: 54); **Vita Studio 14 or 15** depending on whether Vita Crossword and Wordsect are one product. Google Play links, Conceptis web-only puzzles and all company-history claims were not checked.

## 2. Where these catalogs overlap our games

"Tracker" means the game appears in [store/release-status.csv](../../../store/release-status.csv). It says nothing about whether the game is live or approved.

| Our game | Status | Same mechanic in these catalogs |
| --- | --- | --- |
| Kakuro Compass | Tracker; first proof-of-play candidate | Conceptis *Kakuro: Number Crossword* |
| Bridge Isles | Tracker | Conceptis *Hashi: Bridges* |
| Nurikabe Bay | Tracker | Conceptis *Nurikabe: Islands & Walls* |
| Loop Lantern | Tracker | Conceptis *Slitherlink: Loop the Snake* |
| Takuzu Lab | Tracker | Conceptis *Tic-Tac-Logic*; Razzle *Zuzu · Binary Puzzle Game* |
| Battleship Harbor | Tracker | Conceptis *SeaBattle: Warships Puzzle* |
| Nonogram Canvas | Tracker | Conceptis *Pic-a-Pix* (black-and-white and color) |
| Hitori Grove | Tracker | Conceptis *Hitori* (web only) |
| Skyline Steps | Tracker | Conceptis *Skyscrapers* (web only) |
| Cage Hearth | Tracker | Conceptis *CalcuDoku* (web only); Razzle *Calcudoku* |
| Star Atlas | Tracker | Egghead *Star Battle Puzzles* |
| Word Search Shores | Tracker | Razzle, Vita Studio, FunCraft and Bluetile word-search apps |
| Numberlink Paths | Tracker | Possibly Razzle *Dot Connect* and Bluetile *Dot Link*; mechanic not confirmed (could be picture dot-to-dot) |
| Daily Fill-In | Prototype | Razzle *Fill-Ins · Word Fit Puzzles* |
| Daily Logic Mystery | Prototype | Egghead *Logic Grid Puzzles* and *Hard Logic Problems* |
| Acrostic Notes | Prototype | Egghead *Acrostics* |
| Farkle Table | Prototype | FunCraft *Farkle Dice Roll*, *Farkle Cards*, *Fortune Frenzy* |
| Cribbage Table | Prototype | FunCraft *Cribbage Classic*; Games By Post *Cribbage Classic* |
| Pinochle Parlor | Prototype | KARMAN *Pinochle*; Games By Post *Pinochle Classic* |
| Merge-grid variants | Tracker (three) / prototypes | Razzle *2048 Classic* (classic rules only; our variants change the rule) |

No title in these nine catalogs matches Shikaku, Hidato, Futoshiki, Akari, Kropki, Kuromasu, Renzoku, Thermometers, Hanafuda or Codewords. These nine studios are a sample, not the market, so this is not evidence that those mechanics are uncontested.

## 3. What this changes

1. **Conceptis is the incumbent for most of our logic line.** Ten of the games in our tracker have a Conceptis counterpart: seven as standalone apps and three as web puzzles. For the Kakuro proof-of-play this is concrete. The [first-game decision](../first-game-decision-2026-11-21.md) already names Conceptis Kakuro as its comparison app; on 2026-12-01 that listing was free, rated 4.83 from 1,977 US ratings and last updated 2026-07-28. A well-rated, maintained, free incumbent is the strongest objection to Kakuro. Our proposed wedge, explaining deductions instead of revealing answers (GF-001 in [candidates.csv](../../ideas/candidates.csv)), has not yet been compared with what Conceptis already offers.
2. **One-game-per-app catalogs exist, but this does not settle guideline 4.3.** Conceptis (18 apps), Razzle (10), KARMAN (8), Egghead (5) and FunCraft (≥ 51) each run many single-game apps under one developer account. FunCraft shows that the pattern still gets new apps listed: the report calls several of its IDs current 2026 releases. But each of those apps has its own theme and branding, most of the Conceptis catalog is years old, and Apple tightened 4.3 in June 2026. This is supporting context for the [4.3 options memo](../apple-4.3-consolidation-options-2026-11-29.md), not a reason to resubmit 33 near-identical apps. Read Apple's Resolution Center text first.
3. **Vita Studio is the direct audience competitor, not a mechanic competitor.** Its titles say "for Seniors" outright (verified: *Vita Color Sort for Seniors*, *Vita FreeCell for Seniors*). It sells mahjong, solitaire, sorting and word games, not logic puzzles. AGENTS.md tells us not to signal "senior" without player evidence. Vita's naming is a live contrast we can test: whether adults 40–64 avoid that framing while players 65+ welcome it. The catalog says nothing about how well Vita's apps perform.
4. **The ten-niche queue now has named incumbents for each card and word candidate.** Fill-ins face Razzle; Farkle faces FunCraft, which ships fast and widely, so we can't out-ship it and would have to win on quality, offline play and fair rules; logic grids and acrostics face Egghead; Pinochle and Cribbage each face two incumbents. Games By Post already owns asynchronous play by post for card games, so that is not an open wedge for remote family play.
5. **Bluetile and Mattel163 add nothing new for planning** beyond their case studies. Bluetile's named catalog (16 of a reported 18) overlaps us only in word search and connect-the-dots.

## 4. Next steps, cheapest first

1. **Kakuro storefront audit.** *Desk half done 2026-12-01: [`no_wedge`](../kakuro-storefront-desk-audit-2026-12-01.md); device ranks and the five-player test remain.* Before more Kakuro production, run steps 6–7 of the [research guide](../README.md): the top 10 US results for "kakuro" on a device, and about 20 dated reviews of Conceptis Kakuro and the next two incumbents. **Stop rule:** if the incumbents already explain deductions, offer large type and offline play at a fair price, and reviews show no repeated unmet need, Kakuro's wedge is unproven. Then move to the Shikaku fallback, which has no counterpart in these catalogs. *[Shikaku desk audit](../shikaku-storefront-desk-audit-2026-12-01.md): need confirmed, acquisition unproven.*
2. **4.3 decision.** Read the Resolution Center text, then weigh point 2 above in the options memo.
3. **Playtest question.** In the next 40+ session, show one Vita "for Seniors" listing beside ours and record reactions by age band (40–49, 50–64, 65+).
4. **Recheck in 90 days** (around 2027-03-01): the three missing FunCraft IDs, Vita Crossword versus Wordsect, and the Google Play links not yet checked.
