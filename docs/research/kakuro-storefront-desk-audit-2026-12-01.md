# Kakuro storefront desk audit — U.S., 2026-12-01

**Verdict: `no_wedge` at desk level.** The strongest incumbent already offers what our Kakuro pitch relied on, and the only repeated recent complaints come from players of an ad-heavy app who can already switch to an ad-free one. Stop new Kakuro feature work. One cheap test could still reverse this: the five-player head-to-head below. This applies the stop rule set in the [competitor overview](competitors/README.md) and the gates in [Kakuro ASO research](kakuro-global-aso-45plus-2026-11-21.md).

**What this is and is not.** This covers the desk half of the [storefront audit](storefront-audit.md): listings, feature claims and dated reviews. It is **not** organic rank evidence. Apple's public Search API order is not App Store ranking, and no physical-iPhone capture was made. Reviews come from Apple's public U.S. review feed (the 500 most recent per app at most). They are paraphrased here, without reviewer names. Raw JSON is kept in the git-ignored `docs/research/raw/kakuro-desk-audit-US-2026-12-01/`. Nothing here measures search volume, installs or fit for adults 40+.

## 1. Who is there

Apple Search API, US, term `kakuro`, first 10 results (catalog order, not rank):

| # | App | Publisher | Ratings (avg) | Last update | First release |
| ---: | --- | --- | ---: | --- | --- |
| 1 | Kakuro: Number Crossword | Conceptis Ltd. | 1,977 (4.83) | 2026-07-28 | 2017 |
| 2 | Real Kakuro | Luiz Deucher | 2,633 (4.72) | **2023-07-03** | 2011 |
| 3 | Kakuro Endless | John Detloff | 448 (4.69) | **2023-05-24** | 2017 |
| 4 | Kakuro++ Cross Sums Puzzles | chaviro software | 641 (4.78) | 2026-11-15 | 2019 |
| 5 | Kakuro - Classic | Attribute One LLC | 58 (4.76) | 2026-07-10 | 2023 |
| 6 | Kakuro u | Mastersoft | 304 (4.55) | 2026-03-15 | 2009 |
| 7 | Kakuro: Classic Math Puzzle | Huy Huynh | 0 | 2026-11-11 | 2025 |
| 8 | Kakuro Puzzle | Hieu Hoang | 4 (2.25) | 2026-02-04 | 2022 |
| 9 | Pencil Puzzle - Kakuro | Yuki Takeda | 2 (4.5) | 2017-04-24 | 2016 |
| 10 | K.O. Kakuro | 又瑞 韦 | 0 | 2026-11-22 | 2026 |

All are free to download. Observations:

- **Four apps hold nearly all ratings** (5,699 of about 6,100 across the top 10). Two of them, Real Kakuro and Kakuro Endless, have not been updated since mid-2023.
- **Recent entrants have not gained visible traction.** Eight apps with Kakuro or cross sums in the name, first released in 2024–2026, have 0–6 ratings each; the one 2023 entrant, Kakuro - Classic, has 58. This is ambiguous: it fits either a hard-to-enter search or a small one.
- **`cross sums` is a different intent.** That query is led by Easybrain's *Number Sums* (31,621 ratings) and *Crossmath* (262,594), which are different games. Mixing them into "Kakuro demand" would inflate it.
- **Activity is small.** The four leaders received about **57 written U.S. reviews in the last 24 months**: Real Kakuro 34, Conceptis 19, Kakuro Endless 4, Kakuro++ 0. That is not a download count, but it is a weak market-size signal.

## 2. What the leaders already offer (listing claims, 2026-12-01)

| Need | Conceptis | Real Kakuro | Kakuro Endless | Kakuro++ |
| --- | --- | --- | --- | --- |
| Help that teaches | Unlimited hints, sum combinations, sum remainder, error display; Assistant next-step hints since 2025 | None claimed | Combination cheat sheet | Hint |
| Readability | Zoom; gallery previews | Boards sized to 10×10 so no zoom is needed; no zoom or dark mode | Zoom | Small beginner boards |
| Mistake recovery | Unlimited undo/redo, auto pencil marks | No undo (reviews) | Pencil marks | Undo (100 steps) |
| Ads / price | No ads; 200 free puzzles plus a library; free weekly puzzle | Full-screen ads after each puzzle | No ads; 17,000+ free puzzles | Not stated |
| Offline | Yes (reviews) | Yes (reviews) | Not stated | Not stated |

Our [Kakuro Compass](../../games/kakuro-compass/README.md) offers a persistent inspector showing the across sum, the down sum and their intersection; a large keypad; undo; explained conflicts; and 120 authored 5×5–7×7 boards. **The only part not already claimed by Conceptis is showing both crossing runs and their intersection at once, without opening anything.** Whether that matters to players is untested.

## 3. Review sample (20 dated U.S. reviews, mixed sentiment)

