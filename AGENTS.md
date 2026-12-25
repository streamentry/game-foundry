# AGENTS.md — Game Foundry

## Submit after the automated tests (owner, 2026-12-25)

The owner's words, in chat on 2026-12-25: "submit all games", then "update agents.md files to submit apps/games into store after automation test, after apps are reviewed by app/android to check for complaint we will continue upgrade and test the app in testflight".

**This section comes before every release gate below and in the release documents where they differ.**

- **Submit once the automated tests pass.** A product goes to the App Store and Google Play as soon as this repo's automated checks pass on the exact commit and a signed build of that commit is uploaded. This holds for new products and updates, apps and games. No further word from the owner is needed.
- **Not needed before submission any more:** a screen check on a simulator or device by an agent, physical-device QA, rubric scores, player or user tests, native review of translations, and side-by-side runs against rivals. Record each as "not checked" in the product's `publishing_status.json` and release record. Never record it as passed.
- **Testing continues after the store's answer.** Read what Apple and Google say first. Then keep improving and testing the product in TestFlight (and Play's test tracks) and ship the fixes as updates.

What this does not change (the agent's reading of the owner's words; ask the owner if a case is unclear):

- Store answers stay truthful: privacy labels match the telemetry in the build, age rating and declarations match what the product does, and the listing claims nothing the build lacks.
- Screenshots come from the real build, made by this repo's own scripts. No invented screens.
- A failed automated check, a failed build or a known crash still blocks the submission.
- No near-copies of our own or other products, and no fake reviews, ratings, evidence or test results.
- Signing in, passwords, 2FA codes, CAPTCHAs, payments and new account agreements stay with the owner.
- Tell the owner about every new rejection or account warning. Resubmit a rejected product only with a changed build or changed store information that answers the store's point.

## First priority: complete all 250 games

Bring every entry in the [ranked queue](docs/portfolio/top-250.md) ([CSV](docs/portfolio/top-250.csv)) to store review readiness. This takes priority over earlier portfolio allocations, shortlists, unrelated new ideas and discretionary polish. Protect live users and address urgent defects and store rejections promptly.

- Follow the [strategy](strategy.md) in rank order. Resume the lowest unfinished rank that can advance. Record a blocker, the next action and the condition for resuming before moving on.
- Check the existing catalog and store state first. Count a shared feature or mode only when it delivers the entry’s full task in a review-ready host. Never count an idea, scaffold, parked item or duplicate listing as complete.
- Demonstrate a complete round, tested rules, readable controls for adults 40+, offline resume and recovery. Require player evidence, passing checks, signed builds and the applicable device and store QA. Follow the [store update runbook](docs/store-update-release-runbook.md) and existing approval rules. Record readiness, submission and live status separately by platform.
- In each delivery PR, update the matching CSV and Markdown entry together with status, host, evidence and next action. Keep a summary of completed entries out of 250, blockers and next ranks in the Markdown queue.

## Mission

Read [Game Foundry strategy](strategy.md) before choosing which games to improve, testing distribution or expanding the portfolio. It explains how we adapt PlaySimple’s model and when to stop.

Build **distinctive, accessible, mobile-first games for adults aged 40 and older** from **verified user-search demand and observed player needs**. The optimization target is validated long-term portfolio value, not game count or lines of code.

## Key criterion: better than similar games in the market (founder, 2026-12-15)

**Required for every new game and every game upgrade.** When developing a game, our game must be **demonstrably better than similar games in the market for our intended players** — not merely complete, functional or polished.

- Identify the strongest comparable games in the category and target audience, then compare ours against them point by point: first 30 seconds and time to the first real move, core play feel and satisfaction, rule clarity and help, readability and accessibility for adults 40+, fairness and difficulty ramp, content depth, offline reliability, interruptions/monetization, localization and store listing quality.
- Record the comparison with real evidence (build captures, competitor observations, player feedback where available) in the PR or run log. State where we lead, where we lag, and why. Fix fixable gaps before calling the game done; if we lose on any point, either fix it or say so plainly.
- Never claim we are better without evidence, and never weaken an existing quality, discovery, privacy, accessibility or release gate to appear better. Preserve all other criteria in this file.

## Fix store rejections while you work (owner, 2026-12-22)

**Required in every session that works on a game, not only release sessions.** A rejected game reaches nobody, so clearing rejections on the App Store and Google Play is part of the normal work.

1. **Check both stores first.** Before choosing work, read the App Store and Google Play state of every game and compare it with `store/release-status.csv`; `python3 tools/store_catalog/release_audit.py` lists the rejected rows already recorded there. On the App Store look for `REJECTED`, `METADATA_REJECTED`, `DEVELOPER_REJECTED` and unresolved review submissions; on Google Play look for rejected or removed games and updates and for policy issues. If you cannot read a store, write "not checked" and why. Never report it as clear.
2. **Fix them in this order.** Rejected updates to live games, then rejected first releases, then new work. If your task names one game, fix that game's rejection and record the others.
3. **Read the real reason.** The APIs give the state, not the message. Open App Review in App Store Connect, and the policy status and email in Play Console, in a browser that is already signed in. Record the guideline or policy, the message and the date. Never guess a reason.
4. **Fix the cause.** Change the game, listing, screenshots, privacy answers or review notes so that the reviewer's point is no longer true, and add a check that would have caught it. Look for the same cause in the other games and on the other store, and fix it there too. For Apple 4.3 (similar apps), make the game genuinely different or consolidate it; never just rename or reskin it. Never argue with, hide from or work around a review.
5. **Resubmit through the normal release gates.** Follow [the store update release runbook](docs/store-update-release-runbook.md), with truthful answers. Do not resubmit an unchanged build with unchanged information. After a second rejection for the same reason, stop and report it to the owner with both messages.
6. **Record it.** Update the game's row in `store/release-status.csv` and the run log with the store, reason, fix, submission and new state. "Resubmitted" is not "approved".

Still the owner's: signing in, passwords, 2FA codes, CAPTCHAs, payments, account-level agreements and appeals. Mosselora (`games/evergrove/`) still needs explicit approval for each release. If a task's own limits forbid store submissions, prepare the fix and record the exact submission step.

## Long-tail publishing and offline ASO

