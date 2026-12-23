# Foundry Kit v1 (vendored, 2026-12-19)

Shared retention, review, cross-promotion, and daily-sharing primitives for standalone Game Foundry Godot 4.7.2 titles. **Vendored, not linked:** sync copies into `games/<slug>/scripts/foundry/` via `tools/sync_foundry_kit.py` so every game project remains completely independent (no `../` paths, no suite consolidation).

| Module | Purpose | Spec / Gate |
|---|---|---|
| `review_gate.gd` + `review_bridge.gd` | Repeat-player native review eligibility + durable atomic save + StoreKit / Play In-App Review dispatch | `AGENTS.md` Required review feature |
| `nudge_scheduler.gd` | On-device earned-state notification scheduler (1/day, 3/week, quiet hours, 2-ignore pause, anti-slop bank check, 30-day rotation) | `AGENTS.md` Notification nudges |
| `cross_promo.gd` + `catalog_siblings.gd` | Zero-tracking, offline-safe "More Quiet Games" sibling recommendations synced from `store_live.json` | Portfolio cross-promotion (Idea #3) |
| `daily_share.gd` | Deterministic UTC-date spoiler-free plain-text share cards (zero backend, zero personal data) | Daily sharing (Idea #8) |
| `native/` | The store review request for iOS (a small GDExtension) and Android (Google's library, called from GDScript). Opt in per game with `--review` | See `native/README.md` for what is and is not verified |

## Headless verification (Godot 4.7.2)

```bash
godot --headless --path shared/foundry-kit --script res://tests/test_review_bridge.gd
godot --headless --path shared/foundry-kit --script res://tests/test_nudge_rules.gd
godot --headless --path shared/foundry-kit --script res://tests/test_cross_promo.gd
godot --headless --path shared/foundry-kit --script res://tests/test_daily_share.gd
```

## Syncing into standalone games

```bash
python3 tools/sync_foundry_kit.py --refresh-catalog
python3 tools/sync_foundry_kit.py <slug> [slug ...]
python3 tools/sync_foundry_kit.py --check --all
```
