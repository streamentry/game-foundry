# 100 niche-game research hypotheses

## Standard idea registry

The [standard idea registry](idea-registry.csv) is the intake record for 610 offline-mobile concepts across 31 search clusters: `IR-001`–`IR-100` capture the first batch, and `IR-101`–`IR-600` capture the follow-on batch supplied on 2026-12-17. Three [ricochet variations](#ricochet-variations) follow as `IR-601`–`IR-603`. The [20 browser inspirations](browser-20.md) add seven records (IR-604–610) and extend thirteen existing records. Each record keeps a consistent format for player need, core loop, differentiator, keyword hypothesis, first falsification test, overlap links, offline/platform assumptions, evidence state, and decision state.

These are **captured hypotheses, not researched opportunities, production selections, or release approvals**. The submitted claims about 2026 store sentiment, a 74% install share, keyword saturation, install rates, retention, high-LTV niches, and example-game causal effects are unverified. D30 retention alone cannot establish 1,000 MAU from 5–10 installs/day; that requires observed cohort retention over time, a clear active-user definition, and channel attribution. Fit with Game Foundry's 40+ audience is untested, and monetization remains undecided across the registry. A claim that concepts are non-overlapping is not accepted until the portfolio and existing intent records have been checked. Offline and ad-free terms are hypotheses until verified in the build. Brand or “-style” references are mechanic shorthand, not proposed product names or permission to copy; check distinct design and naming before development.

`candidates.csv` remains the existing `GF-*` keyword-research dataset. Before promoting any `IR-*` entry, check for overlap with that dataset, `docs/keywords/portfolio-intents.csv`, and existing game projects. A related-entry link is a prompt for deduplication, not an approved duplicate or proof of equivalent intent. A blank link means **not checked**, not no overlap. Preserve one primary intent owner per platform, market, and locale; consolidate overlapping concepts where one game can serve both intents.

### Registry field standard

| Field group | Registry fields | Rule |
| --- | --- | --- |
| Identity and provenance | `id`, `source_date`, `source_basis`, `source_cluster` | Keep IDs stable; record where and when the idea entered the registry. |
| Player and product hypothesis | `title`, `primary_keyword_hypothesis`, `core_loop`, `player_need_hypothesis`, `differentiation_hypothesis`, `target_player_hypothesis` | Write the player job and visible game behavior. Keywords remain hypotheses until measured in a named market and locale. |
| Cheapest test and overlap | `first_falsification_test`, `related_existing_entries`, `overlap_review_status` | Select a market/storefront/locale and test query, competition, and recent player complaints before building. Empty overlap links are unknown. |
| Assumptions and status | `platform_hypothesis`, `offline_hypothesis`, `monetization_hypothesis`, `evidence_status`, `decision_status` | Do not claim offline support, demand, retention, or monetization before evidence. Record unknowns explicitly. |

New ideas should use this same field set and a new `IR-*` ID. Promotion requires the [long-tail discovery gate](../decisions/2026-12-10-long-tail-discovery-strategy.md): dated query evidence, competitor and review audit, target-player evidence, a demonstrated differentiator, and a predeclared stop rule. This registry does not supersede the existing 40+ audience, accessibility, rights, privacy, release, or approval gates.


The [100-row candidate backlog](candidates.csv) is a **discovery queue**, not a list of games to clone or ship. It was seeded on **2026-11-15**. All 100 are **unvalidated** for App Store search demand; 15 have a **real US App Store listing anchor**, which proves only the genre exists.

The separate [global 45+ playtest shortlist](../research/global-45plus-top-three-games-2026-11-21.md) proposes **Good Eye, Quiet Shot and One Path** as three distinct visual experiments. Their `GV-01`–`GV-03` identifiers belong to that note, not the `GF-` keyword catalog. Their ranking does not supply measured demand or change the 100-row research dataset.

The [Evergrove selected-game research build](../../games/evergrove/README.md) implements the founder's single 2027–2036 creative bet (`PH-006`) as a standalone, offline Godot vertical slice. It tests **the same Pipe Garden puzzles with and without** persistent village consequences; the [decision record](../research/evergrove-build-decision-2026-11-22.md) specifies real-player falsification and launch gates. No ASO demand or retention has been demonstrated.

The [ten-year global gaming thesis and seven detailed game briefs](ten-year-global-gaming-thesis-2026-11-22.md) records the founder's 2027–2036 strategic hypotheses, including personalization, distribution tradeoffs, proposed experiments, and stop gates. The seven named titles map to existing `GC-*` entries in the [50-concept speculative backlog](global-concepts-2027-2036.md), **not additional products or verified opportunities**.

The [four-genre 2026–2036 outlook](four-genre-outlook-2026-2036.md) adds **Simulation, Role-Playing, Strategy, and Puzzle** as speculative research territories, with twelve cross-genre `GX-001`–`GX-012` experiments. These do not duplicate or promote the existing `GC-*` and `GF-*` backlogs to production.

The [50 global franchise and genre benchmarks](global-franchise-benchmarks-2026-2036.md) are competitive references with transferable mechanics and explicit speculation cautions. Their `BR-*` IDs are **not original build ideas**, and hypothetical sequels are not confirmed releases.

The [AI-created social worlds and ambient companion thesis](ugc-ai-companion-2036-thesis.md) adds two **speculative** experiments, `GX-013` and `GX-014`, concerning constrained creator-built worlds and a privacy-aware virtual companion. Neither is a production commitment; this note distinguishes genre selection strategies and avoids conflating the companion with `GC-043 Echo` (the existing temporal puzzle).

The [2034 top-50 speculative forecast](2034-top-50-speculative-forecast.md) records **50 predicted titles/mechanics** as `FP-001`–`FP-050`, grouped into titans, AI/ambient, AR/VR, simulation/creator economy, and indie/niche concepts. These are forecast references, **not new build commitments**; hypothetical franchise sequels and title collisions are explicitly flagged.

The [living worlds and social systems 2026–2036 thesis](living-worlds-social-systems-2026-2036.md) captures runtime AI, persistent co-created spaces, cloud/mobile reach, systemic simulation and creator tooling as **unverified hypotheses**, and defines four small `LW-*` falsification probes linked to existing `GX-*`/`GC-*` concepts. These are experiment briefs, **not new game approvals or additional titles**.

The [projected 50 global hits for 2026–2036](projected-global-hits-2026-2036.md) preserves the founder's 50 ranked speculative original IP concepts (`PH-001`–`PH-050`) with mechanics, overlap mapping, and falsification gates. **These are forecasts and research concepts, not independently validated build commitments.**

The [portfolio-ranking correction and comparison protocol](../research/portfolio-ranking-audit-and-protocol-2026-11-22.md) records why a previous **top-five recommendation did not cover the full backlog**, defines separate global-hit and indie-build rankings, and sets six evidence dimensions plus a completeness gate. **No comprehensive top five has yet been scored or validated.**

The [next-three-game validation decision](../research/next-three-games-validation-decision-2026-11-22.md) recommends a **conditional, sequential** portfolio of **Kakuro Compass (existing) → Rune Chain / Three Cards (new compact strategy slice) → Little Worlds / Evergrove Lite (tiny persistent-world A/B)**. These are three different learning goals, **not three approved production games**. Exact user preference, App Store organic demand and retention remain unmeasured.

## Data dictionary

| Field | Meaning |
| --- | --- |
| `id` | Stable candidate identifier. Preserve it even when priorities change. |
| `family` | `logic`, `word`, `spatial`, `education`, or `audience`. |
| `primary_search_keyword` | Literal research query hypothesis. Not confirmed App Store demand. |
| `mechanic` | Type of gameplay to prototype, not proprietary content. |
| `differentiation_hypothesis` | A concrete feature worth testing, not an established product gap. |
| `engineering_effort_estimate` | Qualitative rough cut, not a schedule or cost. |
| `research_queue` | `screen_first` or `explore`: ordering for research only. |
| `listing_evidence_level` | Whether an example competitor listing was observed publicly. |
| `example_competitor`/`url` | One example, **never** evidence that top-10 competition is weak. |
| `observed_on` | Date the public listing was reviewed. |
| `apple_popularity_1to100` | **Blank** until measured from the official Ads API. |
| `popularity_country`/`month`/`source_url` | Required provenance when popularity is filled in. |
| `research_status` | `unvalidated`, `measured`, `interviewing`, `prototype`, `reject`, `park`, `ship`. |

**Do not fill empty fields with 0**. A blank means not researched. Apple's 1–100 is an index, not monthly searches.

Run `python3 tools/validate_ideas.py docs/ideas/candidates.csv` after editing.

## Ten merge-grid variants that break the corner strategy (2026-11-29)

[Heat Run](../../games/heat-run/) (GF-101) · [Twin Frames](../../games/twin-frames/) (GF-102) · [Made by Hand](../../games/made-by-hand/) (GF-103) · [Stomplands](../../games/stomplands/) (GF-104) · [Cutting Room](../../games/cutting-room/) (GF-105) · [Spark & Ore](../../games/spark-and-ore/) (GF-106) · [Orbit Decay](../../games/orbit-decay/) (GF-107) · [Right of Way](../../games/right-of-way/) (GF-108) · [Attention Span](../../games/attention-span/) (GF-109) · [Monsoon Arcology](../../games/monsoon-arcology/) (GF-110). Founder-directed sliding-merge prototypes, each with one rule that defeats the park-in-a-corner strategy. Every franchise reference in the founder brief was removed and the working titles still need trademark clearance. Demand, fit for adults 40+, and virality are all **unmeasured**. Ship at most the two or three that win playtests, never all ten (Apple 4.3). [Specs, trademark scrub and stop rules](merge-grid-variants-2026-11-29.md).

## Ten additional independent experimental implementations (2026-11-22)

[Renzoku Meadow](../../games/renzoku-meadow/) (GF-025) · [Word Ladder Lane](../../games/word-ladder-lane/) (GF-031) · [Word Square Studio](../../games/word-square-studio/) (GF-038) · [Vowel Garden](../../games/vowel-garden/) (GF-043) · [Word Search Shores](../../games/word-search-shores/) (GF-048) · [Nonogram Canvas](../../games/nonogram-canvas/) (GF-056) · [Akari Evening](../../games/akari-evening/) (GF-062) · [Pipe Garden](../../games/pipe-garden/) (GF-064) · [Sliding Tiles](../../games/sliding-tiles/) (GF-068) · [Number Pyramid](../../games/number-pyramid/) (GF-079). The word-ladder, missing-vowels and sliding games do not pretend their answers are uniquely determined over all language or movement possibilities. All 100 keyword rows remain **hypotheses**: actual App Store popularity, adults-45+ relative preference, retention, willingness to pay and acquisition remain unknown. [Read the decision and stop rules](../research/game-experiments-23-to-32-2026-11-22.md).

## Independent game implementations, 18–22 (2026-11-22)

[Numberlink Paths](../../games/numberlink-paths/) (GF-014) · [Kropki Pairs](../../games/kropki-pairs/) (GF-020) · [Ripple Rooms](../../games/ripple-rooms/) (GF-022) · [Battleship Harbor](../../games/battleship-harbor/) (GF-026) · [Kuromasu Windows](../../games/kuromasu-windows/) (GF-028) are playable engineering experiments from already listed hypotheses. All five remain **unvalidated** for age 45+, official Apple keyword popularity, competitor preference, voluntary return or paying demand. The Numberlink and Kropki projects explicitly implement **variants**, not the full range of classical rules. [Research brief and stop rule](../research/game-experiments-18-to-22-2026-11-22.md).

## Five further implemented prototypes, without demand validation (2026-11-22)

[Nurikabe Bay](../../games/nurikabe-bay/) (GF-010) · [Hidato Walk](../../games/hidato-walk/) (GF-013) · [Skyline Steps](../../games/skyline-steps/) (GF-019) · [Thermometer Studio](../../games/thermometer-studio/) (GF-021) · [Cage Hearth](../../games/cage-hearth/) (GF-023) implement five previously listed **unvalidated** search-intent hypotheses. They do not add candidates, measured popularity, paying users or permission for multiple near-identical App Store submissions. [Read their comparative research plan](../research/game-experiments-13-to-17-2026-11-22.md).

## Five additional game implementations (2026-11-22)

[Futoshiki Terrace](../../games/futoshiki-terrace/) (GF-004), [Star Atlas](../../games/star-atlas/) (GF-005), [Bridge Isles](../../games/bridge-isles/) (GF-007), [Loop Lantern](../../games/loop-lantern/) (GF-008), and [Hitori Grove](../../games/hitori-grove/) (GF-009) are standalone **engineering prototypes only**. Their [research decision brief](../research/next-five-game-experiments-2026-11-22.md) sets comparison and stopping criteria. This does not alter the 100 hypotheses or imply keyword popularity, player demand, or Apple App Store production approval.

## Next two standalone logic prototypes (2026-11-22)

The user-directed [Kakuro Compass](../../games/kakuro-compass/) (GF-001) and [Quiet Camp](../../games/quiet-camp/) (GF-006) implement existing **unvalidated** search-led hypotheses as playable, independently verified games. Read the [decision brief](../research/next-game-experiments-2026-11-22.md); the 100-row research dataset remains unchanged. Building games does not create primary search-popularity evidence, differential preference or approval for store release.

## Additional visual research

[Odd Bloom](../research/next-two-game-experiments-2026-11-22.md) is an **unmeasured game-loop experiment** added at user request. It does not correspond to a validated Apple keyword or change the 100-row research dataset. [Shikaku Garden](../../games/shikaku-garden/) is an implementation of the already-listed **GF-018** hypothesis, whose acquisition demand remains unverified.

## Initial high-information research subjects

These are cheap to prototype **if demand is confirmed**, but face nontrivial incumbents:

- **Kakuro:** a numerical logic game with practical reusable constraints; known apps offer thousands of free levels.
- **Tents and Trees:** tractable validation and pleasant theme; established apps already ship daily levels and offline play.
- **Hashi:** distinctive touch mechanics; professional no-ads competitors exist, so quality alone isn't sufficient.
- **Logic Grid Mysteries:** more differentiation through original content but higher writing and QA costs.
- **Masyu / Shikaku:** elegant mechanics and small new listings, but demand remains unknown.
- **Large-print/adaptive variants:** may address accessibility needs, but do **not** rely on unsubstantiated cognition or dementia-treatment claims.

See [the latest catalog scan](../research/catalog-snapshot-2026-11-15.md), [the initial market scan](../research/market-scan-2026-11-15.md), [research method](../research/README.md), and [decision log](../research/decision-log.md).

## Why 100 candidates, not 100 apps?

Keyword overlap is deliberate research design: `takuzu` vs `binary puzzle`, `word ladder` vs `daily word ladder`, or `jigsaw offline` vs `large piece jigsaw` can be **one product addressing multiple search intents**. Do not turn alternate keywords or audience segments into near-identical App Store submissions.

The [mindful-mechanics concepts](mindful-mechanics-2026-11-29.md) record ten founder-supplied Dharma-inspired game ideas, `MM-001`–`MM-010`, in which the mechanic itself carries the insight (letting go, noting, stillness). Demand and 40+ age fit are **unknown**; the prototypes started on 2026-11-29 are engineering experiments, and no calm, wellbeing or health benefit may be claimed.

## Ricochet variations

On 2026-12-26 the owner shared a Core / Break Stage 12 screenshot. Keep the pleasure of one precise entry setting off a cascade. Use original boards, artwork and rules. The screenshot gives no evidence of replay demand.

Test these as alternatives within one offline game before considering separate releases. Compare with IR-276, IR-277 and IR-287. Keep the ranked production queue unchanged.

| ID and working title | First playable challenge | What to observe |
| --- | --- | --- |
| IR-601 Tidewheel | Show two concentric currents and a striped inlet. Tap to change tracks. Auto-launch on alignment. Slow mode halves the speed of both currents. | Can players deliberately repeat a successful entry after the inlet changes speed? |
| IR-602 Lantern Quarry | Start with one movable mirror and one fixed mirror. Preview the first bounce. Leave a dotted trail after a miss. Add the second movable mirror on board two. | Can players point out which missing block changes the return path and correct the next shot? |
| IR-603 Pearl Diver | Pause at the gate. Show the haul, banked total and next drain position. Offer Bank and Dive. Banking or losing the haul ends a run. Force a bank after four safe dives. | Do players change their choice when close to 20, or is one option always best? |

Start with Lantern Quarry because the same board can reveal whether players learn from a miss. After the registry search test, try three boards with five adults aged 40+. Use large targets, shape cues and instant retries. Advance only if four can explain their decision without coaching and three voluntarily replay. Otherwise revise once and retest, then park if either threshold still fails. These are proposed screening rules, not results.