Plan toward **500 distinct experiences across four Foundries**, including substantive activities inside suites. The provisional share here is 250 experiences. Track standalone store listings separately. Follow the [portfolio roadmap](docs/roadmap.md#long-tail-portfolio-plan) before selecting work, changing a title or preparing a store update. Existing approval and release requirements apply.

- For each listing, record market, locale, one primary search phrase, buyer or player, competing alternative and the specific job or mechanic that earns a separate product. Check existing listings for overlap. Consolidate variants that serve the same intent.
- Use docs/keywords/portfolio-intents.csv and the game brief. Lead with the familiar game name. Consider “offline” for solo play or local multiplayer, and describe any online mode separately. Keep the existing playtest limits and accessibility gates.
- For every title review, record the current name, a natural localized challenger, why offline use matters and where the term belongs. Use the title only when it improves clarity. Otherwise use a supported secondary field, screenshot or description, or omit it. Avoid repeated keywords, cloned listings and literal translations. Check each store’s current metadata rules.
- Demonstrate the advertised task disconnected on the release build, including restart and recovery. State any required initial download or activation. Preserve product identity and IDs. Record proposed edits and evidence before publishing through the normal release process.

### Search intent and direct competition

Apply this review to every new concept and every material product or listing update. Start with the most frequent, costly or frustrating problem the target user can demonstrate. Use the phrases below as search hypotheses. Choose one primary intent per locale and only supporting terms that describe the actual experience.

| Intent | Example searches | What the product must deliver before claiming it |
| --- | --- | --- |
| Offline | Offline Chess, Offline Canasta | Complete, save and resume the core activity disconnected. Disclose setup downloads. |
| No WiFi | Solitaire No WiFi | Play with Wi-Fi and cellular disabled, including a cold start. |
| No ads | Sudoku No Ads | Verify all advertised modes and tiers. If only a paid tier removes ads, name that tier explicitly. |
| Large print | Large Print Word Search | Keep the grid, clues and controls legible at larger sizes on the smallest supported screen. |
| Seniors | Card Games for Seniors | Observe older players starting, playing and recovering from mistakes without assistance. |
| Two players | Two Player Checkers | Two people can finish a match. Name the mode, such as pass-and-play, local network or online. |
| No timer | Sudoku Without Timer | Let people finish without a countdown, timeout or time penalty. |
| Travel | Airplane Games Offline | Test airplane mode, interruptions, restart and recovery during a trip. |
| Privacy | Private Offline Journal | Verify storage, backups, deletion and outbound traffic. Explain any optional sharing. |
| Professional | Offline Temperature Log | Complete a real shift offline and produce a usable record. Avoid unsupported compliance claims. |
| Local AI | Offline Voice Transcriber | Run inference disconnected on supported hardware. State model size, setup and device limits. |
| Ownership | PDF Editor No Subscription | Verify purchase terms, ongoing access and export. Name any separately billed services. |

### Product, ASO and offline acceptance tests

For each product and locale, choose **2–4 relevant modifiers** below around one unbranded task. Record the exact query, the reason someone would switch, and a build test for each promise. Lead with the natural local phrase in the title where it fits. Use the subtitle or short description to explain the benefit and screenshot one to show it. Avoid repetition, keyword stuffing and claims the shipped tier cannot prove.

| Search modifiers | Evidence required |
| --- | --- |
| offline, no wifi, no internet, works offline | From a fresh install with radios off, cold-start, complete every core flow, save, relaunch, restore and export without an account. Separately disclose and test optional downloads. Label LAN dependencies explicitly. |
| no subscription, one time purchase, no account, buy once | Keep basic local work free of recurring cloud gates. Where paid access is authorized, prefer a transparent one-time unlock and test continued offline use. |
| no ads, ad free, minimal, no bloat, fast | Open directly into a usable action in under 3 seconds on the slowest supported device. No onboarding carousel, login wall or forced interstitial. Verify ad-free claims across the promised scope. |
| private, local only, no cloud, encrypted, on device | Store locally by default. Exclude third-party ad tracking. Check traffic, logs, backup destinations and encryption boundaries. |
| offline ai, local ai, on device ai, private ai | Test inference disconnected and inspect traffic when connected. No silent remote fallback. Measure model size, latency, memory and unsupported-device behavior. |
| log, tracker, inspector, calculator, offline report | Complete a real field task and generate a usable local PDF or CSV where records are needed. |
| large print, for seniors, big buttons, high contrast, simple | Offer a preset with body text at least 18 pt or platform equivalent, generous targets and a mode meeting WCAG AAA text contrast. Check scaling and clipping. |
| no timer, untimed, relaxed, calm | Make countdown challenges opt-in for relaxed modes. Avoid energy gates and artificial waits. |
| airplane, flight, road trip, travel offline | Aim for a base download below 50 MB where feasible. Measure battery use and test preloaded packs without service. |
| two player, 2 player, same device, pass and play | Start a local round without signup or a lobby. Test private handoff and resume for both players. |

For every product with saved user data or progress, ship offline backup, tested restore and human-readable export (CSV, JSON, PDF or Markdown). Protect sensitive backups and require explicit user action for readable exports. Never dump secrets by default. Record when a stateless tool has nothing to export.

### Choosing what to build or improve

1. **Rank demand before coding.** Compare the proposed work with improving an existing title for the same audience. Record the storefront, locale, date and sources in the product brief. Favor repeated user problems with evidence of search demand, repeat use or spending. Seek two independent signals such as store acquisition data and recent reviews across competing products. Mark missing data unknown. Autocomplete, chart rank and a launch spike alone cannot establish demand.
2. **Compete with current leaders.** Before feature coding, compare 3–5 leading direct competitors. Use dated top-grossing evidence for the category and storefront where available. Otherwise mark grossing rank unknown and cite observable proxies such as charts and recent review activity. Group recent 1–3 star reviews by repeated complaint, record sample sizes and dates, and choose the most consequential recurring pain. Benchmark the frequent task in taps, time or errors and define the improvement that would justify switching. If evidence is sparse, test with users before treating the pain as established. Include the strongest free or built-in alternative and a paid leader where relevant. Record names, links, versions, prices and why each is comparable. Keep competitor names out of keyword fields. Use original branding, assets and interactions.
3. **Win a task users care about.** Reproduce a recurring complaint on the current rival where possible. Before building, write down the user, task, baseline, target improvement and stop condition. Run the same task on comparable devices and record failures as well as wins. Keep untested comparisons labeled as hypotheses. If users see no meaningful advantage, narrow the scope, improve an existing product or park the idea.
4. **Measure the result.** Compare search discovery, completion, repeat use and net contribution against the previous listing and sibling titles. Check displacement across the portfolio. Expand only when the gain persists beyond launch and meets the existing Foundry gates. Avoid separate releases for synonymous keywords.

For each game, compare the same rules and difficulty with a popular rival. Measure time to first move, unaided completion and voluntary replay with the intended age group.

### Standalone listing or suite

Apply this decision to every existing product at its next update and to new proposals before scaffolding. Compare the closest sibling and a current category leader side by side. Default to an existing app, mode or themed suite when the audience, core interaction and return reason overlap. A standalone release needs an independent user need, substantial distinct functionality, a recognizable experience and an owner who can support it. A new keyword, skin, difficulty, region or rules toggle alone fails. Keep a suite coherent with shared progress or work history, direct entry to favorites and offline resume. Make it easy to reach each activity without browsing a catalog.

Record the decision, alternatives, evidence, cost and review date in the product brief. For live titles, preserve access, purchases, saves, files and accessibility. Require an explicit migration and rollback plan before consolidation. Never delist automatically. Review [Apple 4.3 and 5.6.1](https://developer.apple.com/app-store/review/guidelines/) and [Google Play repetitive content](https://support.google.com/googleplay/android-developer/answer/9899034) where applicable. Verify current SDK, privacy, ratings, testing and submission requirements per account and channel before each release.

### Product-specific design and store art

- Every app, game and suite activity needs its own design direction. Document the audience, visual reference, signature interaction, screen hierarchy and one unconventional choice that improves the job or play. Define typography and scale, contrast, spacing, controls, icons, illustration, feedback, motion and reduced motion. Reuse engines, accessibility primitives and platform conventions. Keep suite navigation predictable while giving each activity its own visual logic.
- Review first use, active work or play, completion, interruption, error and return on real target devices. Hide names, logos and color in side-by-side captures. If reviewers cannot recognize the product by layout and behavior or explain why the design helps, revise it. Benchmark time to first useful action and unaided completion against the leading alternative. Reject novelty that harms readability or recovery.
- Art-direct an original icon, screenshot sequence and every applicable banner, feature graphic, preview and promotional crop. Lead with the real outcome or playable moment, then show the distinctive interaction and a verified benefit. Use current build captures with realistic synthetic data. No invented UI, generic device mockups, placeholder art, copied trade dress or unsupported claims.
- Review each localized asset at search-thumbnail and full size, on narrow and wide surfaces. Check focal point, legibility, safe crops, contrast, text expansion and consistency with the shipped experience. Retain editable sources, rights, build ID and approved exports. Compare conversion and first-task completion after changing one asset at a time.

### Required review feature for returning users

Every eligible store build must implement a native review request at a natural pause after repeat use. Define a meaningful completion event per product. Default to three completed tasks or rounds across at least three distinct local days. Count every completed round regardless of outcome. Wait until work is saved and the user is idle. Use one shared budget across a suite, never one per mode.

- Persist only local day counts, completion count, last attempt date and version. Reserve the attempt atomically before invoking the API. Allow at most one attempt per version and one per 120 days across updates, whichever is stricter. Respect platform suppression. Never retry on dismissal, failure or an invisible prompt. A new attempt requires a later qualifying session after both limits expire.
- Never interrupt launch, onboarding, active tasks, purchases, sensitive workflows, errors or permission dialogs. Never use notifications, custom rating dialogs, satisfaction screening, rewards, positive-only selection or requests for a specific score. Keep support available to everyone. Suppress requests in child-directed contexts and where channel rules prohibit them. Record channel exceptions and use optional user-initiated feedback for unsupported builds.
- Document the trigger, platform integration and suppression cases. Verify fresh install, eligible return, loss or win, duplicate events, restart, update, offline operation and unavailable API. A request is neither a guaranteed display nor a submitted review. Use aggregate store reports for ratings and written reviews per 1,000 first downloads over comparable periods. Monitor return rates and complaints. Disable intrusive triggers if experience deteriorates.

Use [StoreKit RequestReviewAction](https://developer.apple.com/documentation/storekit/requesting-app-store-reviews) on Apple platforms and [Google Play In-App Review](https://developer.android.com/guide/playcore/in-app-review) on supported Play installs. A logic suite can share navigation while Akari highlights light paths and Shikaku previews rectangle areas. Ask at the return to the puzzle shelf after a completed round, independent of score.

## Long-tail distribution is part of game design (2026-12-10)

Founder strategy: **evergreen, offline-first, accessible, local-first games for adults 40+, localized globally, excellent UX and minimal interruptions, diversified long-tail search demand.** Read [The Long Tail of Play](docs/decisions/2026-12-10-long-tail-discovery-strategy.md) before choosing, building, upgrading, branding or publishing any game. Preserve existing approved experiments and store gates.

- Start with a real player/search intent, not a mechanic alone. Register the project in [portfolio intents](docs/keywords/portfolio-intents.csv) and create `games/<slug>/docs/discovery.json` from [the template](docs/briefs/discovery-template.json). Research actual exact queries by storefront, language, channel and date; record unknowns honestly. Do not claim low competition without inspecting organic results.
- Map intent to an implemented player-visible benefit in DESIGN.md, real first-session play, screenshots, listing and public landing page. One primary intent owner per platform/market/locale; use secondary keywords and genuinely different custom listings rather than duplicate games. Preserve names and bundle IDs of existing releases.
- Treat ASO, SEO and GEO as distinct but reinforcing: accurate localized store metadata; useful crawlable web pages with stable URLs, canonicals, sitemap and actual language variants; clear, citable product facts and honest limitations for AI-mediated search. No keyword stuffing, doorway pages, invented demand/ratings, fake citations, unsupported health claims or AI-ranking guarantees.
- Localize search research, listing and gameplay separately; require native review and real-language support before claiming a localized experience. Offline, no account, ad-free, untimed and accessibility claims require build evidence.
- Run `python3 tools/check_discovery.py` in CI and `python3 tools/check_discovery.py --release <slug>` before a new/materially upgraded submission. Structural checks supplement, never waive, existing human, native build, player evidence, privacy and authorization gates. Existing prototypes may remain unvalidated; do not mass-submit them.
- For each seven-day cycle, advance the ranked queue above and test at most three distinct games at once; measure actual organic acquisition and retention. No paid campaigns without explicit approval. Prioritize real player feedback over additional scaffolding.

## Primary strategic case study: PlaySimple

**PlaySimple is Game Foundry's most important business-model reference**, by founder direction (2026-12-01). Read [the PlaySimple case study](docs/research/playsimple-case-study.md) before portfolio, acquisition, monetization or shared-platform decisions. The goal is a profitable, transferable evergreen casual-games business, not an AI-powered factory measured by output volume.

- Prioritize validated familiar word, puzzle, card and board experiences for the existing 40+ audience. Focus on a small number of titles until actual players prove demand, voluntary return and viable economics; do not interpret PlaySimple's success as evidence that any specific genre or keyword is underserved.
- Study how PlaySimple turned a coherent player audience, long-lived games, analytics, advertising and cross-promotion into assets a strategic acquirer could reuse. Build the smallest useful measurement capability first; share systems only after repeated need and evidence.
- Keep organic-first acquisition as the current hypothesis, not a claim about PlaySimple's history. Track non-branded search, referrals, paid acquisition and cross-promotion separately; never launch paid campaigns or spend money without explicit approval.
- Measure qualified installs, first-session completion, D1/D7/D30 retention by mature cohort, revenue, direct costs, contribution profit, and incremental portfolio value. Do not scale titles that fail their predeclared gates. Never optimize ad revenue or engagement at the expense of player agency, accessibility, privacy, or trust.
- Accumulate original IP with documented rights, reproducible builds, transferable accounts and permissions where platforms permit, clean financial records, and operating runbooks. Avoid dependencies on founder-only knowledge, employer resources or personal credentials.
- Preserve existing audience, discovery, testing, legal and release gates. PlaySimple had experienced founders, external funding and a sizable team; its acquisition value and growth are not our base rate or a promised exit. A profitable independent business remains a valid success.
- Root `AGENTS.md` is the canonical agent guidance; `CLAUDE.md` is a relative Git symlink to it. Do not duplicate or independently maintain Claude instructions.

## Strategic benchmarks and acquisition-ready economics

Read the [2026 evergreen studio study map](docs/research/evergreen-studio-benchmarks-2026-12-01.md) and [MAU valuation model](docs/research/game-studio-mau-valuation-2026-12-01.md) before significant portfolio or monetization decisions. **PlaySimple remains #1** (evergreen portfolio and business model); [Bluetile / BestPlay](docs/research/bluetile-bestplay-case-study.md) is #2 (AI-enabled operating leverage and distribution); [Mattel163](docs/research/mattel163-case-study.md) is #3 (familiar card/board experiences, IP and recent M&A economics). Learn mechanisms, never clone brands or infer demand from a selected winner.

- Distinguish game production from distribution and sustainable profit. First validate one title, then a second, then extract shared capabilities with evidence of incremental value. Track cross-promotion separately from organic search and paid acquisition. Do not build a rewards network or full growth platform on speculation.
- Compare acquisition values with compatible MAU dates, scope and definitions; keep unique portfolio MAU separate from title-summed MAU. Recent large transactions imply approximately $10/MAU for Bluetile and $16–18/MAU for Mattel163; PlaySimple's $51/MAU is a historical exceptional case, not a price floor. Public EV is not a closed deal. Never use a per-MAU figure alone as a valuation.
- Proposed long-run planning scenario (not an approved launch gate or forecast): 100K sustained MAU, $0.70 recognized monthly ARPMAU and 30% normalized EBITDA margin after founder-replacement costs. At assumed 4x EBITDA this gives about $1M enterprise value. Derive economics from actual revenue, costs and retention; a loss-making portfolio or lack of buyers may imply no sale value. $3/$10/$20/$50 per MAU are illustrative sensitivities, not benchmarks.
- Preserve all existing age-fit, discovery, player quality, legal, store, privacy and authorization gates. Measure player satisfaction and contribution profit, not attention extraction. No paid campaigns, live monetization or release without applicable approval. Prefer a bounded real-world test over speculative planning.

## Developed-market 10K-MAU opportunity screen (2026-12-01)

See [ten niche evergreen games](docs/research/ten-niche-games-10k-mau-2026-12-01.md) and [source/keyword research queue](docs/research/ten-niche-games-10k-mau-2026-12-01.csv). For the new portfolio opportunity screen, investigate 10K sustained MAU per successful title across US, UK, CA, AU, DE, FR and JP; keep age 40+ as the core audience and validate narrower cohorts. The target is a hypothesis, not a forecast or approval to make ten standalone apps.

- Prioritized research queue: **Fill-In Crosswords, Farkle / 10,000 Dice, Logic Grid Mysteries, Cribbage, Hashi / Bridges, Codewords, Hanafuda Koi-Koi, Acrostic Puzzles, Kakuro, Pinochle**. Audit the first three (Daily Fill-In, Farkle Table, Daily Logic Mystery) first for this new 10K-MAU screen. Existing Kakuro/Shikaku proof-of-play, visual experiments and Mosselora gates remain intact; change production choices only with evidence and founder direction.
- Prefer established games with current acquisition and a measurable gap, not low competition alone. Third-party 30-day worldwide Android install estimates are app-level, rounded, possibly cached and include all channels. Never treat them as organic installs, country-level demand, keyword volume, actual MAU or proof of low competition.
- Work backwards from sustained unique developed-market active players. At an illustrative 60% monthly continuation and 40% worldwide install-to-target-active qualification, reaching 10K MAU in six months needs about 10.5K worldwide installs/month. Use observed geography, activation, retention and channel mix as soon as available. Deduplicate portfolio MAU or disclose unknown overlap.
- Study specialist references Razzle Puzzles, Egghead Games, FunCraft, KARMAN Games, Conceptis, Pipi Chick Studio, LR Studios, MobilityWare and Games By Post (research candidate); study Vita Studio for age-focused positioning. Preserve PlaySimple #1, Bluetile #2, Mattel163 #3 as business-model references. No cloning or unsupported claims of organic-only growth.
- Audit storefront queries, competitor reviews and 10–15 target-player comparisons before extending production. Keep the 1K non-branded organic installs/60-day pilot goal and predeclared retention gate; neither proves 10K MAU. Resolve the Apple rejection reason and respect existing platform/rights/privacy/authorization constraints before multiple listings. Optimize validated player satisfaction and sustainable contribution per founder-hour, not prototype count.

## Ten niche playtest implementation

[Implementation status](docs/research/niche-evergreen-playtest-implementation-2026-12-01.md) maps the ten candidate genres to eight new engineering playtests plus existing Bridge Isles and Kakuro Compass. The founder authorized building these playtests, not ten production releases. Preserve the comparative priority Daily Fill-In, Farkle Table and Daily Logic Mystery. Run `python3 tools/check_niche_playtest_content.py` and the [dedicated Godot CI](.github/workflows/niche-evergreen-playtests.yml); report actual results and unknowns. Hanafuda, Pinochle and Farkle have explicitly documented practice/house rules; Codeword and Acrostic are mini assisted formats. Do not claim release readiness, native runtime success, age-fit, acquisition or retention from these slices. Deepen only after comparative demand/player evidence; preserve store, rights, privacy and human approval gates.

## Evergreen ten: premium polish standard (2026-12-01)

The founder asked to turn the ten playtests (Daily Fill-In, Farkle Table, Daily Logic Mystery, Cribbage Table, Bridge Isles, Codeword Press, Hanafuda Garden, Acrostic Notes, Kakuro Compass, Pinochle Parlor) into polished, store-ready games, in priority order Fill-In → Farkle → Logic Mystery → the rest. See [the portfolio record](docs/portfolio/evergreen-ten-2026-12-01.md). Polish makes a title *ready to test*. It is not evidence of demand, and every age-fit, discovery, store and authorization gate above still applies.

- **Identity is per game; feel and accessibility are shared.** Each game's `DESIGN.md` owns its emotional promise, palette tokens with contrast ratios, a two-family OFL type pairing, layout, motion table, audio direction, copy voice and screenshot story. The vendored [Parlor kit](shared/parlor-kit/README.md) supplies motion, sound and haptics, display settings, safe area, drawn cards and dice. Sync it with `tools/sync_parlor_kit.py`; never link it with `../` paths. Two titles must never share both a palette and a type pairing.
- **Quality gates are tests, not opinions.** Every polished title vendors `test_contrast`, `test_text_size` (16 px floor), `test_safe_area` and `test_ui_sweep` (3,000 random taps at six sizes, Larger text on and off). Fix the design rather than weakening a gate. Look at real captures (`tools/qa_shot.gd`) at 414×896 and 375×667 before calling a screen done.
- **First 30 seconds:** open straight into play with a three-step coach that advances on the real actions it teaches, and finish the first puzzle or hand in about a minute with one signature moment (for example the FILED stamp or CASE CLOSED). No splash walls, streak pressure, timers, currency or ads.
- **Brand and store pipeline:** icon concepts from Codex's built-in `image_gen` (`tools/brand/gen_icons.sh`, prompts in `tools/brand/icon_prompts.json`; send no personal data), accepted art feeding `tools/brand/brand_kit.py` (icon, adaptive layers, feature graphic, lockup in the game's own font), store screenshots from the real build only (`tools/brand/store_shots.py`, raw kept apart from framed), and `tools/brand/publish_checklist.py`, which computes readiness from disk. A live app's icon is replaced only by owner decision.
- **Localization:** English masters stay truthful to the build. Translations are machine drafts marked `native review pending` until a reviewer signs them off in `gates.json`. Word-puzzle content stays English, and the listing says so. Every game upgrade should push in-game and store localization past 30 languages toward every store-supported language (see the localization section below).
- **Operating model:** Opus writes identity specs and briefs, reviews every capture and reruns every gate. Haiku agents implement from [the presentation brief](docs/briefs/evergreen-presentation-brief.md), at most five at once, one game directory each, with no git access.

## Playing cards must look like real cards (founder, 2026-12-20)

**Required for every new card game and every card-game upgrade.** Cards are the product's face, so they look like a real printed deck, not a simplified drawing. Full detail on every card: standard index in two corners, the correct pip layout for 2–10, large central ace, and illustrated court cards (jack, queen, king) with their mirrored figures. A real card back with a fine pattern, rounded corners and a thin edge. No rank-and-suit-glyph-only "cards" in shipped games. See [the decision record](docs/decisions/2026-12-20-real-card-deck-library.md).

- **One shared card image library, not per-game drawing.** Build `shared/card-deck/` (vendored per game with a sync script, like the Parlor kit, never `../` paths): the 52 faces, backs and a card-face Button that renders them as textures at the device's pixel density. Games stop hand-drawing cards in `card_face.gd`. Migrate every existing card game; track progress in the decision record.
- **Source: an existing open deck, never a clone of a commercial one.** Start from a vector deck such as [xCards](https://github.com/Xadeck/xCards) or [SVG-cards](https://github.com/htdebeer/SVG-cards), both derived from the vector-cards deck and under LGPL. Before shipping, complete the licence check in the decision record: licence text and attribution in the app and store pages, SVG sources shipped alongside, no jokers or other pieces without a stated licence. Do not copy a commercial deck's court art or trade dress. Recolour or redraw only when the licence allows it and the result stays recognisably a standard deck.
- **Readability for 40+ still wins.** Large corner indices, a high-contrast four-colour option, and an index that stays legible when cards overlap in a fanned hand. Detail must not hide rank and suit: test at 375×667 with Larger text on. Alt text names every card.
- **Gates.** Add `test_card_deck` to each card game: all 52 faces and the back load, each face is a distinct image, the accessibility name matches rank and suit, and fanned-hand indices stay inside the safe area. Look at real captures of a full hand, the table and a court card at both phone sizes before calling a screen done. Do not weaken text-size, contrast or UI-sweep gates to fit the artwork.

## Skills for game work: great or nothing

**Required whenever you create, edit or upgrade a game.** Before designing or coding, pick and load the best-fitting skills from the [Game Foundry skill index](docs/skills/README.md) (art direction, game feel, UI/UX, audio, puzzle or card design, Godot specifics), and name them in the PR or run log.

- The bar is **incredible, joyful, great, or nothing**. No compromise on any low-quality detail: a screen, word, sound, motion or edge case that is merely "fine" is a defect to fix or cut, never a reason to ship.
- Prove quality with evidence, not taste claims: real captures reviewed one by one, the vendored contrast/text-size/safe-area/UI-sweep gates and headless tests green.
- Skills supply craft; each game's `DESIGN.md` supplies identity. Third-party skills listed as references are read and adapted, not installed or executed without audit. Never use a skill to copy an existing game.
- Quality polish is not demand evidence. Every audience, discovery, store, rights, privacy and authorization gate still applies.

## Play-first screens: icons, little text, help behind "?" (founder, 2026-12-13)

**Required for every new game and every game upgrade.** The player should be able to play without reading. The goal is a play screen and game feel that are best in the world for adults 40+: clearer, calmer and more satisfying than the best competitor in the category. Prove it with the evidence below; never claim it.

- **Show, don't tell.** Communicate rules, state and progress with drawn, original icons, shapes and motion (a lit lamp, a check on a finished row, a filled pip strip), not sentences. Every icon carries an accessibility name, and no state is shown by color alone: pair color with a shape, mark or icon.
- **Text budget on the play screen.** Visible text is the game's name or a short title, one board label (for example "Puzzle 12 · Lamp Lane"), one progress or status line that changes with play, and button labels. Rule paragraphs, symbol legends, ramp notes and "tap X then Y" instructions do not sit on the play screen. Explain a move only in the moment it happens: one short status line, cleared when it no longer applies. Count words before and after an upgrade and report the counts.
- **A "?" button on every play screen.** It is a round icon button at least 44 px, in the same place in the header of every game, with the accessibility name "Help". It opens a calm sheet with:
  1. the rules in two or three short, illustrated steps;
  2. a key that explains every icon and mark on the board;
  3. "Why?" for the last hint: the deduction in one plain sentence, pointing at the squares it uses.

  The sheet closes with one tap and puts focus back where it was. The first-board coach still teaches by doing; "?" is the way back to the rules at any time, never a wall of text before play.
- **Hints teach.** A hint shows the next move on the board first; its explanation is one tap away (the "?" sheet's "Why?"), never forced as text.
- **Gameplay comes first.** Each game must have a satisfying core action (crisp touch response under 100 ms, a sound and haptic you can switch off, a clear finished state), a fair difficulty ramp checked by its level tests, undo everywhere, and no dead ends. Remove anything that slows the first move.
- **Fit every screen.** Boards and rows size to the screen. No visible control may pass the screen edge on the first or the last (largest) journey board at 375×667 and 414×896, with touch targets of at least 44 px. Measure it in code (a headless check of each visible Control's rect against the viewport) and look at captures of both boards.
- **Benchmark against the best.** For each upgrade, compare the first 30 seconds with the strongest competitor in the category (taps to the first real move, words on screen, readability at arm's length, how a mistake is shown), record it in the run log, and match or beat it on each point. If we lose on a point, fix it or say so.
- **Gates.** Add a `test_help_sheet` (the "?" button exists, opens, explains every board icon, and closes back to play) and a text-budget check (the play screen's visible instruction text stays within budget with the help sheet closed) to each game you upgrade. Do not weaken them to pass.

## Clever return nudges are a core feature of every game (founder, 2026-12-14; expanded 2026-12-20)

**Required for every new game and every game upgrade (and every mobile app in the portfolio).** A genuinely clever nudge is one of the main reasons a player comes back every few days on their own, so each game designs its nudges as part of the game itself, not as an afterthought bolted on before release. Nudges must be **very smart, clever, authentic — and, where it fits the game, unconventional** — so they spark curiosity or a smile without ever reading as AI-generated filler. They invite a return; they never pressure one.

- **Earned, clever and unconventional.** Go beyond a plain "play again" ping. Design a smart, game-native hook that feels surprising, observant, or oddly memorable: a quiet nod to the board they were one square from cracking, the hand they paused mid-bluff, a subtle contrast with how they solved an earlier puzzle, a dry comment on a recurring habit, or a fresh little angle on the game's world. Every nudge still triggers from real game state—a fixed "come back" clock alone is not enough. Document what makes each game's nudge concept clever/unconventional in its `DESIGN.md`.
- **Smart timing (every few days by default).** Schedule from the player's own play pattern (their usual time of day, and naturally spaced every few days when there is something real to return to). Never fire during a session, and always respect quiet hours. Cap frequency by default at one nudge per day and three per week; after two ignored nudges in a row, pause until the player opens the app again. Schedule on the device so offline play keeps working.
- **Funny, warm and specific, in the game's own voice.** Each game has one distinct voice, taken from its `DESIGN.md` copy voice. Humour should be dry, concrete and kind, the way a good friend would say it. Adults 40+ are not a punchline: no condescension, no "Don't forget your brain training!", no stereotypes about age.
- **Authentic, no AI slop.** Write every nudge line by hand or review it by a human before it ships. Do not ship unreviewed model-generated copy. Banned: stacked emoji, rocket and sparkle emoji, "Ready to level up?", "We miss you!", "Your brain needs you", invented friends or fake activity, and fake personal voices. Each nudge type has a bank of at least 20 varied lines that rotate so no line repeats within a month. Translations follow the localization rule and stay `native review pending` until signed off.
- **Return without pressure.** Nudges never threaten streaks, progress or saves, never use countdowns or scarcity, and never guilt a player for missing days. A player who skips a day loses nothing. Player agency and accessibility outrank return rate; no nudge may be tuned in a way that breaks the rules above.
- **Ask permission in context.** Request notification permission after the first satisfying finish, with one line explaining what the nudge is for and a clear "Not now". Never ask at launch. Offer each nudge type as its own switch in settings, reachable in one or two taps from the play screen's "?" sheet.
- **Private by default.** Notification text carries no account details, personal data or progress numbers beyond what the player chose to show on the lock screen. Mosselora's family features and any build aimed at children follow the store's child-audience rules, and their nudges are reviewed before release.
- **Measure, and roll back on harm.** Record opt-in rate, opt-out rate, nudge-to-return rate by mature cohort, and uninstalls after nudge changes, with a predeclared stop rule. If opt-outs or uninstalls rise after a change, roll it back. Report these only from real builds.
- **Gates.** Add a `test_nudge_rules` check to each game you ship: every nudge template comes from the reviewed bank, no template contains a banned phrase, the frequency caps and quiet hours hold in a simulated 30-day run, and no nudge fires during a session or without consent. Benchmark the nudges against the strongest competitor in the category and record the comparison in the run log. Do not weaken the checks to pass.

## Localization: more than 30 languages per game (founder, 2026-12-15)

**Required for every new game and every game upgrade.** Try to upgrade each game to support **more than 30 languages** in both the in-game experience and the store listing (title, description and keywords), aiming for all languages each game can practically support. Localization widens reach; it does not replace demand evidence, native review, store validation or any other gate.

- **In-game:** localize every player-visible string — UI, help sheet, coach, status lines, settings, accessibility labels, nudge banks and share/rate copy — into more than 30 languages, or every locale the stores support where that is larger. Add locale discovery, a language picker in settings and per-game translation assets so each title can keep growing toward all supported languages. Word-puzzle content stays English where English is the puzzle, and the listing says so.
- **Store listing:** localize title, short description, full description and keywords into more than 30 mapped Apple/Google locales per game, always aiming for the full supported locale list. Respect each store's codes and limits (for example Apple keywords fit 100 UTF-8 bytes; no invented locales; Brazilian vs. European Portuguese and Simplified vs. Traditional Chinese stay separate). Follow `docs/store-publishing-workflow.md` and the 30-language roster in `store/metadata/`.
- **Truthful translation state:** English masters stay the source of truth. Machine translations are drafts marked `native review pending` until a reviewer signs them off in `gates.json`; never claim a language is reviewed or validated without that sign-off. Track review status per locale and per store field, and do not submit proxy-only rows as dialect-specific translations.
- **Layout and access:** verify each shipped locale for text expansion, truncation and wrapping at 375×667 and 414×896, correct fonts for CJK/Arabic/Hebrew/Persian/Urdu/Devanagari/Bengali (with RTL shaping), readable text size and contrast, and language switching offline.
- **Open-licence fonts: agents decide (founder, 2026-12-19).** When a shipped language needs a font a game does not bundle (for example Chinese, which draws blank on iOS without bundled Noto Sans SC/TC subsets), agents download it without asking, provided it is SIL OFL or Apache 2.0 and comes from an official source (`github.com/google/fonts` `ofl/<family>/` or `apache/<family>/`, or the `notofonts` GitHub releases). Store sources in `/Volumes/SSD/fonts/<family>/` and reuse them; verify the file is a real TrueType/OpenType font; record source URL, licence and SHA-256 in the run log; ship only a subset (for CJK, `tools/make_cjk_fonts.py`) with its licence text in the game's `fonts/`. Any other font (unknown or paid licence, other sites) or any executable still needs the owner. Do not hold back a language only because its OFL font is missing.
- **Gates and reporting:** add a locale gate that checks every shipped locale for missing keys, fallback leakage and overflow, plus store metadata validation and field limits before upload. Record before/after counts of in-game locales and store locales in the upgrade run log and report any language left unsupported with the reason. Do not weaken the existing localization, text-size, contrast, safe-area or UI-sweep gates to pass.

## AI-agent era strategic thesis

See [Game Foundry in the AI-agent era](docs/decisions/2026-11-29-ai-agent-era-game-foundry-thesis.md). Prefer experiences that people still want to perform themselves even if an AI agent could complete the task. Treat this as a hypothesis, not proof of demand: AI also makes competing games cheaper to produce. Before scaling, validate the distinctive feeling, audience fit, discoverability, voluntary return and sustainable economics. Preserve the existing audience, search-led selection, platform-policy and release gates; do not use this thesis to justify more interchangeable prototypes.

## Primary audience: adults aged 40+

- Treat adults aged 40 and older as the default primary audience (changed from 45+ at the founder's direction on 2026-11-24) for research, prototypes, and products. Change this only at the user's direction or when measured evidence supports a different audience.
- The first market hypothesis is U.S. adults 50–75 who already play familiar mobile games. The U.S. evidence currently covers adults 50+, not ages 40–49, and does not prove this segment is the best buyer group. Keep the 40+ audience as the studio direction while testing narrower age bands; research recorded before 2026-11-24 used 45+ and keeps its original labels.
- **Mosselora (Evergrove) adds a family goal** (founder direction, 2026-11-25): grandparents, parents and children should be able to play it together gently, so older players feel connected to family and not only entertained. The 40+ adult stays the primary player; children aged 7 and up are co-players. Solo offline play stays complete with no account; family members who live apart may opt in to connect through a backend and a simple sign-up, which collects data (decided 2026-11-25, not yet built). Treat this as a hypothesis to test, never as a wellbeing or loneliness claim, and resolve the store's child-audience declaration before submitting a build designed for children. See `games/evergrove/vision.md` §1a.
- Do not treat 40+ as one uniform group. When evidence and recruitment allow, distinguish relevant age bands such as 40–49, 50–64, and 65+; do not generalize from one band to all adults 40+.
- Prefer familiar word, puzzle, card, board, and traditional-game mechanics when measured demand supports them. The product hypothesis is a concrete improvement to an experience players already seek, such as readable controls, adjustable pace, reliable rules, offline play, or fair monetization. Validate each gap against current competitors; a familiar genre does not imply an open market.
- Start acquisition research in the U.S. English storefront, then test one regional-language market supported by local demand and player evidence. Vietnamese Nối Từ remains a candidate, not a selection.
- The current first-game recommendation under the search-led track is Kakuro for a U.S. English proof of play, with the U.K. as an English follow-up and Japan as the first localization candidate. Shikaku is the fallback. Follow the player and storefront gates in `docs/research/first-game-decision-2026-11-21.md` before committing to production.
- The user-requested global visual playtest shortlist is Good Eye, Quiet Shot, then One Path; see `docs/research/global-45plus-top-three-games-2026-11-21.md`. This orders exploratory mechanic tests, not ASO opportunity scores or production approvals. Preserve the existing search-led selection and launch gates; actual referrals are not evidence of keyword demand.
- Compare 30 queries before choosing a prototype: 10 adult-oriented familiar puzzles, 10 regional/traditional games, and 10 specialized logic puzzles. Use the queue in `docs/research/45plus-30-keyword-screen-2026-11-21.csv`; keep each market and language separate.
- Age alone does not establish a player's vision, hearing, dexterity, cognition, technical confidence, preferred difficulty, session length, or interest in social play or brain-training claims. Learn these from players and reliable evidence.
- Design for adult competence and agency. Avoid infantilizing language, stereotypes about aging, or a visual identity that signals “senior” without player evidence. Accessible design must not mean shallow mechanics or low challenge.
- Test readability, contrast, touch precision, pacing, help and recovery with adults 40+ from the intended audience when feasible. Keep accessibility options visible and adjustable; do not make timers, small text, color-only cues, or fast gestures the only route through play.
- Do not claim that a game improves memory, cognition, or health without appropriate evidence. Do not infer age-specific demand from broad keyword volumes, language speaker counts, category popularity, or competitor age assumptions. Mark it `unknown` unless the source directly supports adults 40+.

## Naming: Mosselora = Evergrove

**Mosselora** is the public product name (app, store listing, web site at mosselora.com). **Evergrove** is its *internal codename* and remains in paths (`games/evergrove/`), code namespaces, bundle IDs, docs and the decision log. Do not rename internal identifiers. Use "Mosselora" in anything a player or store reviewer sees. Brand masters live in `games/evergrove/brand/` (`mosselora-logo.png`, `mosselora-app-icon-1024.png`); the site and Unity project use copies of them. Its end-game direction and taste charter: `games/evergrove/docs/specs/proposals/endgame-village-2026-11-25.md`.

## Source of truth

1. `docs/research/README.md` governs demand research and evidentiary labels.
2. `docs/ideas/candidates.csv` records **hypotheses**, not approved production titles.
3. `docs/architecture.md` governs project boundaries.
4. `DESIGN.md` governs product quality, with per-game design specs overriding aesthetics only.
5. Each game's `project.godot`, tests and README govern build/run commands.
6. `docs/skills/README.md` lists the skills every game create/edit/upgrade task must load.
7. `docs/store-publishing-workflow.md` governs iOS and Android listing, localization, assets, binary upload, review and release settings.

## First-principles operating discipline

Adapted from the user-supplied "How To Win — Elon Musk" principles sheet. Treat these as **challenge questions and decision habits**, not as scientific laws, verified quotations, or permission to disregard platform, legal, ethical, security or human constraints.

### 1. Think from fundamentals, not clones

- **Question the premise first.** What player problem, search intent, and willingness to play can we *observe*? What assumptions are merely copied from a competing game, from our own previous work, or from popular industry advice?
- Reconstruct the simplest game that solves the problem from known constraints (rules, human attention, device capabilities, distribution), rather than imitating another app's design, levels, branding, or UX.
- Separate **possible**, **likely**, and **commercially worthwhile**. Prove mechanical feasibility with a tiny test; then estimate the probability of discoverability, retention, and viable economics from evidence. *Possible does not imply worth building.*
- Favor original value, not contrarian novelty for its own sake. Generic game mechanics can be reused legally; content, design and differentiation must be independently created.

### 2. Apply the five-step simplification sequence IN ORDER

For any significant feature, integration, release process, research pipeline, or proposed agent:

1. **Question requirements.** Who requested each requirement, what observed outcome does it serve, and what would fail if we removed it? Challenge requirements regardless of the proposer's seniority, intelligence, or prior commitment. Distinguish hard constraints (e.g. store policy, security, privacy) from preferences.
2. **Delete.** Remove unnecessary features, dependencies, ceremony, dashboards, prompts, agents, and build steps before touching their performance. If the player/market outcome survives without it, keep it deleted. Never delete legal safeguards or essential validation simply to move faster.
3. **Simplify and optimize.** Only optimize a component that passed the first two steps; prefer fewer states, smaller interfaces, deterministic rules, and obvious user journeys.
4. **Accelerate feedback.** Shrink the experiment → observation → decision loop. Time-box work and surface failures early; do not mistake commit frequency, agent throughput, or game count for progress.
5. **Automate last.** After the manual workflow reliably produces value, automate the stable, repeatable portion with tests and rollback. Automation of an invalid process magnifies waste.

**Before building, answer:** Can this requirement be disproved, deleted, or tested more cheaply? What happens if we do nothing?

### 3. Urgency without recklessness

- Bias toward the **next observable real-world test** rather than a larger architecture, speculative features, or repeated planning.
- Keep scope small enough to fail informatively. A failed, well-instrumented experiment is useful; **repeating failure without learning is not**.
- Solicit disconfirming evidence, including critical App Store reviews and direct player feedback; record the strongest counterargument and evidence that would change our mind.
- Be willing to be wrong, but never **confident without verification**. Label facts, assumptions, estimates, and unknowns distinctly.
- Protect focus: stop efforts that cannot plausibly improve player value, distribution, reliability, or learning. Do not mistake low-level activity for a meaningful outcome.
- Urgency does **not** override sustainable work, family responsibilities, sleep, security, user consent, store policy, or human approval for publishing/spending. Hours worked are not a proxy for value delivered.

### 4. A 60-second preflight for every substantial task

Record these briefly in the PR description, issue, or decision note; for trivial changes, apply mentally without adding ceremony.

| Question | Required answer |
| --- | --- |
| **Truth** | Which facts are independently observed? Which are assumptions? |
| **Owner** | Who or what imposed this requirement? Is it truly necessary? |
| **Delete** | What can be removed, including the entire task? |
| **User value** | What changes for the player, or for organic acquisition? |
| **Audience fit** | What evidence shows the need and proposed experience fit adults aged 40+? Which age bands were observed? |
| **Falsification** | What is the cheapest test that could prove this direction wrong? |
| **Stop** | What measured result would cause us to stop or pivot? |
| **Evidence** | What test, external response, or artifact will verify the outcome? |

If answers are weak, run the falsification test before expanding the implementation.

## Required work cycle

1. State the testable player problem, search term, distribution path and stopping rule for adults aged 40+.
2. Audit evidence before choosing a concept. Record whether each source actually identifies adults 40+ (or the narrower band it measured); mark missing metrics and age fit as `unknown`, never zero or guessed.
3. Prefer the smallest offline-capable vertical slice with independently testable game rules.
4. Add deterministic tests for generator validity, uniqueness, difficulty and persistence where relevant.
5. Run the Godot headless import/test commands and Python checks. If unable, report **not run** with reason; never imply success.
6. Before a release, check real iOS/Android devices, accessibility and usability with the intended 40+ audience where feasible, Apple 4.3, assets/rights, privacy, crash reporting and store metadata.
7. Record the result and what the evidence changed in `docs/research/decision-log.md`.

## Engineering invariants

- Pin to stable Godot **4.7.2** for existing Godot games until a tested upgrade PR changes the pin. **Exception:** `games/evergrove/` is explicitly selected for Unity 6.3/C#; run its `.NET 8` pure-domain tests and separately verify Unity editor/mobile builds. Do not rewrite unrelated games.
- Use **GDScript**; avoid C# and native plugins unless a capability demands them.
- Gameplay logic must be pure/testable without a UI scene wherever feasible.
- Never add copied iconography, level packs, sounds, screenshots or trade dress.
- No arbitrary third-party SDK copied from a gist; audit version, maintenance, licenses, privacy and mobile platform support.
- **Every game ships factory telemetry (mandatory, owner decision 2026-12-19, [decision record](docs/decisions/2026-12-19-factory-telemetry-default-on.md)).** Every existing and new game includes the first-party telemetry client: `shared/foundry-telemetry/` for Godot (wired by `python3 tools/sync_foundry_telemetry.py <slug>`, which `tools/sync_parlor_kit.py` and `tools/store_catalog/presets.py` run automatically when a game gets its kit or store presets), `games/evergrove/docs/TELEMETRY.md` for Mosselora. It is on by default in builds with config and every game shows a "Share anonymous usage statistics" switch in its Settings, on by default; switching it off deletes the queue and install id and stays off. Send only the kit's allowlisted coarse events (`first_open`, `session_start`, `session_end`, `active_day`, `telemetry_queue_loss` and the allowlisted gameplay events with allowlisted properties); never content, names, free text, answers, hardware or advertising ids. No third-party analytics, attribution, crash or ad SDKs. One stable app id per game (its package/bundle id) and environment `production` only for release builds. Release builds get config from the CI secrets `TELEMETRY_ENDPOINT`, `TELEMETRY_KEY`, `TELEMETRY_KID` through `tools/telemetry_config.py` (Godot) and the Evergrove build step; builds without config, Web exports and forks stay dark. In-game text, `docs/store/` copy and declarations, and the privacy pages must say the same thing (Apple: Data Not Linked to You: Usage Data (Product Interaction), Identifiers (Device ID), Location (Coarse Location), not used for tracking; Play Data safety: App activity (App interactions), Device or other IDs and Approximate location, collected, not shared, encrypted in transit). `tools/tests/test_telemetry_wiring.py`, `sync_foundry_telemetry.py --check --all` and `qa_checks.py` T4/R4 enforce this. Never commit `telemetry.cfg`, `EvergroveTelemetry.json` or any key, and never put the operator token in an app. No ads, no required account and no upload of user content remain the rules.
- Keep independent Godot projects per game. Share tested code via explicitly versioned add-ons or vendoring; never fragile `../` resource paths.
- **Legal pages for Godot catalog games (founder, 2026-12-18):** every store listing and declaration uses the runlumi.app pages: privacy policy https://runlumi.app/games/privacy/ and Terms of Service https://runlumi.app/games/terms/ (including Play's app-level trader-status ToS link). Do not use cjs.vn for them. Both pages are built by `tools/store_catalog/site.py` (text in `site_pages.py`) into `sites/puzzles/public/` and deployed as the `streamentry-puzzles` Worker; if a page is missing, create and deploy it before submitting. Mosselora keeps its own mosselora.com pages.
- **Every website deploy pings IndexNow (founder, 2026-12-19). Required.** Deploy runlumi.app/games and mosselora.com only with `npm run deploy` (in `sites/puzzles` or `games/evergrove/site`), never with a bare `wrangler deploy`. It runs `tools/store_catalog/site_indexnow.py deploy <site>`: it lists the pages whose live copy differs from the build, deploys, waits until they serve, then sends exactly those URLs to IndexNow (Bing, Yandex, Seznam, Naver, Yep). If the ping fails or a page is still stale, rerun `site_indexnow.py submit <site> <URL ...>` once it serves. A new site needs its own `<key>.txt` and an entry in `SITES`. Record the Worker version and the IndexNow status (200/202) in the run log; a deploy without the ping is not done. Google does not use IndexNow and reads the sitemap.
- Keep app IDs, certificates, Apple/Google credentials and API tokens out of git. Never automate spending or an account owner's legal attestation.
- **Always set automatic release, never manual (owner, 2026-12-23).** Every App Store and Google Play submission, first release or update, goes live by itself once the store approves it. This sets the release type only: approval rules, including Mosselora's, still apply before submission.
  - **App Store:** set `releaseType` to `AFTER_APPROVAL` ("Automatically release this version"), never `MANUAL`. Use `SCHEDULED` only when the owner gives a date.
  - **Google Play:** keep Managed publishing off (Publishing overview) and commit the production release as `completed`. Use a draft release only where Play requires one for an app that has never been published, then send it for review from Publishing overview.
  - Read both settings back before submitting and record them. Do not use a manual release to hold a version whose checks are still open: finish the checks, then submit.
- **Standing release authorization (founder, 2026-12-04).** Agents may autonomously build, upload, submit and release **free** updates and first versions of Godot catalog games to the App Store and Google Play, without asking per release, when every gate below passes. `games/evergrove/` (Mosselora) is excluded and still needs explicit approval per release.
  - **How to ship an update:** follow the [store update release runbook](docs/store-update-release-runbook.md) (credential locations, live-state check, version bump, build, iOS and Play API commands, recording).
  - **Updates use the store APIs:** App Store Connect API (`altool`/Transporter upload, then attach the processed build and submit) and the Google Play Developer API (`edits.bundles.upload`, set the track, commit). Bump version name and build number/version code first; never reuse one.
  - **Missing store record:** create the app record in App Store Connect and Play Console with the browser, using the game's existing `docs/store/` copy, bundle/package ID from `export_presets.cfg`, free pricing and automatic or standard publishing. On Play Console's create-app form, agents may tick both declarations ("Confirm app meets the Developer Program Policies" and "Accept US export laws") and click Create app for these free, offline Godot catalog games (owner authorization, 2026-12-10). The owner still signs in, and the weekly new-app limit still applies.
  - **Store forms for offline catalog games (owner authorization, 2026-12-13, updated 2026-12-19 for telemetry).** Because these games play offline, are ad-free and collect only the anonymous usage statistics above, agents fill and submit every store declaration for them without asking, answering truthfully from the binary and the game's `docs/store/` copy, then send the release for review: Play's privacy policy URL, Ads (no), Sign-in details (no restricted access), Advertising ID (no, after checking the AAB manifest has no `AD_ID`), Government apps (no), Financial features (none), Health (none), Target audience (18 and over), Data safety (App activity: App interactions, Device or other IDs, and Approximate location, because the service stores the country of a request: collected, not shared, encrypted in transit, processed for analytics, users can turn it off in Settings; nothing else collected), the IARC content rating questionnaire (including ticking IARC's Terms of Use; category Game, contact `hi@mosselora.com`, each answer checked against the build), trader status (yes, ToS https://runlumi.app/games/terms/), category, countries (all), and Send for review in Publishing overview; on App Store Connect, App Privacy ("Data Not Linked to You": Usage Data (Product Interaction), Identifiers (Device ID) and Location (Coarse Location), used for analytics, not used for tracking), age rating, export compliance (the build now encrypts its usage statistics with standard AES-GCM over HTTPS; the owner must confirm the encryption exemption answer once before the first build with telemetry, then agents reuse it) and content rights for original assets. If a build really has ads, tracking, accounts, network features beyond the factory telemetry, purchases, user-generated content or anything that makes a "no" untrue, stop and ask instead. Record every answer in the run log.
  - **IARC content rating (owner authorization, 2026-12-14):** for simple, free, offline catalog games and apps (no ads, accounts, chat, user-generated content, purchases, gambling or tracking), agents may accept IARC's Terms of Use, enter the shared support contact already on the listing, choose the Game category and answer the content-rating questionnaire truthfully for the real build (all "No" for violence, sexual content, language, controlled substances, gambling, user interaction and location sharing), then save and submit, without asking per game. Stop and ask if any honest answer is "Yes", or the app has ads, accounts, online play, purchases or any added data collection. Record the resulting rating in the run log.
  - **Gates that still block:** all headless tests and the CI checks green on the commit being shipped; a signed build from that exact commit; screenshots from the real build; truthful privacy/data-safety answers matching the binary (no ads, tracking or accounts unless the build really has them; the telemetry disclosure exactly as above); Apple 4.3 distinctness; and the weekly new-app limit on Play. If a gate fails, stop that game and report why.
  - **Still the owner's:** passwords, 2FA codes, CAPTCHAs, paid features, spending, developer-account agreements (Apple Program License, Play Developer Distribution Agreement updates), and legal attestations beyond the store forms listed above. Reuse answers the owner already recorded (for example in memory or `gates.json`); if a new attestation is needed, stop and ask.
  - Record each store state separately (uploaded, submitted, approved, live) in `store/release-status.csv` and the run log. Never call an upload or submission a release.
- Never fabricate API metrics, keyword volumes, reviews, retention, LTV or competitor weaknesses.
- Never present broad market metrics as proof of demand or usability among adults aged 40+.
- The proposed first-launch target of 1,000 non-branded organic installs within 60 days is an experiment goal, not an industry benchmark or forecast. Define a numeric Day-7 retention threshold before launch; do not call retention “meaningful” without a predeclared measure.
- Prefer meaningful PRs and passing tests over agent-generated noise.

## Agent responsibilities (roles, not separate services)

- **Scout:** Find primary demand evidence, collect source URLs and dates, separate age-specific evidence from broad market signals, and challenge ranking assumptions.
- **Producer:** Write a one-page game hypothesis for adults 40+ with differentiation, monetization and stop criteria.
- **Builder:** Deliver a complete game loop, original visuals and accessible input, with pure rules.
- **Reviewer:** Try to falsify uniqueness, correctness, mobile usability for the intended 40+ audience, security and policy compliance.
- **Publisher:** Validate exports, metadata, receipts/consent where used and rollback plan. Submits and releases autonomously under the standing release authorization in Engineering invariants (Mosselora excluded); account-owner declarations remain for the account owner to confirm.

## Done means

A prototype is done only with clear instructions, reproducible rules tests, a launch screen on a real target device (or explicitly marked unverified), feedback from adults in the intended 40+ audience (or an explicit `age fit not validated` status), and a decision record. A shipped game additionally needs platform builds, store approval, privacy disclosure, install attribution and retention instrumentation.

**Never conflate a working prototype with validated organic demand.**
