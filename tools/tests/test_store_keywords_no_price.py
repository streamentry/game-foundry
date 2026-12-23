import json
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
# "free" in FreeCell is part of the traditional game name ("free cell"), not a price claim.
ALLOWED_FREE_SLUGS = {"freecell-table"}


class StoreKeywordsNoPriceTests(unittest.TestCase):
    def test_en_us_keywords_do_not_include_price_words(self):
        forbidden = {"free", "gratis", "discount", "sale", "cheap"}
        hits = []
        for path in sorted((ROOT / "games").glob("*/docs/store/en-US.json")):
            slug = path.parents[2].name
            with path.open(encoding="utf-8") as fh:
                data = json.load(fh)
            kw = (data.get("apple") or {}).get("keywords") or ""
            tokens = {t.strip().casefold() for t in kw.split(",") if t.strip()}
            bad = tokens & forbidden
            if slug in ALLOWED_FREE_SLUGS:
                bad.discard("free")
            if bad:
                hits.append(f"{slug}: {sorted(bad)}")
        self.assertEqual(hits, [])


if __name__ == "__main__":
    unittest.main()
