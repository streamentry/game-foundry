import sys
import tempfile
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools" / "store_catalog"))

import top_markets_review_pack as pack  # noqa: E402


class TopMarketsReviewPackTests(unittest.TestCase):
    def test_top10_matrix_runs_on_repo(self):
        rows = pack.top10_matrix(ROOT)
        self.assertEqual(len(rows), 10)
        slugs = {r["slug"] for r in rows}
        self.assertIn("spades-table", slugs)
        self.assertIn("freecell-table", slugs)

    def test_export_review_pack_creates_seven_non_english_csvs(self):
        with tempfile.TemporaryDirectory() as tmp:
            out = Path(tmp)
            files = pack.export_review_pack("spades-table", out, ROOT)
            self.assertEqual(len(files), 7)
            for f in files:
                text = f.read_text(encoding="utf-8")
                self.assertIn("native_review_pending", text)
                self.assertIn("store_apple", text)


if __name__ == "__main__":
    unittest.main()
