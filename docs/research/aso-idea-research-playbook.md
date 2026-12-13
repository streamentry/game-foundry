# Finding a game idea from store search: competitor and ASO playbook

A repeatable recipe for answering "which games could reach N monthly players from App Store / Google Play search alone?" It is the method behind the [top 20 offline games screen](top-20-offline-aso-games-2026-12-13.md) and the Cribbage Table retarget (both 2026-12-13). It sits under the general [discovery playbook](discovery-playbook.md) and the evidence rules in [README.md](README.md). Use it for a **fast, cheap first cut** when the Apple Ads popularity API is not available.

Everything this playbook produces is a **hypothesis**. None of its outputs measure installs, MAU, retention or fit for adults 40+.

## Time and cost

| Step | Time | Cost |
|---|---|---|
| Term list | 20 min | free |
| Catalog + autocomplete scan, ~100 terms | 10 min unattended | free (public endpoints) |
| Popularity spot check, ~10 terms | 15 min | Appfigures trial, about 10 searches a day |
| Competitor read for the shortlist | 1–2 h | free |
| Write-up | 1 h | free |

## 1. Start with the target and work back to a demand bar

Write the target as a number, then turn it into the search demand a game needs. Replace the assumptions with our own data as soon as we have it.

- **MAU → installs.** If 35–50% of a month's installs are active that month, then 1,000 MAU needs about **2–3K installs a month**.
- **Installs → demand proxy.** Our demand proxy is ratings per year summed across the top 10 matching apps. A rating comes from roughly 1 in 50–100 installs. If we can win a few percent of a family's search traffic from a top-10 rank, the family needs a proxy of about **10K ratings a year or more**.

Write the bar down **before** looking at results, so the data can rule ideas out.

## 2. Build the term list (≈100 terms)

Mix the term kinds so the scan can tell them apart:

- **Head terms**, to see what "closed" looks like: solitaire, mahjong solitaire, jigsaw, word search, block puzzle.
- **Named classics**: spades, euchre, gin rummy, cribbage, backgammon, freecell, dominoes, farkle, canasta.
- **Our own catalog names**, to check them honestly: kakuro, hashi, nurikabe, futoshiki.
- **Intent modifiers on the classics**: `<game> offline`, `<game> no ads`, `<game> vs computer`, `<game> 2 players`, `<game> large print`.

One term per line in a text file. Leave out trademarked names as targets (Yahtzee, UNO, Skip-Bo, Phase 10, Rummikub, Connect 4, Scrabble). Leave out real-money, gambling-adjacent and kids-skewed terms.

## 3. Run the scan

```bash
python3 tools/aso_keyword_scan.py terms.txt                        # dry run: prints the requests
python3 tools/aso_keyword_scan.py terms.txt --live --country US \
  --output docs/research/<topic>-keyword-scan-<date>.csv
```

For each term the script reads two public, read-only sources:

- the **iTunes Search API**, top 10: name, rating count, last update, release date;
- Apple's **search-hints (autocomplete)** endpoint for the storefront.

It writes one CSV row per term:

| Column | Meaning |
|---|---|
| `title_matched_in_top10` | How many of the top 10 carry the term's words in their title |
| `title_matched_ratings_per_year` | **Demand proxy**: summed ratings ÷ app age, over the title-matched apps |
| `top10_under_1000_ratings`, `top5_under_1000_ratings` | **Openness**: weak apps holding top slots |
| `top10_not_updated_18mo` | **Openness**: stale apps holding top slots |
| `autocomplete_hints` | How many hint phrases Apple suggests. More than 0 means people type it. There is no volume figure. |
| `top10 (...)` | The raw list, so anyone can re-check a claim |

Unit tests: `python3 -m unittest tools.tests.test_aso_keyword_scan`.

**Pitfalls:**

- **Throttling.** Apple throttles the Search API. A row reading "no results returned" means unknown, never zero. Re-run those terms later, or with a longer `--delay`.
- **Ordering.** Search API order only approximates the store's search order. Check any term you will act on in the real store (step 5).
- **The proxy is crude.** Old apps with many ratings dominate it, and title matching misses apps named differently. It is an order of magnitude, never a forecast.

## 4. Spot-check popularity (optional, about 10 terms a day)

Apple Search Ads popularity is the only demand signal with a scale. Without the [Apple Ads API](discovery-playbook.md), use the Appfigures Keyword Inspector trial in the founder's Chrome. Its URL is `appfigures.com/reports/keyword-inspector?keyword=<term>&store=apple:ios`.

