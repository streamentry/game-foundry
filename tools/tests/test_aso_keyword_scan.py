"""Offline tests for the ASO keyword scan's derived metrics (synthetic fixtures only)."""
from __future__ import annotations

import datetime as dt
import sys
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools"))

from aso_keyword_scan import (App, csv_row, demand_proxy, openness, parse_apps,
                              parse_hints, title_matches, CSV_HEADER)

TODAY = dt.datetime(2026, 12, 13, tzinfo=dt.timezone.utc)


class TitleMatch(unittest.TestCase):
    def test_ignores_stopwords_and_plural(self):
        self.assertTrue(title_matches("cribbage offline", "Cribbage Classic"))
        self.assertTrue(title_matches("hearts", "Heart Card Classic"))
        self.assertFalse(title_matches("spades offline", "Hearts Card Game"))

    def test_all_stopword_term_still_matches(self):
        self.assertTrue(title_matches("card games", "Card Games Pack"))


class Metrics(unittest.TestCase):
    apps = [App("Euchre Offline", 1, 30, 0.2), App("Euchre 3D", 20000, 900, 10.0),
            App("Solitaire", 500000, 10, 5.0)]

    def test_demand_proxy_counts_only_title_matches(self):
        # 1/0.5 (age floor) + 20000/10 = 2002; Solitaire excluded.
        self.assertEqual(demand_proxy("euchre offline", self.apps), 2002)

    def test_openness(self):
        self.assertEqual(openness(self.apps), {"top10_under_1000_ratings": 1,
                                               "top5_under_1000_ratings": 1,
                                               "top10_not_updated_18mo": 1})


class Parsing(unittest.TestCase):
    def test_parse_apps_and_row(self):
        payload = {"results": [{"trackName": "Cribbage Offline", "userRatingCount": 5,
                                "currentVersionReleaseDate": "2026-12-03T00:00:00Z",
                                "releaseDate": "2025-12-13T00:00:00Z"}]}
        apps = parse_apps(payload, TODAY)
        self.assertEqual(apps[0].days_since_update, 10)
        self.assertEqual(apps[0].age_years, 1.0)
        row = csv_row("cribbage offline", "2026-12-13", "US", apps, ["cribbage offline"])
        self.assertEqual(len(row), len(CSV_HEADER))
        self.assertEqual(row[2], "apple us")
        self.assertEqual(row[-1], "Cribbage Offline|5|10")

    def test_empty_results_are_flagged_not_zero(self):
        row = csv_row("2048", "2026-12-13", "US", [], [])
        self.assertEqual(row[3], "")
        self.assertIn("no results", row[-1])

    def test_parse_hints(self):
        xml = "<dict><key>term</key>\n<string>spades offline</string></dict>"
        self.assertEqual(parse_hints(xml), ["spades offline"])


if __name__ == "__main__":
    unittest.main()
