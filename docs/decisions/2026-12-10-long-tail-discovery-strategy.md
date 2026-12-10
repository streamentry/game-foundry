# Game Foundry — The Long Tail of Play

Founder direction, 2026-12-10. Applies to new games and materially upgraded games. Retain existing game-specific decisions, audience 40+, native-build, player-test, IP, privacy and release authorization gates. This is a distribution strategy, not authorization to publish, spend, change legal declarations, or mass-produce variants.

## Mission and economic logic
Build evergreen, offline-first, accessible, local-first games for adults, localized globally, with excellent UX and minimal interruptions. Capture diversified long-tail search demand through App Store Optimization (ASO), web Search Engine Optimization (SEO), and Generative Engine Optimization (GEO: discoverability and accurate citation in AI-mediated search). Search intent informs gameplay, naming, accessibility, monetization, screenshots, localization and support content from the first brief. A keyword is a hypothesis about a real player job, not a specification for a clone.

Core advantage: low fixed costs, years of useful play, original content, independent releases, reproducible builds, and shared tested tooling. Prioritize portfolio contribution per founder-hour, retained players, and verified organic acquisition; game count, keyword count and AI mentions are not success metrics. Broad demand may be too competitive; obscure terms may have no viable demand. Localization does not multiply traffic independently. Keep original hook-led experiments in a separate budget and validate a different distribution route; do not retrofit them with misleading keywords.

## Portfolio allocation
- Allocate the next research batch across distinct families (word, number/logic, traditional card/dice/board, visual/spatial, daily/general knowledge, regional classics). Start with existing games; don't commission new ones merely to fill a keyword slot.
- Research exact intent = mechanic + player need + context (offline, untimed, readable, travel, daily, language, skill). One primary intent owner per platform, market and language; related secondary terms can overlap. Different audience or translation alone does not justify a new bundle ID. Prefer one game with multiple modes, localized listings or custom product pages when the core experience is the same.
- The [portfolio registry](../keywords/portfolio-intents.csv) covers existing projects with seed queries or explicitly unassigned experiments. Every row starts as a hypothesis, never a volume estimate or release selection. Maintain it when adding a game. Existing published names/bundle IDs are preserved until an authorized decision.
- In a seven-day research sprint, screen ~500 candidate query-market-channel combinations across five markets and at least five families, then examine 20 plausible opportunities; pick at most three distinct bounded tests. These are workflow targets, not demand claims. US/GB/CA/AU are useful English comparisons; DE/FR/JP or another evidenced market tests native terminology. Maintain 60+ supported-language draft capability where useful; prioritize actual local demand, native QA, and supported store locales over translation counts. Word games must disclose and actually support the relevant puzzle language.

## Gate sequence (do not skip)
| Stage | Deliverable | Proceed only if |
| --- | --- | --- |
| 0. Search brief | Registry row and games/<slug>/docs/discovery.json | Mechanic, audience, concrete intent, cheapest test, and proposed differentiation; mark unknowns. |
| 1. Demand/supply | Exact query, country, locale, platform, dated primary popularity or observed demand, coverage, 10 organic competitors and review evidence | Evidence supports a relevant reachable player need; absence in top-500 data is unknown. |
| 2. Prototype | DESIGN.md + truthful feature/intent trace | Observe intended players, first meaningful move, voluntary replay, accessibility; no speculative feature solely for a keyword. |
| 3. Store and web | Actual metadata, approved locales, real screenshots, canonical public page, test records | Claim-to-build audit, distinctness, native language review, indexability and content review, existing release gates. |
| 4. Release | Specific build, authorizations and predeclared cohort thresholds | Run validator with --release; manual evidence and existing store requirements still apply. |
| 5. Learn | D7/D30/60-day cohort and channel report | Continue, revise, consolidate, or stop using actual results. |

The default pilot target already recorded in AGENTS.md is 1,000 non-branded organic installs in 60 days, not a forecast. Predeclare numeric D7 retention, sample floor, test window, and contribution or learning threshold per title. Store source analytics may not distinguish branded from non-branded search or expose query-level attribution. Report observed store-search installs separately, with unavailable granularity explicitly unknown. Never infer true organic/non-branded attribution from paid Apple Ads reports, iTunes catalog ranks, web keyword estimates or total downloads.

## ASO: platform-specific
Apple: truthful unique product name (30 characters), subtitle (30), description (4,000), promotional text (170), keyword field conservatively enforce 100 UTF-8 bytes (Apple product guidance also describes 100 characters). Avoid repeated terms, app/category filler, competitor brands, claims not in the build and price manipulation. Choose intent-matched real gameplay screenshots, first three telling the actual experience. Research keywords per supported locale rather than translating English token lists. Review US app tags where available; do not manipulate tags. Use approved keyword-targeted custom product pages for different genuine needs; keyword sets unique per page and drawn from the approved version; visible/approved pages only. No assumption of query ranking or guaranteed indexing.

Google Play: title 30, short description 80, full description 4,000 characters. No hidden keyword field; write useful natural copy, no keyword blocks or repetitive lists. Localize screenshots and actual gameplay-language disclosure. Consider custom store listings by eligible search keywords or country without duplicating apps. Track actual acquisition/experiments where available. Never fabricate reviews or incentivize ratings. Store policy 4.3 and repetitive content remain hard constraints; compare the proposed title against our own portfolio and competitors.

