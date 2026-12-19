# Top-10 Standalone Classics — 80/20 Focus & Native Localization Plan (2026-12-19)

> **Policy guardrail (Idea #5 — DO NOT DO):** All 10 titles below remain **standalone apps** with independent store listings to preserve exact-match organic ASO keyword testing. Lower-volume standalone logic titles stay in low-touch maintenance rather than being consolidated into suites.

## 1. Ground-Truth Readiness Matrix (Measured from Disk, 2026-12-19)

Generated via `python3 tools/store_catalog/top_markets_review_pack.py --top10-matrix`:

| Slug | iOS Live | Play Live | iOS Ratings | iOS Size | `?` Help Gate | In-Game UI Locales | Top-8 Store Drafts | Top-8 UI Drafts | Next Highest-Leverage Gap |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---|
| `freecell-table` | yes | yes | 0 | 67.5 MB | yes | 0 | 8/8 | 0/8 | Native review bridge + Top-8 UI i18n + stripped 2D template |
| `spades-table` | yes | yes | 0 | 67.4 MB | yes | 74 | 8/8 | 7/8 | Native review bridge + CJK font (`zh_Hant`) + native review of Top-8 |
| `hearts-table` | yes | no | 0 | 67.4 MB | yes | 76 | 8/8 | 8/8 | Play approval + native review bridge + native review of Top-8 |
| `gin-rummy-table` | yes | no | 0 | 67.3 MB | yes | 0 | 8/8 | 0/8 | Play approval + Top-8 UI i18n + native review bridge |
| `dominoes-table` | yes | no | 0 | 68.5 MB | yes | 76 | 8/8 | 8/8 | Play approval + native review bridge + native review of Top-8 |
| `backgammon-table` | yes | no | 0 | 67.5 MB | yes | 0 | 1/8 | 0/8 | Create Play app + localize Top-8 store & UI + native review bridge |
| `cribbage-table` | yes | yes | 0 | 73.6 MB | **no** | 0 | 8/8 | 0/8 | Add `?` help sheet + Top-8 UI i18n + native review bridge + shrink 73.6 MB |
| `killer-sudoku-table` | yes | no | 0 | 67.6 MB | yes | 76 | 8/8 | 8/8 | Play approval + native review bridge + native review of Top-8 |
| `mine-sweep-table` | yes | no | 0 | 67.4 MB | yes | 76 | 8/8 | 8/8 | Play approval + native review bridge + native review of Top-8 |
| `word-search-shores` | yes | yes | 0 | 67.1 MB | yes | 0 | 8/8 | 0/8 | Deeper board content (>3 words/grid) + Top-8 UI i18n + native review bridge |

## 2. Top-8 Target Markets for Human Native Review
Instead of diluting review effort across 76 unreviewed machine drafts, prioritize native human linguistic & cultural sign-off on:
`en-US` (master), `ja`, `de-DE`, `fr-FR`, `es-ES`, `pt-BR`, `ko`, `zh-Hant`.

Export a translator-ready CSV pack (Apple store fields + Play store fields + in-game UI keys, explicitly marked `native_review_pending`) for any title:
```bash
python3 tools/store_catalog/top_markets_review_pack.py --export spades-table --out-dir /tmp/review-pack
```

## 3. Rollout Order per Standalone Title (Next Minor Version)
1. Vendor `shared/foundry-kit/` (`python3 tools/sync_foundry_kit.py <slug>`) to add native `review_bridge.gd`, `nudge_scheduler.gd`, `cross_promo.gd`, and `daily_share.gd`.
2. Close title-specific depth gaps (`cribbage-table` `?` help sheet; `backgammon-table` Play listing + Top-8 locales; `word-search-shores` larger grid/word counts; `spades-table` `zh_Hant` font pack).
3. Rebuild release binaries using the stripped 2D Godot 4.7.2 template (`tools/templates_2d/custom_2d.py`) and ensure `docs/*` is excluded in `export_presets.cfg`.
4. Track actual impressions, organic search downloads, and D7 return via `browser-use` into `store/metrics-daily.csv` before expanding deeper content investment.
