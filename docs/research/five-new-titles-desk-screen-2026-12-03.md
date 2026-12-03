# Five new titles — U.S. App Store desk screen (2026-12-03)

**Request (founder, 2026-12-03):** "choose top 5 ideas/keywords and create new 5 games which have most potential and easiest to win and publish."
**Answer:** Checkers, Math crossword, Yatzy, Tangram and Mancala, built as Checkers Porch, Ledger: Math Crossword, Yatzy Veranda, Tangram Atelier and Mancala Shore. This screen ranks **where a calm, ad-free newcomer has the clearest opening**. It is not keyword-volume data, not proof of demand among adults 40+, and not a forecast.

## Method
- 30 U.S. queries, mostly from `docs/research/45plus-30-keyword-screen-2026-11-21.csv` and the niche queue, minus titles we already build (Kakuro, Shikaku, Fill-In, Farkle, Cribbage, Hashi, Codeword, Hanafuda, Acrostic, Pinochle, Logic grid).
- For each query: the iTunes Search API's top 15 software results (country US, 2026-12-03). **Catalog order is not the device's ranking**, and rating counts are lifetime and include every channel.
- For the two highest-rated relevant apps per query: up to 100 most-recent U.S. reviews from the public review RSS feed, counting reviews that mention ads and reviews rated 1–2 stars.
- Raw files: `docs/research/raw/five-titles-screen-2026-12-03/` (git-ignored; screen scripts included).
- Intent mismatches removed before scoring: "dominoes" (Domino's Pizza), "checkers" (Checkers Drive-In), "crossnumber" (Google Voice), "tents and trees" (Tile Garden), "tapa" (Block Away), "rush hour" (Crowd Express).

## The five picks
| Keyword | Top result (ratings · last update) | Top-10 ratings | Recent-review signal | Newest entrant | Why it ranks |
|---|---|---|---|---|---|
| checkers | Checkers, Vintolo — 87,967 · **2023-10** | 206,597 (includes the restaurant app) | runner-up (Optime, 60,232): **39 of 95** recent reviews mention ads | none since 2025 | stale leader + ad-heavy runner-up in a classic adults already know |
| math crossword | Crossmath®, Guru Smart — 262,744 · 2026-11 | 474,751 | leaders: **36/100 and 35/100** mention ads | four since 2025 | the largest demand signal on the list; crowded, so the gap is ad-free execution |
| yatzy dice game | Yazy, FIOGONIA — 201,411 · 2026-12 | 331,041 | leaders: **29/100 and 23/100** mention ads | three since 2025 | large, familiar, cheap to build; Bluetile and MobilityWare are in it |
| tangram | ZEN Block, GAMINCAT — 44,899 · **2023-12** | 98,966 | ZEN Block: only 8 recent reviews | none since 2025 | stale field; the active #2 (BitMango, 44,347) is a triangle-block game, not classic tangram |
| mancala | Mancala., Sergey Skosyrev — 37,001 · 2026-12 | 54,605 | leader: 12/100 mention ads | three since 2025 | thinnest field of the board classics; leader is a solo developer |

## Considered and not picked
- **Backgammon** (456K top-10 ratings): every leader was updated in 2026 and several established studios compete; 71 and 84 of the leaders' 100 recent reviews are rated 1–2 stars.
- **Gin rummy** (850K): Zynga, MobilityWare, Tripledot and Beach Bum are active.
- **Word scramble / word wheel / connections / spot the difference / memory match**: million-rating leaders.
- **Mahjong (large tiles)**: big (852K) with five of the top results updated in the last six months; revisit as a separate study.
- **Anagram**: leader stale since 2012 but the whole field holds only 48K ratings and has almost no recent reviews.
- **Masyu, fillomino, pentomino, sokoban, link-a-pix**: near-empty fields; little evidence of acquisition.

## Strongest counterargument
Rating counts are lifetime and channel-blind; a stale leader can still own the top search result, and ad complaints coexist with large audiences. Two of the five (math crossword, yatzy) are contested by studios that have more content and paid acquisition. "Easiest to win" here means *least defended*, not *most demand*.

## Gates that still apply
Each title is an engineering build until it passes: a device top-10 capture of its keyword in the U.S. storefront (only the owner's device can do it), observed sessions with adults 40+, Apple 4.3 distinctness review (Apple rejected all 33 build-3 submissions on 2026-11-29 under 4.3), owner approval of the English listing, and **explicit founder authorization to submit each build**. Stop rule per title: if the device capture shows the query dominated by apps our build cannot visibly beat, or 5 target players don't prefer it to the leader they already use, do not submit it.
