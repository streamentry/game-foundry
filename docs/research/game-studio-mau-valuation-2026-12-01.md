# Mobile game studio valuation per MAU — 2026 evidence and Game Foundry planning model

**As of:** 2026-12-01. **Currency:** USD unless specified. **Scope:** selected published mobile-game transactions, public market snapshots, and explicit planning sensitivities. This is an analytical framework, not a valuation opinion, M&A probability, minimum sale price or offer from a buyer.

## 1. Executive conclusion

Two close 2026 evergreen-casual references imply about $10–18 per reported monthly active user. PlaySimple's 2021 deal implied $51.4, a much stronger historical outcome, not a default. Listed-company observations range from $7.5 to about $125. The spread reflects differences in cash generation, engagement, paying mix, growth, debt, risk and strategic synergies. There is no verified industry-wide $/MAU tariff.

Use $10/MAU as a **conditional planning target**, not an expected exit multiple. Derive it from sustainable normalized earnings. A user base with no monetization or retention may be worth very little, even zero as a going concern.

## 2. Selected transactions: comparable input ledger

| Company | Value date / status | Reported MAU (M) | Full-business value ($M) | Implied $/MAU | Numerator and caveat |
| --- | --- | ---: | ---: | ---: | --- |
| Bluetile Games | Aug 2026 closed | 22 | ~223 | **10.14** | Allocated consideration for studio; March MAU |
| Mattel163 | Feb 2026 announced | ~20 | 318 | **15.90** | Whole JV announced value; $159M for other half |
| Mattel163 | Mar 2026 closed; Q3 filing | ~20 | 357.2 | **17.86** | Acquisition-date enterprise fair value; same earlier MAU, not a second deal |
| PlaySimple | Jul 2021 announcement | 7 | 360 | **51.43** | Cash/debt-free upfront value, before contingent payments |
| Niantic games | Mar 2025 announced; May closed | >30 | 3,500 | **<116.67** | Game business including major IP-associated titles, companion services and events; lower bound on users |

Data provenance: [Bluetile announcement][1], [Nazara UK accounts, note 23][2], [August closing filing][3], [Mattel announcement][4], [Mattel SEC filing][5], [MTG acquisition release][6], [Scopely acquisition release][7]. Divide dollars in millions by MAU in millions. [Machine-readable inputs](game-studio-mau-comparables-2026-12-01.csv) preserve numerator/denominator dates, measurement basis, sources, and status.

Notes:

- Bluetile and BestPlay together cost about $303M; approximately $223M allocated to Bluetile and $80M to BestPlay. Earlier discussion used $222.6M; the rechecked UK accounts provide $223M rounded, so do not claim finer precision. March MAU is studio-only. Never use the $303M bundle divided by 22M as a standalone Bluetile multiple.
- Mattel bought the remaining 50%, not the entire company for $178.6M. Its whole-company accounting estimate includes balance-sheet effects and is not necessarily cash/debt-free EV.
- PlaySimple's announcement also estimated $150M contingent consideration, not realized proceeds verified here. Including that estimate mechanically gives $510M / 7M = $72.86/MAU, but it is conditional, based on later performance, and deliberately excluded from the main comparable.
- Niantic had more than $1B 2024 revenue [7]; the upper-bound value per MAU is an outlier associated with distinctive IP, global community and location-based play. Do not use it as a puzzle-studio comp.
- These are selected disclosed large transactions; they suffer from survivorship and disclosure bias. MAU definitions can aggregate across games and count one player more than once, and numerator/denominator dates differ. Do not fit a precise industry average or infer the probability of an exit from five rows.

## 3. Public companies: useful stress cases, not deal prices

Enterprise values in a SEC-filed comparable-company analysis as of **5 Nov 2026**, matched to their latest Q3 2026 reported average MAU [8–10]:

| Company | EV ($M) | MAU (M) | EV/MAU | Relevant operating signal |
| --- | ---: | ---: | ---: | --- |
| G5 Entertainment | 24 | 3.2 | **7.50** | MAU declined 14% YoY; unique monthly users 2.2M |
| Playtika | 2,683 | 21.5 | **124.79** | Q3 revenue $673.8M, average DAU 7.1M, adjusted EBITDA $252.1M |

G5's alternative denominator of 2.2M monthly unique users gives about $10.91 per unique user, demonstrating that metric definitions matter. Playtika's average monthly revenue per reported MAU in Q3 approximates 673.8 / 3 / 21.5 = $10.45, with Q3 adjusted EBITDA margin 37.4%. Its model, payer mix, scale and capital structure differ from a niche organic-first studio. Playtika's MAU declined from 26.4M in Q3 2025; high $/MAU is not proof of growth. SEC comparison EVs are dated valuation inputs, not live December prices or purchase offers.

