"""i18n/en.json fills the other English listings (UK, Canada, Australia, India, ...), so it must say what
the en-US master says. Four in a Row Table 1.1.0 nearly shipped with the old text there (2026-12-27)."""
import json
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
# Differed when this check was added; not compared line by line. Remove a game once its text is aligned.
OLDER = {"crazy-eights-table", "hopstitch", "ledger-math", "mine-sweep-table", "nonogram-canvas",
         "odd-bloom", "one-path", "quiet-camp", "quiet-shot", "sliding-tiles", "tangram-atelier", "unfollow"}


class StoreEnglishVariantsTest(unittest.TestCase):
    def test_other_english_listings_match_the_master(self):
        differ = set()
        for path in ROOT.glob("games/*/docs/store/i18n/en.json"):
            other = json.loads(path.read_text(encoding="utf-8"))
            master = json.loads((path.parents[1] / "en-US.json").read_text(encoding="utf-8"))
            if other["description"] not in (master["apple"]["description"], master["google_play"]["full_description"]):
                differ.add(path.parents[3].name)
        self.assertEqual(differ - OLDER, set(), "copy the en-US text to i18n/en.json")


if __name__ == "__main__":
    unittest.main()
