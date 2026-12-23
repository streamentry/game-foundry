import csv
import re
import unittest
from collections import Counter
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
TOP_250_CSV = ROOT / "docs" / "portfolio" / "top-250.csv"
TOP_250_MD = ROOT / "docs" / "portfolio" / "top-250.md"
SNAPSHOT_CSV = ROOT / "docs" / "portfolio" / "launch-snapshot-2026-12-23.csv"
IDEA_REGISTRY = ROOT / "docs" / "ideas" / "idea-registry.csv"


class PortfolioTop250Tests(unittest.TestCase):
    def _load_csv(self, path: Path) -> list[dict]:
        with path.open(encoding="utf-8", newline="") as fh:
            return list(csv.DictReader(fh))

    def test_top_250_ranks_families_and_formats(self):
        rows = self._load_csv(TOP_250_CSV)
        self.assertEqual(len(rows), 250)
        ranks = [int(r["rank"]) for r in rows]
        self.assertEqual(sorted(ranks), list(range(1, 251)))
        self.assertEqual(Counter(r["family"] for r in rows), {
            "Word / logic": 100,
            "Card / board / dice": 100,
            "Other": 50,
        })
        self.assertEqual(Counter(r["proposed_format"] for r in rows), {
            "New concept": 203,
            "Suite candidate": 27,
            "Existing game mode": 20,
        })
        # Required fields must never be blank
        for r in rows:
            for field in ("game", "family", "proposed_format", "source"):
                self.assertTrue(r[field].strip(), f"rank {r['rank']} missing {field}")
        # Ensure markdown summary matches CSV format counts
        md = TOP_250_MD.read_text(encoding="utf-8")
        self.assertIn("203 new concepts", md)
        self.assertIn("27 possible suite activities", md)
        self.assertIn("20 proposed modes", md)

    def test_top_250_references_valid_games_snapshot_and_registry(self):
        rows = self._load_csv(TOP_250_CSV)
        snap_rows = self._load_csv(SNAPSHOT_CSV)
        gf_snap = [r for r in snap_rows if r["scope"] == "Game Foundry"]
        self.assertEqual(len(gf_snap), 14)
        self.assertEqual(sum(int(r["free_2w"]) for r in gf_snap), 93)
        snap_map = {r["project"]: int(r["free_2w"]) for r in gf_snap}

        reg_ids = {r.get("id", "").strip() for r in self._load_csv(IDEA_REGISTRY)}

        for r in rows:
            cp = r["compare_project"].strip()
            if cp:
                self.assertTrue((ROOT / "games" / cp).is_dir(), f"rank {r['rank']}: missing games/{cp}")
            dl = r["comparison_project_2w_downloads"].strip()
            if dl:
                self.assertIn(cp, snap_map, f"rank {r['rank']}: {cp} absent from launch snapshot")
                self.assertEqual(int(dl), snap_map[cp], f"rank {r['rank']}: download mismatch for {cp}")
            src = r["source"].strip()
            if re.fullmatch(r"IR-\d+", src):
                self.assertIn(src, reg_ids, f"rank {r['rank']}: unknown registry id {src}")


if __name__ == "__main__":
    unittest.main()