## SEO: useful web pages, not doorway pages
Use the existing sites/puzzles website and each verified product site; no new domain without a reason. Give each genuinely distinct game one stable HTTPS canonical URL per actual language version. Use descriptive unique title, H1, readable summary of mechanic, original screenshot(s), instructions/real worked example, supported platforms and languages, actual offline/ads/privacy/price facts, support links and verified live store URLs. If not available, label availability accurately; never link a placeholder store ID. Keep support and privacy URLs stable. Optional playable demo only if tested, fast and valuable; text must remain accessible without JS. Create useful editorial collections only for genuine user tasks (e.g. choosing an untimed logic puzzle), with meaningful comparisons and internal links, not a page per synonym or country. Avoid copied rules text, thin AI pages and fabricated rankings.
- Use server/static semantic HTML, descriptive links, alt text where informative, mobile and keyboard usability, stable canonicals, valid sitemap for indexable canonical URLs, robots.txt and real 200/404 responses. Use reciprocal hreflang and self canonical for real translated pages; no fake alternate pages. Verify Core Web Vitals/latency, broken links, mobile rendering, and indexing in Search Console after deployment.
- Add SoftwareApplication/GameApplication or other relevant schema only if it accurately reflects visible facts; follow Google's eligibility rules; no invented ratings, pricing or reviews. Rich results are not promised. The site is public support/discovery, not a gameplay backend. Preserve data minimization and no trackers by default.

## GEO: answerable, attributable product facts
Write for questions like “What is an offline Kakuro game with hints?” and “Which word puzzles have no timer?” Provide self-contained natural answers, concrete examples, limitations and clearly named product/publisher with links to primary facts. Distinguish a tested feature from a planned one. Include actual review/update dates only when reviewed. Use accessible text, descriptive screenshots and working links. Permit relevant search crawlers including OAI-SearchBot on public pages; search crawling and model-training permissions are separate owner choices. Check host/CDN crawl access. Google states no special schema, AI text file or GEO trick is required for its generative search features. Do not manufacture citations, fake authority, fake FAQ pages, synthetic testimonials, llms.txt as a supposed ranking shortcut, or promises of AI citations.

## Measurement / decision cadence
Track by title, country/locale, channel and release cohort: organic store impressions/search installs where provided, product page views/conversion, web impressions/clicks/query/page, verified outbound store clicks, first completed session, D1/D7/D30 retention with denominators, recognized net revenue/direct costs and maintenance time. Use store consoles/Search Console first, privacy-reviewed aggregate instrumentation only if needed. Never join cohorts without a valid basis; unknown overlap is not unique portfolio MAU. Track GEO using a stable small panel of non-branded questions and dated reproducible observations; separate mentions from linked citations and actual referrals, treat as noisy samples. No automated scraping that breaches terms. Review weekly acquisition and 30/60-day mature cohorts. If low impressions, revisit intent/competition/indexing; if impressions but no installs, test listing/fit; if installs but no return, fix game. Stop or consolidate if evidence repeatedly fails, rather than scaling variants.

## Sources (checked 2026-12-10)
- Apple search: https://developer.apple.com/app-store/search/
- Apple metadata: https://developer.apple.com/help/app-store-connect/reference/app-information/platform-version-information/
- Apple custom pages: https://developer.apple.com/help/app-store-connect/create-custom-product-pages/configure-multiple-product-page-versions/
- Apple guidelines 2.3/4.3: https://developer.apple.com/app-store/review/guidelines/
- Apple app tags: https://developer.apple.com/help/app-store-connect/manage-app-information/manage-app-tags
- Google Play listing limits/practice: https://support.google.com/googleplay/android-developer/answer/13393723
- Google Play metadata: https://support.google.com/googleplay/android-developer/answer/9898842
- Google Play custom listings: https://support.google.com/googleplay/android-developer/answer/9867158
- Google Search fundamentals and AI: https://developers.google.com/search/docs/fundamentals/ai-optimization-guide
- Localized URLs: https://developers.google.com/search/docs/specialty/international/localized-versions
- Software schema: https://developers.google.com/search/docs/appearance/structured-data/software-app
- OpenAI SearchBot guidance: https://help.openai.com/en/articles/9237897-searching-the-web-with-chatgpt
- Existing [source-first discovery playbook](../research/discovery-playbook.md) and [store publishing workflow](../store-publishing-workflow.md).

## Commands
```bash
python3 tools/check_discovery.py
python3 tools/check_discovery.py --release daily-fill-in
python3 -m unittest discover -s tools/tests -p test_discovery_contract.py -v
```
The default check validates registry coverage and present discovery records, reports missing manifests without failing legacy prototypes, and catches duplicate primary intent claims. --release fails missing evidence, missing review records and invalid selected metadata. Passing is a structural check, not proof of actual search demand, live site quality, or permission to release. Fill the [template](../briefs/discovery-template.json) from real observations. Backfill existing games at next material upgrade; never mark an unmeasured record verified.
