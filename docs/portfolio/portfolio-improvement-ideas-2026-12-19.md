# Portfolio Improvement Ideas — First-Principles Audit (2026-12-19)

> **Status:** Proposal / strategic audit — **not** a production approval, spend authorization, or change to existing privacy, accessibility, legal, or release gates in [`AGENTS.md`](../../AGENTS.md). Every metric below is traced to files inspected on `2026-12-19`; expected impacts are hypotheses with explicit falsification tests and stop conditions.

---

## 1. Baseline Diagnosis (Observed Repo Facts, 2026-12-19)

Game Foundry has built a high-velocity, AI-assisted game-production and publishing pipeline across **93 project folders** (`games/*`), **2,985 GDScript files**, **66 GitHub Actions workflows**, and **76 structured SEO/GEO pages** on `runlumi.app/games`. Automated craft gates (contrast, text-size floor, safe-area, 3,000-tap UI sweeps, solver uniqueness, locale fit) are unusually strong.

However, a quantitative audit of the repository shows that the studio's primary constraint is **no longer shipping speed — it is closed-loop feedback, ratings velocity, retention infrastructure, portfolio compounding, and unit economics**:

| Metric | Observed value (2026-12-19) | Source |
|---|---|---|
| Game project directories | **93** (`92` Godot + `1` Unity/Evergrove) | `games/` |
| Public catalog live listings | **65** live on App Store, **36** live on Google Play (**28** on both; 76 tracked) | [`sites/puzzles/data/store_live.json`](../../sites/puzzles/data/store_live.json) |
| Live iOS apps with `> 0` ratings | **0 of 65** | [`sites/puzzles/data/store_live.json`](../../sites/puzzles/data/store_live.json) |
| Live iOS binary size (MB) | **66.7–73.6 MB** (median **67.4 MB**) vs. `< 50 MB` offline-travel target | [`sites/puzzles/data/store_live.json`](../../sites/puzzles/data/store_live.json), [`AGENTS.md`](../../AGENTS.md) |
| Games with native review prompt integrated | **0 of 93** (`shared/review-v1` exists unintegrated) | `games/*`, [`shared/review-v1/README.md`](../../shared/review-v1/README.md) |
| Games with local notification nudges | **0 of 93** (required in `AGENTS.md` since 2026-12-14) | `games/*`, [`AGENTS.md`](../../AGENTS.md) |
| Games with in-app cross-promotion | **0 of 93** | `games/*` |
| Games with monetization / IAP / ads | **0 of 93** (`$0` ARPMAU) | `games/*` |
| Games with in-game `i18n/ui/` localization | **6 of 93** (all machine drafts, `native review pending`) | `games/*/i18n/ui/` |
| Games with `test_help_sheet.gd` (`?` sheet) | **23 of 93** | `games/*/tests/` |
| Games with `docs/discovery.json` | **26 of 93** | `games/*/docs/discovery.json` |
| Rows in `docs/research/measurements.csv` | **0** (header only); ASC Analytics returns `HTTP 403` | [`docs/research/measurements.csv`](../research/measurements.csv), [`docs/research/aso-daily/20261219.md`](../research/aso-daily/20261219.md) |
| Ledger drift in `store/release-status.csv` | **166 rows** across 141 `(game, platform)` pairs; shows only **9** `READY_FOR_SALE` vs. **65** actually live on Apple | [`store/release-status.csv`](../../store/release-status.csv) |
| Release gate drift | Every store submission since `2026-12-16` shipped with `check_discovery.py --release` failing (10–14 errors) | [`docs/research/decision-log.md`](../research/decision-log.md) |
| Physical-device / 40+ human playtests | **Unverified** across catalog ship logs | [`docs/research/decision-log.md`](../research/decision-log.md) |

---

## 2. Ten High-Leverage Improvement Ideas