## 4. 2026 mobile-game deal context

[InvestGame, 6 Oct 2026][11] tracked 269 control transactions in mobile-only studios since 2020; its valuation analysis selects 99 large or notable deals, with data cut 5 Sep 2026. Its reported medians:

| Period | EV/revenue | EV/EBITDA |
| --- | ---: | ---: |
| 2020–2021 | 2.9x | 10.0x |
| 2022–2026 | 2.3x | 9.1x |
| March 2025–September 2026 | 2.0x | 8.6x |

Different multiples have different disclosed sample sizes. Not all 99 deals disclose both metrics. These are not small studio transaction medians. Do not apply a large strategic-deal multiple to a tiny, owner-dependent business without direct evidence. A small-studio 4x normalized EBITDA scenario is a conservative *model assumption relative to these selected deals*, not an empirically confirmed small-game benchmark.

## 5. First-principles model

Definitions:

- M = average monthly active users over a representative period (use the same denominator consistently for revenue). Prefer deduplicated unique portfolio players when lawfully measurable, report title-summed MAU separately, and disclose overlap or unknowns.
- A = recognized average monthly net revenue per active user (ARPMAU), in dollars; clearly specify store fee, refunds and ad revenue accounting.
- m = normalized EBITDA margin after recurring user acquisition, support, content, software/AI and hosting costs, and market-rate founder-replacement operating compensation.
- k = assumed enterprise-value-to-normalized-EBITDA multiple, conditional on actual buyer demand, growth, risk and transferability.

For a stable representative year, annual revenue = M × A × 12. Annual EBITDA = annual revenue × m. Enterprise value estimate = annual normalized EBITDA × k. Thus:

```text
EV / MAU = A * 12 * m * k
EV       = M * A * 12 * m * k
```

If MAU varies across months, compute annual actual revenue from each month's revenue or sum(M_t × A_t) rather than blindly annualizing peak MAU. For negative or near-zero normalized EBITDA, a positive earnings multiple is not meaningful; use asset/liquidation/DCF analysis if supported, not an arbitrary positive per-MAU floor. Include maintenance capex, working capital, taxes and cash conversion when evaluating free cash flow.

Equity value differs from EV: typically adjust for excess cash, debt and debt-like obligations, working capital and other negotiated items. Net proceeds depend on ownership, tax, fees, escrow, holdbacks and realized earn-outs. Do not conflate headline price with cash received.

### Ad-supported unit economics

A simple monthly ad ARPMAU approximation:

```text
ad ARPMAU = (DAU / MAU) * days * impressions per DAU per day
            * realized net eCPM / 1000
total ARPMAU = ad ARPMAU + IAP/subscription net revenue per MAU
```

Illustrative: 25% DAU/MAU × 30 days × 3 served impressions × $5 realized net eCPM / 1,000 = $0.1125 monthly ad ARPMAU. At the same engagement and ad count, achieving $0.70 from ads alone needs $31.11 realized net eCPM. These are arbitrary inputs, **not ad-market forecasts or recommended ad frequency**. Geography, platform, format, consent, fill and seasonality can change the result. Use realized publisher receipts; never increase interruption, tracking or ad load merely to hit a valuation target. This example is a check on the ambition of $0.70, not proof it is attainable.

## 6. Scenario grid (not market benchmarks)

The earlier conversational $5/$15/$50 illustration is superseded for planning by the four explicit scenarios below. None is a probability-weighted forecast.

| MAU | $3 downside | $10 conditional base | $20 strong | $50 exceptional |
| ---: | ---: | ---: | ---: | ---: |
| 10,000 | $30K | $100K | $200K | $500K |
| 50,000 | $150K | $500K | $1.0M | $2.5M |
| 100,000 | $300K | $1.0M | $2.0M | $5.0M |
| 500,000 | $1.5M | $5.0M | $10M | $25M |
| 1,000,000 | $3.0M | $10M | $20M | $50M |

The $3 case is not a floor. Illustrative economics consistent with these magnitudes:

| Scenario | A/mo | Margin | Multiple | Derived $/MAU | EV at 100K |
| --- | ---: | ---: | ---: | ---: | ---: |
| No profit | $0.10 | 0% | n/a | not meaningful | no earnings value |
| Downside | $0.25 | 25% | 4x | $3.00 | $300K |
| Conditional base | $0.70 | 30% | 4x | $10.08 | $1.008M |
| Strong | $1.00 | 35% | 5x | $21.00 | $2.10M |
| Exceptional | $2.00 | 35% | 6x | $50.40 | $5.04M |

Rounded headline scenarios are deliberately distinct from the exact calculated examples. The assumptions are correlated: weak retention may reduce monetization and margins and depress the multiple simultaneously.