| App | Date | ★ | Theme | Paraphrase |
| --- | --- | ---: | --- | --- |
| Conceptis | 2024-12-24 | 5 | no ads, help | Supports the developer gladly: truly ad-free, help on demand, levels for every skill |
| Conceptis | 2025-01-26 | 5 | learning | Hints and help carry a newcomer until they get the hang of it; controls easy |
| Conceptis | 2025-03-19 | 5 | learning | Wants lessons on advanced solving techniques, like those for sudoku |
| Conceptis | 2025-03-25 | 3 | correctness | Finished grids rejected; believes some puzzles allow more than one valid answer |
| Conceptis | 2025-10-18 | 5 | clean UI | Uncluttered screen, no ads or distractions |
| Conceptis | 2026-01-21 | 4 | tools | Undo doesn't cover ruled-out combinations; wants rule-break errors, not just wrong cells |
| Conceptis | 2026-04-11 | 3 | bug | Since an update, the weekly puzzle no longer saves progress (says it affects all Conceptis apps) |
| Conceptis | 2026-06-22 | 4 | hint quality | On the hardest boards the hint sometimes amounts to "guess" instead of logic |
| Real Kakuro | 2024-12-06 | 5 | readability, sound | Tiny text and no dark mode strain the eyes on a small phone; sound can't be muted in-app |
| Real Kakuro | 2024-12-07 | 3 | ads | About 50 s of ads per 90–120 s puzzle, a quarter or more of play time |
| Real Kakuro | 2025-03-30 | 5 | loyalty | Ten years of use; easy on the eyes, private, intuitive |
| Real Kakuro | 2025-08-16 | 3 | readability, age | As they get older the numbers are harder to see; no zoom, low contrast between brown and cream |
| Real Kakuro | 2025-11-17 | 5 | tools | Wants one save point to roll back to after a mistake; photographs the board instead |
| Real Kakuro | 2025-12-08 | 5 | content | Finished every puzzle; asks for more |
| Real Kakuro | 2025-12-28 | 3 | unsafe ads | About a third of ads are sexual, wrong for a game rated for all ages |
| Real Kakuro | 2026-04-18 | 1 | unsafe ads | Forced 60 s ads after each board, including fake "phone infected" scareware |
| Real Kakuro | 2026-11-27 | 5 | content, input | Hooked; likes the levels, seemingly endless puzzles and intuitive entry |
| Kakuro Endless | 2025-02-03 | 4 | no ads, notes | Loves no ads and many puzzles; wants a way to note combinations being considered |
| Kakuro Endless | 2025-03-16 | 3 | notes | No dedicated notes mode; typing a digit picks the wrong pencilled candidate |
| Kakuro Endless | 2025-07-07 | 4 | readability | Candidate numbers too light to read on a highlighted cell |

**Theme count across all 57 recent reviews (read manually):**
- Ad burden or unsafe ads: 9, all Real Kakuro.
- Notes, undo or save tooling: 6, spread across three apps.
- Readability or contrast: 4 (Real Kakuro 2, Kakuro Endless 2; Conceptis 0).
- Hint quality or teaching: 3.
- Puzzle correctness: 2.
- Ran out of content, no in-app mute, iPad landscape: 1 each.
- Praise for no ads or for help: 6.

Two reviews mention age (harder-to-see numbers; staying sharp). Age is not inferred from the rest.

## 4. Stop-rule check

| Condition (from the competitor overview) | Finding |
| --- | --- |
| Incumbents explain deductions | **Yes.** Conceptis: hints, combinations, sum remainders, an Assistant. Weakness: on its hardest boards a hint can amount to a guess (1 review). |
| Large type | **Partly.** Zoom in Conceptis and Endless; no app claims large default type. No Conceptis review in 24 months complains about legibility. |
| Offline at a fair price | **Yes.** Conceptis is free with 200 puzzles and no ads; Endless is free with no ads. |
| Repeated unmet need | **Only where an alternative exists.** The repeated complaints (ads, unsafe ads, low contrast) are in Real Kakuro and Kakuro Endless, two stale apps. Conceptis already meets them. |

**Result: the stop rule is met at desk level.** A cleaner, readable, ad-free Kakuro is already free from a well-rated, maintained publisher. The remaining Kakuro idea, "Real Kakuro players angry about ads", is a switching opportunity Conceptis already serves. It also invites a lookalike product, which AGENTS.md rules out.

**Strongest counterargument:** Real Kakuro's 2,633 ratings and ongoing complaints show a loyal audience that has not switched, so something about it (10×10 boards with no zoom, everything unlocked, years of habit) may not be matched by Conceptis. Also, review samples under-represent quiet players. Only players can settle this.

## 5. What would reverse the verdict, and what to do next

1. **Five-player head-to-head (cheapest reversal).** Five U.S. adults 50–75 play the same beginner board in Conceptis Kakuro and Kakuro Compass, in counterbalanced order. This is the gate already set in the [Kakuro ASO research](kakuro-global-aso-45plus-2026-11-21.md). Reverse only if at least 3 of 5 hit a specific Conceptis reading or help problem **and** at least 4 of 5 complete and prefer the Compass board.
2. **Device rank capture**, if the head-to-head passes. Top 10 for `kakuro` on a physical iPhone in the U.S. storefront, using [storefront-audit.md](storefront-audit.md).
3. **Run the same desk audit for Shikaku before calling it the fallback.** *Done: [provisional wedge on need, acquisition unproven](shikaku-storefront-desk-audit-2026-12-01.md).* The first-game decision names Shikaku, and no publisher in our [competitor catalogs](competitors/studio-catalogs-2026-12-01.md) has a Shikaku app. That sample proves nothing about the market, so Shikaku has to pass the same check.
4. **Kakuro Compass stays as it is.** It is already in the store tracker, and nothing here asks for its removal. Just don't add Kakuro features or a Japan localization until step 1 passes.
