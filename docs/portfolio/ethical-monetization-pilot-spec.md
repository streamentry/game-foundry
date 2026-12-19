# Ethical Monetization Pilot Spec — Patron / Table Pack (Idea #7)

> **Authorization status:** `NOT AUTHORIZED FOR IMPLEMENTATION IN LIVE BINARIES`. Per [`AGENTS.md`](../../AGENTS.md), no ads, tracking SDK, or in-app purchases may be added to any game binary until legally/technically reviewed, declared accurately in App Store Connect & Google Play Console, and explicitly authorized by the founder.

## 1. Core Product Boundary (Non-Negotiable)
- **Full core game stays 100% free, offline, untimed, and ad-free forever.**
- Never paywall hints, undo, difficulty levels, accessibility settings (Larger text, High contrast, Reduce motion), or daily play.
- Never use subscriptions, loot boxes, coin currencies, streak-rescue purchases, or dark-pattern upsells.

## 2. Proposed One-Time IAP Offer: "Patron Table Pack" (`$2.99`–`$4.99` one-time)
Unlocked permanently offline after purchase (verified via StoreKit 2 / Google Play Billing local entitlement receipt):
1. **Tactile craft themes:** 3–4 original extra surface/piece palettes (e.g., Warm Walnut, Slate Felt, Coastal Linen) audited to the same `≥ 4.5:1` / `≥ 7:1` contrast gates.
2. **Unlimited Daily Archive:** browse and replay prior UTC daily boards offline (today's board remains free for everyone).
3. **Personal Ledger Export:** detailed lifetime stats and human-readable JSON/CSV backup export.

## 3. Pre-Conditions Before Proposing a Pilot on Any Title
Check automatically via `python3 tools/analytics/monetization_readiness.py`:
1. Title is **live** in `sites/puzzles/data/store_live.json`.
2. **Measured organic traction:** `>= 500` verified `first_time_downloads` recorded in `store/metrics-daily.csv` (captured via `browser-use` / store console).
3. **Product stability:** `0` unresolved crash spikes and `>= 10` real 40+ device playtest observations logged.
4. **Store truth update:** update Play/Apple declarations ("Offers in-app purchases"), `runlumi.app/games` copy, and `docs/store/*.json` before shipping — never claim "no in-app purchases" once a paid pack exists.

## 4. Rollback & Stop Rules
- Track payer conversion %, net ARPMAU after store fees, refund rate, and 1–3★ review complaints mentioning price.
- Immediately pause or roll back if refund rate exceeds `5%`, D7 retention drops by `> 10%` relative to prior cohort, or player reviews report perceived paywalling of core play.