### $1M case and sensitivity

At 100K MAU, $0.70 ARPMAU, 30% normalized margin:

- Monthly revenue: $70,000; annual revenue: $840,000.
- Annual normalized EBITDA: $252,000; 4x illustrative EV: $1,008,000.
- The target is $250K annual normalized EBITDA for $1M EV at 4x.
- Required MAU = target EV / (12 × A × m × k). At $0.70/30%/4x it is about 99,206; at $0.25/25%/4x it is about 333,334.
- At 100K MAU, if A is $0.25, margin 15% and k is 3x, EV is only $135K (87% below the base illustration). If losses persist or buyers are absent, realized sale value can be zero.

Sensitivity at 100K MAU and a fixed 4x multiple:

| Monthly ARPMAU | 15% margin | 30% margin | 40% margin |
| ---: | ---: | ---: | ---: |
| $0.10 | $72K | $144K | $192K |
| $0.25 | $180K | $360K | $480K |
| $0.50 | $360K | $720K | $960K |
| $0.70 | $504K | $1.008M | $1.344M |
| $1.00 | $720K | $1.44M | $1.92M |

Do not optimize the denominator alone. For example, 50K players with $1.40 ARPMAU and the same margin/multiple produce the same modeled earnings value as 100K at $0.70, if the smaller base is durable.

## 7. Game Foundry application and buyer diligence

Proposed long-run target: **100K sustained portfolio MAU + $0.70 monthly ARPMAU + 30% normalized EBITDA margin**. All three are hypotheses, not results, budgets, launch requirements or commitments. Check achievable ARPMAU first with observed cohorts; never override privacy, player trust or family responsibilities to reach it.

Leading indicators: qualified organic installs, first-session completion, D1/D7/D30 return, DAU/MAU, revenue per active user by channel and geography, cohort contribution net of CAC, refunds, ad load, support and accessibility. Distinguish title-summed from deduped users; track first-time and returning players separately. For strictly offline users, measurement coverage may be incomplete; do not require sign-in merely for a vanity metric.

Financial diligence: monthly recognized revenue and bank/platform reconciliation, user acquisition costs (including cross-promotion opportunity cost), original IP and licenses, recurring operations costs, founder replacement and time, owner addbacks, concentration, normalized EBITDA bridge, cash conversion, transfer restrictions, privacy records and repeatable build/release procedures.

Milestones: prove one game's demand and voluntary return with existing gates; then establish sustainable monetization; then prove a second title shares an audience or operating advantage; then pursue sustained profitable scale. Track 10K, 50K and 100K MAU only as checkpoints for reviewing economics, not a requirement to launch more games. A strategic buyer premium is upside, not the plan.

Before an actual financing/sale, refresh disclosed recent comps, validate fully loaded financials and unique user counts, and consult qualified M&A, legal and tax professionals. Do not publish a valuation as fact before those steps.

[1]: https://nsearchives.nseindia.com/corporate/NAZARA_18032026184643_PRIntimationFinal.pdf
[2]: https://find-and-update.company-information.service.gov.uk/company/15868701/filing-history
[3]: https://nsearchives.nseindia.com/corporate/NAZARA_06082026214959_IntimationNazara.pdf
[4]: https://investors.mattel.com/news/news-details/2026/Mattel-to-Acquire-Full-Ownership-of-Mattel163-Mobile-Games-Studio-Strengthening-its-Digital-Games-Business/default.aspx
[5]: https://www.sec.gov/Archives/edgar/data/63276/000162828026071218/mat-20260930.htm
[6]: https://www.mtg.com/press-releases/mtg-acquires-leading-word-games-developer-playsimple-and-discloses-pro-forma-figures-for-its-gaming-vertical/
[7]: https://www.scopely.com/en/news/scopely-to-acquire-niantic-games-business-which-includes-pokemon-go-one-of-the-most-successful-mobile-games-of-all-time?tpcc=NL_Marketing
[8]: https://www.sec.gov/Archives/edgar/data/1799567/000119312526455755/d153031dsc14d9.htm
[9]: https://view.news.eu.nasdaq.com/view?id=bc3748f2281f2176875ba9ccb42327905&lang=en&src=listed
[10]: https://investors.playtika.com/news-releases/news-release-details/playtika-holding-corp-reports-q3-2026-financial-results
[11]: https://substack.investgame.net/p/mobile-studios-now-sell-at-20x-revenue

Source limitations: underlying transaction purchase agreements and private cohorts were not available. The UK accounts allocation was extracted from note 23; original screenshot retrieval failed. The preceding conversational figures are retained with explicit rounding corrections and scope warnings. This set is not exhaustive, and no base-rate acquisition probability can be inferred.
