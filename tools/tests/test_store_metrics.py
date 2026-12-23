import json
import sys
import tempfile
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools" / "analytics"))

import monetization_readiness  # noqa: E402
import playtest_log  # noqa: E402
import store_metrics  # noqa: E402


class StoreMetricsTests(unittest.TestCase):
    def test_ingest_validates_and_summarizes(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            (root / "games/freecell-table").mkdir(parents=True)
            csv_path = root / "store/metrics-daily.csv"
            snap = root / "snap.json"
            snap.write_text(json.dumps({
                "rows": [
                    {
                        "date": "2026-12-18",
                        "game_slug": "freecell-table",
                        "platform": "ios",
                        "country": "US",
                        "capture_method": "browser-use",
                        "impressions": 500,
                        "product_page_views": 40,
                        "first_time_downloads": 10,
                        "organic_search_downloads": 8,
                        "d7_retention_pct": "24.5%",
                        "crashes": 0,
                        "ratings_count": 2,
                        "average_rating": 4.9,
                        "notes": "browser capture",
                    },
                    {
                        "date": "2026-12-19",
                        "game_slug": "freecell-table",
                        "platform": "ios",
                        "country": "US",
                        "capture_method": "browser-use",
                        "impressions": 600,
                        "product_page_views": 50,
                        "first_time_downloads": 12,
                        "organic_search_downloads": "unknown",
                        "crashes": 0,
                    },
                ]
            }), encoding="utf-8")
            added, errs = store_metrics.ingest_snapshot(snap, csv_path, root)
            self.assertEqual(errs, [])
            self.assertEqual(added, 2)
            rows = store_metrics.load_metrics(csv_path)
            self.assertEqual(len(rows), 2)
            self.assertEqual(rows[0]["d7_retention_pct"], "24.50")
            self.assertEqual(rows[1]["organic_search_downloads"], "unknown")
            rep = store_metrics.summarize(rows)
            self.assertEqual(rep["games"][0]["total_first_time_downloads"], 22)
            self.assertEqual(rep["games"][0]["mean_daily_downloads"], 11.0)
            self.assertEqual(rep["games"][0]["roadmap_band"], "prioritize_winner (>=5/day)")

    def test_rejects_organic_exceeding_total_and_negative_values(self):
        _, errs = store_metrics.validate_row({
            "date": "2026-12-18",
            "game_slug": "spades-table",
            "platform": "ios",
            "country": "US",
            "capture_method": "browser-use",
            "first_time_downloads": 5,
            "organic_search_downloads": 9,
            "crashes": -1,
        }, {"spades-table"})
        self.assertTrue(any("exceeds" in e for e in errs))
        self.assertTrue(any("negative" in e for e in errs))

    def test_rejects_boolean_and_zero_rating_with_average(self):
        _, errs = store_metrics.validate_row({
            "date": "2026-12-18",
            "game_slug": "spades-table",
            "platform": "ios",
            "country": "US",
            "capture_method": "browser-use",
            "impressions": True,
            "ratings_count": 0,
            "average_rating": 4.5,
        }, {"spades-table"})
        self.assertTrue(any("boolean" in e for e in errs))
        self.assertTrue(any("ratings_count is 0" in e for e in errs))

    def test_summarize_aggregates_multiple_countries_per_day(self):
        rows = [
            {
                "date": "2026-12-18",
                "game_slug": "spades-table",
                "platform": "ios",
                "country": "US",
                "first_time_downloads": "4",
                "organic_search_downloads": "3",
                "impressions": "100",
            },
            {
                "date": "2026-12-18",
                "game_slug": "spades-table",
                "platform": "ios",
                "country": "GB",
                "first_time_downloads": "2",
                "organic_search_downloads": "1",
                "impressions": "50",
            },
            {
                "date": "2026-12-19",
                "game_slug": "spades-table",
                "platform": "ios",
                "country": "US",
                "first_time_downloads": "4",
                "organic_search_downloads": "2",
                "impressions": "80",
            },
        ]
        rep = store_metrics.summarize(rows)
        g = rep["games"][0]
        self.assertEqual(g["days_observed"], 2)
        self.assertEqual(g["total_first_time_downloads"], 10)
        self.assertEqual(g["mean_daily_downloads"], 5.0)
        self.assertEqual(g["roadmap_band"], "prioritize_winner (>=5/day)")

    def test_ingest_rejects_duplicate_key_within_same_snapshot(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            (root / "games/spades-table").mkdir(parents=True)
            csv_path = root / "store/metrics-daily.csv"
            snap = root / "dup.json"
            row = {
                "date": "2026-12-18",
                "game_slug": "spades-table",
                "platform": "ios",
                "country": "US",
                "capture_method": "browser-use",
                "first_time_downloads": 3,
            }
            snap.write_text(json.dumps({"rows": [row, row]}), encoding="utf-8")
            added, errs = store_metrics.ingest_snapshot(snap, csv_path, root)
            self.assertEqual(added, 0)
            self.assertTrue(any("duplicate key in snapshot" in e for e in errs))

    def test_repo_metrics_csv_is_valid(self):
        rows = store_metrics.load_metrics(ROOT / "store/metrics-daily.csv")
        slugs = store_metrics.known_slugs(ROOT)
        for r in rows:
            _, errs = store_metrics.validate_row(r, slugs)
            self.assertEqual(errs, [])

    def test_playtest_log_separates_age_bands(self):
        sessions = [
            {"session_id": "s1", "date": "2026-12-18", "game_slug": "spades-table", "platform": "ios",
             "device_model": "iPhone 13", "age_band": "50-64", "time_to_first_move_sec": 12,
             "unaided_completion": True, "voluntary_replay": True, "large_text_used": False, "mis_taps": 0},
            {"session_id": "s2", "date": "2026-12-18", "game_slug": "spades-table", "platform": "ios",
             "device_model": "iPhone SE", "age_band": "65+", "time_to_first_move_sec": 22,
             "unaided_completion": True, "voluntary_replay": False, "large_text_used": True, "mis_taps": 1},
        ]
        for s in sessions:
            self.assertEqual(playtest_log.validate_session(s), [])
        rep = playtest_log.summarize_sessions(sessions)
        self.assertEqual(len(rep["groups"]), 2)
        self.assertEqual({g["age_band"] for g in rep["groups"]}, {"50-64", "65+"})

    def test_monetization_readiness_runs_on_repo(self):
        res = monetization_readiness.evaluate(ROOT)
        self.assertEqual(res["eligible_to_propose"], [])
        self.assertGreater(res["below_threshold_count"], 50)


if __name__ == "__main__":
    unittest.main()
