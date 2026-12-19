# Browser-Use Store Analytics Capture Runbook

Because the App Store Connect API key currently returns `HTTP 403` for Analytics endpoints (`docs/research/aso-daily/20261219.md`) and Google Play Console reporting is web-based, Game Foundry uses **read-only browser automation (`browser-use` / authenticated Chrome)** to capture daily/weekly store performance into [`store/metrics-daily.csv`](../../store/metrics-daily.csv).

## Security & Truth Rules
1. **Owner-signed-in session only:** never store App Store Connect or Google Play passwords, session cookies, or 2FA codes in git or prompts.
2. **Strictly read-only:** never modify listings, pricing, releases, or account settings during an analytics capture pass.
3. **Never fabricate or conflate metrics:**
   - Keep `first_time_downloads` separate from `organic_search_downloads`.
   - Record suppressed/unavailable metrics strictly as `"unknown"`, never `0`.
   - Preserve `capture_method: "browser-use"` so provenance is auditable.

## Snapshot Format (`snapshot.json`)
```json
{
  "rows": [
    {
      "date": "2026-12-19",
      "game_slug": "freecell-table",
      "platform": "ios",
      "country": "US",
      "capture_method": "browser-use",
      "impressions": 412,
      "product_page_views": 38,
      "first_time_downloads": 14,
      "organic_search_downloads": 11,
      "d1_retention_pct": "unknown",
      "d7_retention_pct": "unknown",
      "d30_retention_pct": "unknown",
      "active_devices_30d": "unknown",
      "crashes": 0,
      "ratings_count": 0,
      "average_rating": "unknown",
      "notes": "Captured via browser-use from App Store Connect Analytics"
    }
  ]
}
```

## Commands
```bash
# Print the structured read-only browser-use task prompt
python3 tools/analytics/store_metrics.py --browser-task apple
python3 tools/analytics/store_metrics.py --browser-task play

# Validate and ingest a captured JSON snapshot
python3 tools/analytics/store_metrics.py --ingest /path/to/snapshot.json
python3 tools/analytics/store_metrics.py --validate

# View portfolio scorecard against docs/roadmap.md checkpoints
python3 tools/analytics/store_metrics.py --report
```
