# runlumi.app/games: search and AI-answer baseline, 2026-12-19

Taken before the rebuilt catalog (PR streamentry/game-foundry#474) was deployed, so later
changes can be compared with a dated starting point. This is **not** Google or Bing rank data.
The source is the agent's web-search tool (US results, standard mode). It reports which pages a
search engine returns for a query, plus a short AI-written answer built from those pages. That
answer is a rough stand-in for "is the site cited in AI answers".

| Query | runlumi.app/games returned? | Cited in the AI answer? | What filled the results |
| --- | --- | --- | --- |
| cribbage offline app no ads | no | no | App Store listings only (about 17) |
| kakuro offline app | no | no | App Store and Microsoft Store listings |
| backgammon offline app no ads | no | no | App Store listings only (about 16) |
| large print word search app offline | no | no | App Store listings, one APK mirror |
| Streamentry Puzzles games | no | no | Generic puzzle-genre pages; "name not found" |
| runlumi.app games | no | no | Unrelated "Lumi" developers |

## What this shows

- The catalog has no search visibility yet, and the brand name is not known to the search index.
- For the games' own primary queries (from `games/<slug>/docs/discovery.json`), results are mostly store listings. A web page gets in by answering what the listings don't (rules, help, honest offline and privacy facts), which is what the rebuilt pages are for.
- Nothing here measures demand or installs.

## How to re-measure

1. Deploy with `cd sites/puzzles && npm run deploy`, which also sends the changed URLs to IndexNow (Bing, Yandex, Seznam and other IndexNow engines).
2. **Owner step:** add `runlumi.app` (domain property) in Google Search Console and Bing Webmaster Tools if it is not there already, and submit `https://runlumi.app/games/sitemap.xml`. Agents cannot verify domain ownership. Search Console's Performance report is the real source for impressions, clicks and average position per page and query.
3. Re-run the six queries above, plus each game's `primary_query`, on about 2027-01-02 and 2027-01-30. Record them in a new dated file in the same format. Report "not returned" plainly; don't infer rank from one search.
4. Count organic installs separately in App Store Connect (Source: Web Referrer and App Store Search) and Play Console (acquisition by source). Don't credit the site with installs that the store consoles cannot attribute.