### Idea 1 — Close the Blind Feedback Loop via Browser-Based Analytics Capture & Device Playtests
- **Problem:** Shipping velocity has outpaced real-world observation. `measurements.csv` has 0 rows, App Store Connect Analytics API returns `HTTP 403`, Play Console metrics are checked ad hoc, and no title has recorded 40+ physical-device usability sessions. Daily ASO bets rely on iTunes Search approximations instead of actual impressions, installs, and D7 retention.
- **Proposal:**
  1. **Use browser automation (`browser-use` / authenticated browser session)** to read App Store Connect Analytics (impressions, product page views, first-time downloads, retention, crashes) and Google Play Console statistics across live titles—bypassing the `HTTP 403` API key block while keeping sign-in/2FA owner-controlled—and export a structured daily/weekly snapshot to `store/metrics-daily.csv`.
  2. Pause new game creation for one week and run structured physical-device sessions with **10 adults aged 40–75** across the top 5 live games (following [`docs/playtest.md`](../playtest.md)), logging time-to-first-move, unaided completion, mis-taps, font comfort, and voluntary return.
- **Falsification & stop rule:** If browser-captured store analytics reveal `< 5` organic installs/week across all top-10 retitled classics after 30 days, diagnose visibility/conversion bottlenecks before building additional titles.

---