- Record **popularity and competitiveness** with the date, in the write-up's evidence table.
- The trial allows about 10 keyword searches a day. Spend them on the shortlist's lead keywords, not on exploration.
- Copy numbers into the doc straight away, because browser tool output can be redacted. Missing numbers stay **unknown**.
- Drop a lead keyword with popularity under about 20.

## 5. Read the competitors for the shortlist

For each family that clears the demand bar and shows openness:

1. **Look at the real search page**, on a device or the web store, for the exact lead term. Note which slots are held by apps with few ratings or no recent updates.
2. **Check Google Play separately.** Fetch `play.google.com/store/search?q=<term>&c=apps&hl=en_US&gl=US` and list the `details?id=` package order. Record where our app appears, or that it doesn't appear at all; this is the baseline for later rank tracking.
3. **Read reviews.** Read 1–3★ reviews across the top 10 and count complaints by theme (for example, 41 of 128 low-star checkers reviews were about ads). Count the reviews; don't quote memorable ones. Only use reviews from sources we're permitted to read.
4. **Check for hard-to-beat leaders.** Note any top-10 app with more than 100K ratings and an update in the last 3 months. Note any recent "Large Print" or AI-clone flood as well. Two or more of either usually means the term is closed.
5. **Name the wedge.** Name one improvement the build will really have, such as no ads, offline vs computer, undo, large text or no timer. AGENTS.md requires build evidence before a listing claims it.

## 6. Classify and rank

| Pattern in the data | Verdict |
|---|---|
| Proxy ≥ 10K/yr and ≥ 2 weak or stale top-10 slots | **Candidate** |
| Proxy ≥ 10K/yr, 0 weak slots, leaders with 100K–3M ratings | **Closed head term**: watch list only |
| Proxy < 1K/yr, many weak slots | **Open but empty**: nobody searches, so search can't carry the title |
| Autocomplete offers `<game> offline` and a title-matched app with < 50 ratings sits in the top 3 | **Title-match lever**: Apple strongly weights an exact title match on modifier queries |

Order the candidates by **engine reuse** (trick-taking, solitaire, rummy, two-player board games), not by score alone. The second title on an engine costs much less. Retargeting an existing game to its lead term is the cheapest test, so put retargets first.

## 7. Act and test it cheaply

- **Retarget before building.** Rename an existing title to "<Game>: Offline" or "<Game> Offline", with the exact search name first. Preserve the bundle ID. The Cribbage Table retarget is the worked example: `games/cribbage-table/docs/discovery.json`, its `docs/store/en-US.json`, and the 1.0.2 entries in the [decision log](decision-log.md).
- **Register the intent.** Add the term to [portfolio intents](../keywords/portfolio-intents.csv) (one owner per platform, market and locale). Create `games/<slug>/docs/discovery.json` from [the template](../briefs/discovery-template.json). Run `python3 tools/check_discovery.py`.
- **Record a baseline and a stop rule before going live.** For example: no top-10 rank for the lead term within 30 days of the new name going live, or fewer than 300 installs in 60 days, means the lever is weaker than assumed for that family.
- **iOS timing.** The app name can only change on an editable version. If a version is waiting for review, ship the rename as the next version (`asc_new_version` → `asc_listing_text` → `asc_submit`; see the [store update runbook](../store-update-release-runbook.md)). Google Play titles can change through the API at any time.

## 8. Write it up

Copy the shape of the [top 20 doc](top-20-offline-aso-games-2026-12-13.md):

1. a one-line answer;
2. a status line: hypothesis, age fit not validated;
3. an evidence table (source, date read, what it gives, limits);
4. "what the data says";
5. the picks table: status, engine, proxy, the top-10 opening and the lead keyword;
6. the watch list and exclusions;
7. what would change the ranking;
8. the next action.

Commit the CSV next to it, and add a dated line to the [decision log](decision-log.md).

## Never

- Call the demand proxy search volume, installs or MAU.
- Call an empty result "zero demand". It is unknown.
- Claim low competition without reading the actual top 10.
- Put a feature in a title or subtitle ("No Ads", "Offline") that the build doesn't have.
- Use trademarked game names, or copy a competitor's name, icon, art or listing text.
- Spend money on keyword tools or ads without explicit approval.
