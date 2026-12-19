# Launch measurement plan · Godot catalog · 2026-11-29

QA checklist E1 (privacy-respecting measurement), E2 (events), E3 (acquisition and return measurable). Written **before** any launch data exists. Change a threshold only by adding a dated entry to the [decision log](../research/decision-log.md) before looking at the cohort it applies to.

## Sources (E1)

**Update 2026-12-19.** Owner decision: every game now ships first-party usage telemetry, on by default, with a "Share anonymous usage statistics" switch in Settings (kit and config: [architecture.md › Usage telemetry](../architecture.md#usage-telemetry-2026-12-19)). Telemetry is now the measurement source for **opens** (`first_open`), **sessions** (`session_start` / `session_end` with duration) and **active days** (`active_day`), read from the factory service at `telemetry.runlumi.app` (admin-only reads, raw events 90 days, then daily aggregates). Store privacy answers change with it (Apple: Data Not Linked to You, Usage Data and Identifiers; Play: App interactions and Device or other IDs, not shared). Store reports stay the source for installs, install sources, store retention, crashes and ratings. Telemetry counts only players who leave the switch on and builds shipped with `telemetry.cfg`, so label it as a lower bound and do not mix it with store retention in one number.

*Before 2026-12-19 (kept for the record):* the games collected no analytics and made no network calls, and all measurement came from the stores' own reports.

| Measure | iOS source | Android source | Coverage gap |
|---|---|---|---|
| Installs (first-time downloads) by day and storefront | App Store Connect › App Analytics › Acquisition | Play Console › Statistics (new users acquired) | none known |
| Source of installs (search, browse, referrer) | App Analytics › Sources | Play Console › Acquisition reports (store listing visitors, search vs explore) | Apple only counts users who share analytics with developers |
| D1 / D7 / D28 retention | App Analytics › Retention (by install date, day 1, 7, 28) | Play Console › User acquisition › Retained installers (day 1, 7, 15, 30) | Apple: opted-in users only (unknown share); Apple offers day 28, not day 30 — we use **D28 on iOS and D30 on Android** and label it |
| Crashes | Xcode Organizer / App Store Connect crash reports | Play Console › Android vitals | Apple: opted-in users only |
| Ratings and reviews | App Store Connect › Ratings and Reviews | Play Console › Ratings | none |
| Opens, sessions, session length, active days | Factory telemetry (`telemetry.runlumi.app`) | Factory telemetry | Since 2026-12-19, only for builds with `telemetry.cfg` and players who leave the Settings switch on; a lower bound |
| Level funnel, hint use (D3, H7, E2 events) | Factory telemetry where the game sends the allowlisted events (`level_start`, `level_complete`, `hint_used`, ...) | same | Only games that wire those events; others stay **unknown**. Events are defined in each game's `DESIGN.md` § Events. |

## Cohort definition and thresholds (E3)

- **Cohort:** first-time installers of one title in one storefront in one calendar week (Monday–Sunday, store time zone), all sources combined; search-attributed installs reported alongside.
- **Mature:** a weekly cohort counts only after 30 days (Android D30) / 28 days (iOS D28) have passed **and** it has at least **100 installers**. Smaller cohorts are pooled by month and reported as indicative.
- **Thresholds per title** (studio experiment defaults from the checklist §19; not industry benchmarks or forecasts):

| Title group | D1 keep / hit | D7 keep / hit | D30 (D28 iOS) keep / hit | Crash-free users | Rating |
|---|---|---|---|---|---|
| Kakuro Compass (search-led test title) | ≥ 35% / ≥ 40% | ≥ 15% / ≥ 20% | ≥ 6% / ≥ 10% | ≥ 99.5% | ≥ 4.5 |
| Good Eye (visual-track test title) | ≥ 35% / ≥ 40% | ≥ 15% / ≥ 20% | ≥ 6% / ≥ 10% | ≥ 99.5% | ≥ 4.5 |
| Every other Godot title | ≥ 35% / ≥ 40% | ≥ 15% / ≥ 20% | ≥ 6% / ≥ 10% | ≥ 99.5% | ≥ 4.5 |

  "Keep" = continue investing in the title; below keep on D7 for two mature cohorts = stop new content for that title and record why. "Hit" = candidate for more content, a store experiment (O6) and localization review.
- **Organic goal (experiment, from AGENTS.md):** 1,000 non-branded organic installs per title within 60 days of release. Not a forecast.
- **Review dates:** first review 14 days after the first title goes live (retention will be immature; check installs, crashes, ratings only); first retention decision 45 days after release; then monthly. Owner: producer. Maximum spend before the first retention decision: **owner to set** (no paid acquisition is planned).

## Reporting dry run (2026-11-29)

| Step | Result |
|---|---|
| Read App Store analytics report requests through the App Store Connect API (`GET /v1/apps/{id}/analyticsReportRequests`, Kakuro Compass) | **403 FORBIDDEN** — the API key in use (App Manager role) is not allowed to read analytics. |
| Play Console retention through an API | Not available: the Play Developer Reporting API covers vitals (crash/ANR rates), not retained installers. |
| Conclusion | The permitted sources exist but cannot be pulled automatically with current credentials. **Gap labelled.** Until the account owner either issues an App Store Connect key with Sales/Analytics access or exports the reports by hand, the weekly report is a manual console read. No title is live yet, so no data can be pulled. |

## What closes E3

1. Account owner chooses: an API key with analytics access (then automate `analyticsReportRequests` with `accessType=ONGOING`), or a weekly manual export into `store/metrics/<title>-<week>.csv`.
2. After the first title is live, run this plan's first review and record the result in the decision log.