### Idea 2 — Integrate `shared/review-v1` with Native StoreKit / Play Review to Break the 0-Rating Wall
- **Problem:** **0 of 65** live iOS games have a rating. As observed in [`aso-daily/20261219.md`](../research/aso-daily/20261219.md), title/subtitle retargeting alone stalls around ranks #35–#55 because App Store search heavily weights ratings velocity and install conversion. [`shared/review-v1/review_gate.gd`](../../shared/review-v1/review_gate.gd) already implements the compliant eligibility rules, but native adapters are missing and adoption is `0/93`.
- **Proposal:**
  1. Build and audit one minimal Godot 4.7.2 native bridge for Apple `AppStore.requestReview` / `SKStoreReviewController` and Google Play In-App Review.
  2. Wire `review_gate.gd` into the top 15 live titles (default policy: 3+ completed rounds across 3+ distinct local days, natural post-save pause, max 1 attempt per version and 1 per 120 days, zero custom pre-screening).
  3. Verify on physical iOS and Android devices per [`AGENTS.md`](../../AGENTS.md#required-review-feature-for-returning-users).
- **Falsification & stop rule:** Track ratings per 1,000 first downloads, D7 return, and negative feedback mentioning prompts. Roll back immediately on any interrupted turn, duplicate prompt, or return-rate drop.

---

### Idea 3 — Turn 65 Isolated Apps into a PlaySimple-Style Cross-Promotion Network
- **Problem:** [`AGENTS.md`](../../AGENTS.md#primary-strategic-case-study-playsimple) designates PlaySimple as the studio's #1 business-model reference. PlaySimple's compounding moat is converting one organic player into multi-game portfolio MAU. Today, **0 of 93** games link to any sibling title; every app is an isolated island.
- **Proposal:**
  1. Add a calm, zero-tracking, offline-safe **"More Quiet Games"** section in the Menu and Post-Completion sheet (never mid-round, never interstitial).
  2. Ship a small static manifest per family mapping each title to 3–4 closely related live siblings (e.g., *Spades Table* → *Hearts*, *Euchre*, *Cribbage*, *FreeCell*) using native store sheets or `runlumi.app/games` links.
  3. Respect platform disclosure rules and preserve `"No Ads"` truthfulness (distinguish house links clearly and verify Apple/Play policy compliance before shipping).
- **Falsification & stop rule:** Measure outbound store-link clicks (via store campaign tokens where permitted) vs. sibling installs. Keep only if it adds incremental portfolio sessions without hurting host-game D7 retention.

---

### Idea 4 — Consolidate Shared Capabilities into One Versioned `foundry-kit` + Unified i18n/Font Pipeline
- **Problem:**
  - Local notification nudges are required in `AGENTS.md`, yet **0 of 93** games have them because no audited Godot local-notification plugin exists.
  - Only **6 of 93** games have in-game `i18n/ui/` localization, and each rolls its own `tools/i18n_build.py` and `tools/make_cjk_fonts.py`, repeatedly causing script-coverage bugs (e.g., missing Greek glyphs in Pyramid Table; parked Chinese translations in Spades Table).
  - **89 games** vendor `parlor-kit` manually via per-slug invocations of [`tools/sync_parlor_kit.py`](../../tools/sync_parlor_kit.py).
- **Proposal:**
  1. Expand `shared/parlor-kit/` into a versioned `shared/foundry-kit/` package containing: UI/accessibility primitives, native Review adapter, native on-device Local Notification nudge scheduler + shared `test_nudge_rules`, and the Cross-Promo shelf.
  2. Centralize localization building and font subsetting into one `tools/i18n_pipeline.py` with pre-verified OFL font packs covering Latin, Cyrillic, Greek, Vietnamese, Arabic/Hebrew (RTL), Devanagari/Indic, and CJK.
  3. Add `sync_parlor_kit.py --all --check` to CI so vendored drift is caught automatically.
- **Falsification & stop rule:** Measure engineering hours required to upgrade one title to full review + nudge + i18n compliance; target `< 1 hour` per game instead of multi-day per-game reinvention.

---

### Idea 5 — ~~Consolidate the Low-Demand Logic Long Tail into Flagship Themed Suites~~ **[DO NOT DO — Founder Decision, 2026-12-19]**
- **Explicit policy note:** **Do NOT consolidate standalone games into suites.**
- **Why (founder direction):** Our acquisition model is **organic ASO**, and standalone apps are our mechanism to **test exact-match keywords** across distinct search intents. Merging standalone titles into a suite would destroy per-keyword title/subtitle testing and sacrifice organic long-tail search surface area.
- **What to do instead:**
  1. Keep each game as a **standalone listing** so every title remains an independent organic ASO keyword experiment.
  2. Solve the maintenance/upkeep cost of running many standalone titles through **shared tooling (`foundry-kit` + stripped 2D template + matrix CI + automated store sync)** (Ideas #4, #6, #9) rather than collapsing listings.
  3. Use browser-captured store analytics (Idea #1) to track impressions and installs per standalone keyword experiment, letting measured ASO data decide which titles earn deeper investment vs. low-touch maintenance.

---

### Idea 6 — Cut Mobile Binary Size by >50% with One Stripped 2D-Only Godot 4.7.2 Export Template
- **Problem:** Every live iOS app weighs **66.7–73.6 MB** (median **67.4 MB**) for flat 2D card/grid games, exceeding the `< 50 MB` offline-travel target in [`AGENTS.md`](../../AGENTS.md#product-aso-and-offline-acceptance-tests). Standard Godot 4.7.2 templates compile in 3D rendering, 3D physics, XR, navigation, and unused subsystems.
- **Proposal:**
  1. Build, sign-verify, and archive **one** custom stripped 2D-only Godot 4.7.2 release export template for iOS and Android (`disable_3d=yes`, `module_godot_physics_3d_enabled=no`, `module_openxr_enabled=no`, `module_navigation_enabled=no`, `optimize=size`, LTO).
  2. Verify zero visual/audio/input regressions across 3 representative titles (card, grid, spatial) on real devices, then point all Godot `export_presets.cfg` release presets at the shared template.
- **Falsification & stop rule:** Target `< 25–30 MB` iOS App Store download size (down from ~67 MB). Abandon any stripped module if it causes crashes, shader regressions, or breaks Godot 4.7.2 build reproducibility.

---

### Idea 7 — Run Ethical, Zero-Interruption Monetization Tests on the Top 3–5 Traction Winners
- **Problem:** **0 of 93** games have monetization (`$0` ARPMAU). Without real willingness-to-pay data, the studio cannot validate the [`game-studio-mau-valuation-2026-12-01.md`](../research/game-studio-mau-valuation-2026-12-01.md) `$0.70 ARPMAU` / `30% EBITDA` planning model or self-fund native localization and user research.
- **Proposal:**
  1. Preserve the core **"No Ads, Full Core Game Free Offline Forever"** promise (the primary wedge against ad-heavy competitors).
  2. Once a title crosses an early organic install floor (e.g., 500+ installs), request explicit owner authorization to test a transparent **one-time IAP** (`$2.99–$4.99` "Patron / Table Pack"): unlocks tactile table themes, card backs/piece sets, unlimited historical daily archive, and lifetime stats—no subscriptions, no pay-to-win, no energy gates.
- **Falsification & stop rule:** Measure payer conversion, net ARPMAU, refund rate, and 1–3★ review sentiment mentioning price. Stop or redesign if paywall complaints appear or net contribution fails to cover IAP upkeep.

---

### Idea 8 — Add Instant 1-Minute Playable Web Trials + Zero-Server Daily Challenge Sharing
- **Problem:** [`sites/puzzles/README.md`](../../sites/puzzles/README.md) now delivers fast, zero-JS static HTML pages for 76 games, which is strong for crawlers but misses the highest-converting user moment: letting a web visitor *play one 60-second board immediately*. Meanwhile, mobile players have no effortless way to share a daily challenge with family/friends.
- **Proposal:**
  1. Progressively enhance the top 10–15 `runlumi.app/games/<slug>/` pages with a tiny (`< 50 KB` vanilla JS/SVG—not a 30 MB Godot WASM payload) **"Play Today's 1-Minute Board"** widget, keeping all static SEO/GEO text intact without JS and ending with an offline app CTA.
  2. Add a deterministic, spoiler-free **"Share Today's Result"** text card inside top mobile titles (same UTC-day seed, zero backend) designed for family WhatsApp/iMessage chats.
- **Falsification & stop rule:** Track web-to-store click-through rate (CTR) on interactive pages vs. static control pages over 30 days, and share-button usage on device tests. Remove web widgets if they hurt Core Web Vitals or fail to lift store CTR.

---

### Idea 9 — Fix Gate Drift, Automate the Store Control Plane, and Modernize CI
- **Problem:**
  - `check_discovery.py --release` fails on every submission since `2026-12-16` because it bundles hard technical truth checks with uncollected human research gates, training workflows to ignore red checks.
  - [`store/release-status.csv`](../../store/release-status.csv) is manually maintained, contains duplicate rows, and drifted far behind live store state (9 `READY_FOR_SALE` recorded vs. 65 actually live), leaving VALID uploaded builds (Kakuro, Takuzu, Star Atlas, Word Search) unsubmitted for weeks.
  - [`.github/workflows/ci.yml`](../../.github/workflows/ci.yml) runs hardcoded sequential steps while **66 workflow files** clutter `.github/workflows/`.
- **Proposal:**
  1. Split [`tools/check_discovery.py`](../../tools/check_discovery.py) into `--preflight` (strict, zero-exception technical & truthfulness gate) and `--evidence-report` (visible human-evidence scorecard).
  2. Replace hand-edited `release-status.csv` with a read-only ASC + Play API sync script that emits canonical status and flags actionable anomalies (`READY_FOR_SALE with newer VALID build`, `REJECTED — read Resolution Center`, `Play draft waiting on review`).
  3. Collapse the 60+ per-game `*-preview.yml` files into **one** parameterized `workflow_dispatch` preview workflow (`slug` input), and switch `ci.yml` to a changed-path dynamic matrix covering all 92 Godot projects.
- **Falsification & stop rule:** Zero builds stranded in `VALID / unsubmitted` for `> 48 hours` after prior version approval, and `0` bypassed `--preflight` failures on merged release PRs.

---

### Idea 10 — Apply Ruthless 80/20 Craft & Native Localization to the Top 10 Demand Winners
- **Problem:** Effort is diluted across 93 projects and 76 machine-draft store locales (all `native review pending`, with some non-English subtitles now stale after English retitles). Several live titles still trail incumbents on content depth (e.g., *Word Search Shores* has 3 words per 6×6 grid; *Kakuro Compass* caps at 7×7; only 23/93 games have the `?` help sheet).
- **Proposal:**
  1. Concentrate deep gameplay upgrades on the **Top 10 proven-demand classic titles** (*FreeCell, Spades, Hearts, Gin Rummy, Dominoes, Backgammon, Cribbage, Killer Sudoku, Minesweeper, Large Print Word Search*): larger/configurable boards, 3 distinct AI skill levels, solver-verified infinite/winnable deals, daily seeded challenges, and universal `?` help sheets with `"Why?"` explanations.
  2. Prioritize **native human review for the Top 8 high-value markets** (`en-US/GB`, `ja`, `de`, `fr`, `es`, `pt-BR`, `ko`, `zh-Hant`)—including culturally natural card/board terminology and localized screenshots—rather than shipping 76 unreviewed machine drafts.
- **Falsification & stop rule:** Compare D7/D30 retention and organic conversion on deeply upgraded, native-reviewed Top 10 titles against the broader standalone catalog baseline over 60 days; keep lower-volume standalone listings in low-touch maintenance for ongoing keyword testing rather than consolidating them into suites.

---

## 3. Suggested 30-Day Sequencing

| Window | Focus | Ideas | Concrete Deliverable |
|---|---|---|---|
| **Week 1** | Visibility & ratings | #1, #2 | Browser-use capture of ASC + Play analytics into `store/metrics-daily.csv`; native `review-v1` bridge shipped to top 15 live apps; 10 real 40+ device playtest logs |
| **Week 2** | Compounding kit & size | #3, #4, #6 | Stripped 2D Godot 4.7.2 template (`< 30 MB`); `foundry-kit` with Cross-Promo shelf, Local Nudges, and unified i18n/font pipeline |
| **Week 3** | Control plane & web conversion | #8, #9 | Split `check_discovery.py --preflight`; auto-synced `release-status`; consolidated matrix CI; 1-minute JS demos on top 5 web pages |
| **Week 4** | Monetization & Top-10 depth | #7, #10 | Owner-approved Patron IAP test on top 3 traction winners; native review of Top 8 locales on Top 10 classics (all standalone listings kept separate for organic ASO keyword testing — see #5 DO NOT DO note) |

---

## 4. Implementation Status & Verification Ledger (2026-12-19)

| Idea | Implemented in Repo | Automated Verification | Remaining External / Owner-Only Steps |
|---|---|---|---|
| **#1 Browser-use analytics & playtests** | [`tools/analytics/store_metrics.py`](../../tools/analytics/store_metrics.py), [`store/metrics-daily.csv`](../../store/metrics-daily.csv), [`docs/analytics/browser-capture-runbook.md`](../analytics/browser-capture-runbook.md), [`tools/analytics/playtest_log.py`](../../tools/analytics/playtest_log.py), [`docs/qa/playtest-sessions-template.json`](../qa/playtest-sessions-template.json) | `tools/tests/test_store_metrics.py` + `store_metrics.py --validate` in CI | Run authenticated `browser-use` session on ASC Analytics & Play Console; run 10 real 40+ physical-device playtest sessions |
| **#2 Native review bridge (`review-v1`)** | [`shared/foundry-kit/review_bridge.gd`](../../shared/foundry-kit/review_bridge.gd), [`shared/foundry-kit/native/ios/StoreKitReviewPlugin.swift`](../../shared/foundry-kit/native/ios/StoreKitReviewPlugin.swift), [`shared/foundry-kit/native/android/PlayInAppReviewPlugin.kt`](../../shared/foundry-kit/native/android/PlayInAppReviewPlugin.kt) | `shared/review-v1/test_gate.gd` & `shared/foundry-kit/tests/test_review_bridge.gd` on Godot 4.7.2 in CI | Compile native Swift/Kotlin plugins on Mac/Xcode & Android SDK, test on physical devices, roll out to Top 15 apps |
| **#3 Cross-promotion network** | [`shared/foundry-kit/cross_promo.gd`](../../shared/foundry-kit/cross_promo.gd), [`shared/foundry-kit/catalog_siblings.gd`](../../shared/foundry-kit/catalog_siblings.gd) (73 live siblings), [`tools/sync_foundry_kit.py`](../../tools/sync_foundry_kit.py) | `shared/foundry-kit/tests/test_cross_promo.gd` (Godot 4.7.2) + `tools/tests/test_sync_foundry_kit.py` | Vendor into next release wave of standalone titles (`sync_foundry_kit.py <slug>`) and verify UI placement on devices |
| **#4 Shared `foundry-kit` + unified i18n/font pipeline** | [`shared/foundry-kit/nudge_scheduler.gd`](../../shared/foundry-kit/nudge_scheduler.gd), [`tools/sync_foundry_kit.py`](../../tools/sync_foundry_kit.py), [`tools/i18n_pipeline.py`](../../tools/i18n_pipeline.py) (with pure-Python OpenType `cmap` glyph audit) | `test_nudge_rules.gd` (30-day sim on Godot 4.7.2), `test_i18n_pipeline.py`, `i18n_pipeline.py --check-all` in CI | Native iOS/Android `LocalNotifications` plugin verification on physical devices |
| **#5 Suite consolidation** | **DO NOT DO (Founder Decision, 2026-12-19)** — standalone apps preserved for organic ASO keyword testing | Enforced across Top-10 plan & tooling | None (permanent policy guardrail) |
| **#6 Stripped 2D Godot 4.7.2 export template** | [`tools/templates_2d/custom_2d.py`](../../tools/templates_2d/custom_2d.py), [`tools/templates_2d/build_2d_templates.sh`](../../tools/templates_2d/build_2d_templates.sh), [`tools/templates_2d/binary_size_audit.py`](../../tools/templates_2d/binary_size_audit.py) | `tools/tests/test_binary_size_audit.py` + `bash -n build_2d_templates.sh` + `binary_size_audit.py` in CI | Compile templates on Mac/Xcode & Android NDK, verify on 3 representative titles on physical devices |
| **#7 Ethical monetization pilot spec & gate** | [`docs/portfolio/ethical-monetization-pilot-spec.md`](ethical-monetization-pilot-spec.md), [`tools/analytics/monetization_readiness.py`](../../tools/analytics/monetization_readiness.py) | `tools/tests/test_store_metrics.py` (readiness gate) | Explicit founder authorization & store declaration updates once a title crosses `>= 500` verified downloads |
| **#8 1-minute zero-WASM web trials + daily share cards** | [`prototypes/web-trials/`](../../prototypes/web-trials/README.md) (`kakuro.html`, `minesweeper.html`, `nonogram.html`, `< 6 KB` each), [`shared/foundry-kit/daily_share.gd`](../../shared/foundry-kit/daily_share.gd) | `tools/tests/test_web_trials.py` (uniqueness + size + a11y + zero external requests) + `test_daily_share.gd` (Godot 4.7.2); `sites/puzzles/` CSP untouched | Owner approval before mounting trials on a public route; vendor `daily_share.gd` into standalone releases |
| **#9 Gate separation, release audit & matrix CI** | [`tools/check_discovery.py`](../../tools/check_discovery.py) (`--preflight`, `--evidence-report`), [`tools/store_catalog/release_status.py`](../../tools/store_catalog/release_status.py) (stranded-build detection), [`tools/store_catalog/release_audit.py`](../../tools/store_catalog/release_audit.py), [`.github/workflows/web-playtest-any.yml`](../../.github/workflows/web-playtest-any.yml), [`.github/workflows/godot-changed-games.yml`](../../.github/workflows/godot-changed-games.yml) | `test_discovery_contract.py`, `test_release_audit.py`, `Verify Foundry` CI | Run `release_status.py` with owner store credentials to refresh `store/release-status.csv` and submit stranded VALID builds |
| **#10 Top-10 focus & Top-8 native review packs** | [`docs/portfolio/top-10-focus-plan-2026-12-19.md`](top-10-focus-plan-2026-12-19.md), [`tools/store_catalog/top_markets_review_pack.py`](../../tools/store_catalog/top_markets_review_pack.py) | `tools/tests/test_top_markets_review_pack.py` | Recruit native human reviewers for Top-8 locales (`ja`, `de-DE`, `fr-FR`, `es-ES`, `pt-BR`, `ko`, `zh-Hant`) and ship title-specific depth updates |

